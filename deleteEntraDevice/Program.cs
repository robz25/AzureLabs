using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.Json.Serialization;

DotNetEnv.Env.Load();

var tenantId = GetRequiredEnvironmentVariable("ENTRA_TENANT_ID");
var clientId = GetRequiredEnvironmentVariable("ENTRA_CLIENT_ID");
var clientSecret = GetRequiredEnvironmentVariable("ENTRA_CLIENT_SECRET");

// You can pass the device display name as the first argument.
var targetDeviceDisplayName = args.Length > 0 ? args[0] : "<DEVICE_DISPLAY_NAME>";

if (targetDeviceDisplayName.StartsWith("<") && targetDeviceDisplayName.EndsWith(">"))
{
	Console.WriteLine("Set target device display name (arg[0] or code placeholder) before running.");
	return;
}

using var httpClient = new HttpClient
{
	Timeout = TimeSpan.FromSeconds(60)
};

try
{
	var accessToken = await GetGraphAccessTokenAsync(httpClient, tenantId, clientId, clientSecret);
	Console.WriteLine("Access token acquired.");

	var devices = await GetDevicesByDisplayNameAsync(httpClient, accessToken, targetDeviceDisplayName);

	if (devices.Count == 0)
	{
		Console.WriteLine($"No devices found with displayName '{targetDeviceDisplayName}'.");
		return;
	}

	Console.WriteLine($"Found {devices.Count} device(s). Deleting...");

	foreach (var device in devices)
	{
		if (string.IsNullOrWhiteSpace(device.Id))
		{
			Console.WriteLine("Skipping device with missing id.");
			continue;
		}

		await DeleteDeviceAsync(httpClient, accessToken, device.Id);
		Console.WriteLine($"Deleted device id: {device.Id} (displayName: {device.DisplayName ?? "n/a"})");
	}

	Console.WriteLine("Completed.");
}
catch (Exception ex)
{
	Console.WriteLine("Error: " + ex.Message);
}

static string GetRequiredEnvironmentVariable(string name)
{
	var value = Environment.GetEnvironmentVariable(name);
	if (string.IsNullOrWhiteSpace(value))
	{
		throw new InvalidOperationException(
			$"Environment variable '{name}' is required but not set.");
	}

	return value;
}

static async Task<string> GetGraphAccessTokenAsync(HttpClient httpClient, string tenantId, string clientId, string clientSecret)
{
	var tokenEndpoint = $"https://login.microsoftonline.com/{tenantId}/oauth2/v2.0/token";

	using var tokenRequest = new HttpRequestMessage(HttpMethod.Post, tokenEndpoint)
	{
		Content = new FormUrlEncodedContent(new Dictionary<string, string>
		{
			["client_id"] = clientId,
			["client_secret"] = clientSecret,
			["scope"] = "https://graph.microsoft.com/.default",
			["grant_type"] = "client_credentials"
		})
	};

	using var tokenResponse = await httpClient.SendAsync(tokenRequest);
	var tokenPayload = await tokenResponse.Content.ReadAsStringAsync();

	if (!tokenResponse.IsSuccessStatusCode)
	{
		throw new InvalidOperationException(
			$"Token request failed ({(int)tokenResponse.StatusCode} {tokenResponse.ReasonPhrase}). Response: {tokenPayload}");
	}

	using var tokenJson = JsonDocument.Parse(tokenPayload);
	if (!tokenJson.RootElement.TryGetProperty("access_token", out var tokenElement))
	{
		throw new InvalidOperationException("Token response does not include access_token.");
	}

	var accessToken = tokenElement.GetString();
	if (string.IsNullOrWhiteSpace(accessToken))
	{
		throw new InvalidOperationException("access_token is empty.");
	}

	return accessToken;
}

static async Task<List<GraphDevice>> GetDevicesByDisplayNameAsync(HttpClient httpClient, string accessToken, string displayName)
{
	// OData single-quote escaping for string literals.
	var escapedDisplayName = displayName.Replace("'", "''");
	var filter = $"displayName eq '{escapedDisplayName}'";
	var requestUri = $"https://graph.microsoft.com/v1.0/devices?$filter={Uri.EscapeDataString(filter)}";
	Console.WriteLine($"Graph query: {requestUri}");

	using var request = new HttpRequestMessage(HttpMethod.Get, requestUri);
	request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);

	using var response = await httpClient.SendAsync(request);
	var payload = await response.Content.ReadAsStringAsync();

	if (!response.IsSuccessStatusCode)
	{
		throw new InvalidOperationException(
			$"Graph GET /devices failed ({(int)response.StatusCode} {response.ReasonPhrase}). Response: {payload}");
	}

	var deviceList = JsonSerializer.Deserialize<GraphListResponse>(
		payload,
		new JsonSerializerOptions { PropertyNameCaseInsensitive = true });
	Console.WriteLine($"Graph returned {deviceList?.Value?.Count ?? 0} device(s) for the filter.");
	return deviceList?.Value ?? new List<GraphDevice>();
}

static async Task DeleteDeviceAsync(HttpClient httpClient, string accessToken, string deviceId)
{
	var deleteUri = $"https://graph.microsoft.com/v1.0/devices/{deviceId}";

	using var request = new HttpRequestMessage(HttpMethod.Delete, deleteUri);
	request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);

	using var response = await httpClient.SendAsync(request);
	if (!response.IsSuccessStatusCode)
	{
		var errorPayload = await response.Content.ReadAsStringAsync();
		throw new InvalidOperationException(
			$"Graph DELETE /devices/{deviceId} failed ({(int)response.StatusCode} {response.ReasonPhrase}). Response: {errorPayload}");
	}
}

internal sealed class GraphListResponse
{
	[JsonPropertyName("value")]
	public List<GraphDevice> Value { get; set; } = new();
}

internal sealed class GraphDevice
{
	[JsonPropertyName("id")]
	public string? Id { get; set; }

	[JsonPropertyName("displayName")]
	public string? DisplayName { get; set; }
}
