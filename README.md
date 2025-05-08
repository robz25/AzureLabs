# Azure custom policy to allow both TLS 1.2 and 1.3 in Azure Function Apps.

## Allow 2 different TLS values
Using this works
```
            "existenceCondition": {
              "anyOf": [
                {
                  "field": "Microsoft.Web/sites/config/minTlsVersion",
                  "equals": "1.2"
                },
                {
                  "field": "Microsoft.Web/sites/config/minTlsVersion",
                  "equals": "1.3"
                }
              ]
            },
```
Policy name: RequireTls_1.2_1.3_FunctionApp_DINE.json
Tested this on Azure and works perfectly.

## Use a parameter to input the TLS version to force

Created this inside parameters section

```
        "minTlsVersion": {
          "type": "string",
          "defaultValue": "1.3",
          "metadata": {
            "displayName": "Minimum TLS Version",
            "description": "The minimum TLS version to be used for Function apps"
          }
        }
```

Policy name: newPolicyParameters.json

Was not tested.