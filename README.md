# Python script to get IPs used by App Services on Azure Vnets

Currently uses browser interactive login.
User sets tenant and subscription Id on script.
Takes advantage of App Service detectors and ARM APIs, however API calls are slow (3 - 8 s), running for many apps can take minutes.
Tested and works.