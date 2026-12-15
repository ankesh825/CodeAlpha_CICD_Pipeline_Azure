param acrName string
param location string
param adminUserEnabled bool = true

@allowed([
  'Basic'
  'Standard'
  'Premium'
])
param sku string = 'Basic'

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: location
  sku: {
    name: sku
  }
  properties: {
    adminUserEnabled: adminUserEnabled
    dataEndpointEnabled: false
    zoneRedundancy: 'Disabled'
  }
}

output acrId string = acr.id
output acrLoginServer string = acr.properties.loginServer
