# Device Registration Context Collector

This repository contains `collect-device-registration-context.ps1`, a PowerShell script for collecting Windows device registration and management diagnostics.

It gathers key artifacts such as:
- `dsregcmd` registration status
- SCCM client service and WMI details
- Device certificates
- Enrollment and provisioning registry data
- Enterprise MDM scheduled tasks
- MDM and device registration event logs

The script writes results to a temporary `deviceRegOutput` folder, compresses everything into `deviceRegOutput.zip`, and then deletes the temporary folder.