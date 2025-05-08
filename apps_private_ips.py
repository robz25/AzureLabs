import re
from azure.identity import InteractiveBrowserCredential
from azure.mgmt.web import WebSiteManagementClient
import requests

# Step 1: Authenticate and initialize clients
tenant_id = "00000000-0000-0000-0000-000000000000"
subscription_id = "00000000-0000-0000-0000-000000000000"

credential = InteractiveBrowserCredential(tenant_id=tenant_id)
token = credential.get_token("https://management.azure.com/.default").token
web_client = WebSiteManagementClient(credential, subscription_id)

# Step 2: Collect all App Service resource IDs
resource_ids = [app.id for app in web_client.web_apps.list()]

# Step 3: Open the output file once
output_file = "AppServiceVnetIps.csv"
with open(output_file, "w") as f:
    f.write("ResourceGroup,AppServiceName,PrivateIPs\n")
    print("ResourceGroup,AppServiceName,PrivateIPs")

    # Step 4: Process each App Service
    for rid in resource_ids:
        # Extract resource group and app service name
        parts = rid.split("/")
        resource_group = parts[4]
        app_service_name = parts[8]

        # Step 5: Get App Service details
        api_version = "2022-03-01"
        app_url = f"https://management.azure.com{rid}?api-version={api_version}"
        headers = {
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json"
        }
        app_response = requests.get(app_url, headers=headers)

        if app_response.status_code != 200:
            print(f"Failed to retrieve app info for {app_service_name}: {app_response.status_code}")
            continue

        app_data = app_response.json()
        kind = app_data.get("kind", "").lower()
        detector_name = "LinuxSwift" if "linux" in kind else "Swift"

        # Step 6: Get detector data
        detector_url = f"https://management.azure.com{rid}/detectors/{detector_name}?api-version=2020-12-01"
        detector_response = requests.get(detector_url, headers=headers)

        if detector_response.status_code != 200:
            print(f"Failed to retrieve detector data for {app_service_name}: {detector_response.status_code}")
            continue

        detector_data = detector_response.json()

        # Step 7: Extract private IP allocations
        target_row = None
        for dataset in detector_data.get("properties", {}).get("dataset", []):
            table = dataset.get("table", {})
            rows = table.get("rows", [])
            for row in rows:
                if len(row) > 1 and row[1] == "Instance private IP allocations - Latest":
                    target_row = row
                    break
            if target_row:
                break

        # Step 8: Parse private IPs
        if target_row:
            html_content = target_row[3]  # The markdown content is in the 4th column
            private_ips = re.findall(r'\b(?:\d{1,3}\.){3}\d{1,3}\b', html_content)
            print(f"{resource_group},{app_service_name},{private_ips}")
            f.write(f"{resource_group},{app_service_name},{','.join(private_ips)}\n")
        else:
            print(f"{resource_group},{app_service_name},No vnet used by this app")
            # f.write(f"{resource_group},{app_service_name},No vnet used by this app\n")

print("Done")