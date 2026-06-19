# =====================================================================
# Device Registration / Entra / Intune / SCCM Investigation Script
# Run from an elevated PowerShell session (Run as Administrator)
# =====================================================================

$ErrorActionPreference = 'Continue'

$outputDir = Join-Path -Path $PSScriptRoot -ChildPath 'deviceRegOutput'
if (Test-Path $outputDir)
{
    Remove-Item -Path $outputDir -Recurse -Force
}
New-Item -Path $outputDir -ItemType Directory -Force | Out-Null

Write-Host "Collecting device registration artifacts..."
Write-Host "Output folder: $outputDir"
Write-Host ""

# ---------------------------------------------------------------------
# DSREGCMD STATUS
# ---------------------------------------------------------------------

Write-Host "Collecting dsregcmd status..."
dsregcmd /status | Out-File (Join-Path $outputDir 'dsregcmd.txt')

# ---------------------------------------------------------------------
# DEVICE AND OS INFORMATION
# ---------------------------------------------------------------------

Write-Host "Collecting device and OS information..."

Get-CimInstance Win32_OperatingSystem |
Select-Object CSName, Caption, Version, BuildNumber |
Format-List * |
Out-File (Join-Path $outputDir 'DeviceAndOS.txt')

# ---------------------------------------------------------------------
# SCCM CLIENT SERVICE
# ---------------------------------------------------------------------

Write-Host "Collecting SCCM service information..."

Get-CimInstance Win32_Service -ErrorAction SilentlyContinue |
Where-Object { $_.Name -eq "CcmExec" } |
Select-Object Name, State, StartMode, PathName |
Format-List * |
Out-File (Join-Path $outputDir 'CcmExecService.txt')

# Additional service output
Get-Service CcmExec -ErrorAction SilentlyContinue |
Select-Object Name, Status, StartType |
Format-Table -AutoSize |
Out-File (Join-Path $outputDir 'CcmExecServiceSimple.txt')

# ---------------------------------------------------------------------
# SCCM CLIENT WMI
# ---------------------------------------------------------------------

Write-Host "Collecting SCCM client WMI information..."

try {
    Get-CimInstance -Namespace root\ccm -Class SMS_Client -ErrorAction Stop |
    Format-List * |
    Out-File (Join-Path $outputDir 'SCCMClient.txt')
}
catch {
    $_ | Out-File (Join-Path $outputDir 'SCCMClient_Error.txt')
}

# ---------------------------------------------------------------------
# MACHINE CERTIFICATES
# ---------------------------------------------------------------------

Write-Host "Collecting LocalMachine\My certificates..."

Get-ChildItem Cert:\LocalMachine\My |
Select-Object Subject, Issuer, NotBefore, NotAfter, Thumbprint |
Format-Table -AutoSize |
Out-File (Join-Path $outputDir 'MachineCerts.txt')

# ---------------------------------------------------------------------
# SCCM CERTIFICATES
# ---------------------------------------------------------------------

Write-Host "Collecting SCCM certificates..."

if (Test-Path Cert:\LocalMachine\SMS)
{
    Get-ChildItem Cert:\LocalMachine\SMS |
    Select-Object Subject, Issuer, NotBefore, NotAfter, Thumbprint |
    Format-Table -AutoSize |
    Out-File (Join-Path $outputDir 'SMSCerts.txt')
}
else
{
    "SMS certificate store not found." |
    Out-File (Join-Path $outputDir 'SMSCerts_NotFound.txt')
}

# ---------------------------------------------------------------------
# ENROLLMENT REGISTRY
# ---------------------------------------------------------------------

Write-Host "Exporting enrollment registry keys..."

reg query "HKLM\SOFTWARE\Microsoft\Enrollments" /s > (Join-Path $outputDir 'Enrollments.txt')

reg query "HKLM\SOFTWARE\Microsoft\Provisioning" /s > (Join-Path $outputDir 'Provisioning.txt')

# ---------------------------------------------------------------------
# ENTERPRISE MDM TASKS
# ---------------------------------------------------------------------

Write-Host "Collecting EnterpriseMgmt scheduled tasks..."

Get-ScheduledTask -ErrorAction SilentlyContinue |
Where-Object { $_.TaskPath -match 'EnterpriseMgmt' } |
Format-Table -AutoSize |
Out-File (Join-Path $outputDir 'EnterpriseMgmtTasksSummary.txt')

Get-ScheduledTask -ErrorAction SilentlyContinue |
Where-Object { $_.TaskPath -match 'EnterpriseMgmt' } |
Format-List * |
Out-File (Join-Path $outputDir 'EnterpriseMgmtTasks.txt')

# ---------------------------------------------------------------------
# MDM EVENT LOGS
# ---------------------------------------------------------------------

Write-Host "Collecting MDM event logs..."

if (Get-WinEvent -ListLog 'Microsoft-Windows-DeviceManagement-Enterprise-Diagnostics-Provider/Admin' -ErrorAction SilentlyContinue)
{
    Get-WinEvent `
        -LogName 'Microsoft-Windows-DeviceManagement-Enterprise-Diagnostics-Provider/Admin' `
        -MaxEvents 500 |
    Select-Object TimeCreated, Id, LevelDisplayName, ProviderName, Message |
    Format-List * |
    Out-File (Join-Path $outputDir 'MDMEvents.txt')
}

# ---------------------------------------------------------------------
# USER DEVICE REGISTRATION LOGS
# ---------------------------------------------------------------------

Write-Host "Collecting User Device Registration logs..."

if (Get-WinEvent -ListLog 'Microsoft-Windows-User Device Registration/Admin' -ErrorAction SilentlyContinue)
{
    Get-WinEvent `
        -LogName 'Microsoft-Windows-User Device Registration/Admin' `
        -MaxEvents 500 |
    Select-Object TimeCreated, Id, LevelDisplayName, ProviderName, Message |
    Format-List * |
    Out-File (Join-Path $outputDir 'DeviceRegistrationEvents.txt')
}

# ---------------------------------------------------------------------
# ENROLLMENT REGISTRY CONTENTS
# ---------------------------------------------------------------------

Write-Host "Collecting enrollment registry contents..."

Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Enrollments' -ErrorAction SilentlyContinue |
ForEach-Object {
    try
    {
        Get-ItemProperty $_.PSPath
    }
    catch {}
} | Format-List * | Out-File (Join-Path $outputDir 'EnrollmentRegistry.txt')

# ---------------------------------------------------------------------
# SUMMARY FILE
# ---------------------------------------------------------------------

@"
Collection completed on: $(Get-Date)

Files of interest for root cause analysis:

- dsregcmd.txt
- DeviceAndOS.txt
- CcmExecService.txt
- SCCMClient.txt
- MachineCerts.txt
- SMSCerts.txt
- EnterpriseMgmtTasks.txt
- EnrollmentRegistry.txt
- MDMEvents.txt
- DeviceRegistrationEvents.txt

Recommended comparison:
1. Run before deletion
2. Delete device from Entra/AD/SCCM
3. Wait for device recreation
4. Run again
5. Compare outputs
"@ | Out-File (Join-Path $outputDir 'README.txt')

Write-Host ""
Write-Host "Collection complete."
Write-Host "Results stored in:"
Write-Host $outputDir

$zipPath = Join-Path -Path $PSScriptRoot -ChildPath 'deviceRegOutput.zip'
if (Test-Path $zipPath)
{
    Remove-Item -Path $zipPath -Force
}

Compress-Archive -Path (Join-Path $outputDir '*') -DestinationPath $zipPath -Force
Remove-Item -Path $outputDir -Recurse -Force

Write-Host "Archive created:"
Write-Host $zipPath
Write-Host "Deleted folder:"
Write-Host $outputDir