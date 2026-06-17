# deleteEntraDevice

Simple .NET console application that:

1. Reads Entra ID app credentials from a local `.env` file.
2. Requests a Microsoft Graph bearer token using OAuth 2.0 client credentials.
3. Looks up devices by exact `displayName`.
4. Deletes each matching device by `id`.

## Environment Variables

The app expects these variables (loaded from `.env` via `DotNetEnv.Env.Load()`):

- `ENTRA_TENANT_ID`
- `ENTRA_CLIENT_ID`
- `ENTRA_CLIENT_SECRET`

Example `.env`:

```env
ENTRA_TENANT_ID=your-tenant-id
ENTRA_CLIENT_ID=your-client-id
ENTRA_CLIENT_SECRET=your-client-secret
```

## Required Graph Permissions

Application permissions on the Entra app registration (with admin consent):

- `Device.ReadWrite.All` (required to delete devices)

## REST API Calls Used

### 1) Acquire Bearer Token

- Method: `POST`
- URL: `https://login.microsoftonline.com/{tenantId}/oauth2/v2.0/token`
- Headers:
	- `Content-Type: application/x-www-form-urlencoded`
- Body (form fields):
	- `client_id`: Entra application (client) ID
	- `client_secret`: Entra application secret
	- `scope`: `https://graph.microsoft.com/.default`
	- `grant_type`: `client_credentials`

Response field used:

- `access_token`

### 2) Find Devices by Display Name

- Method: `GET`
- URL: `https://graph.microsoft.com/v1.0/devices`
- Headers:
	- `Authorization: Bearer {access_token}`
- Query parameters:
	- `$filter`: `displayName eq '{deviceName}'`

Notes:

- The code escapes single quotes in the device name for OData string safety.
- The filter value is URL-encoded before sending the request.

### 3) Delete Each Matching Device

- Method: `DELETE`
- URL: `https://graph.microsoft.com/v1.0/devices/{deviceId}`
- Headers:
	- `Authorization: Bearer {access_token}`
- Body: none

## Run

From repo root:

```powershell
dotnet run --project .\deleteEntraDevice\deleteEntraDevice.csproj -- "DeviceDisplayName"
```

If no device is found, the app exits without deleting anything.