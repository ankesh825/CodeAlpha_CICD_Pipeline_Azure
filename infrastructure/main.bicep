targetScope = 'resourceGroup'

@minLength(3)
@maxLength(50)
param acrName string

@minLength(3)
@maxLength(50)
param appServiceName string

param location string = resourceGroup().location

param imageName string

param imageTag string

param containerRegistry string

@allowed([
  'F1'
  'B1'
  'B2'
  'B3'
  'S1'
  'S2'
  'S3'
  'P1V2'
  'P2V3'
])
param sku string = 'B1'

@minValue(1)
@maxValue(10)
param instanceCount int = 1

module acr 'modules/containerRegistry.bicep' = {
  name: 'acr-deployment'
  params: {
    acrName: acrName
    location: location
  }
}

module appService 'modules/appService.bicep' = {
  name: 'app-service-deployment'
  params: {
    appServiceName: appServiceName
    location: location
    imageName: imageName
    imageTag: imageTag
    containerRegistry: containerRegistry
    sku: sku
    instanceCount: instanceCount
    acrName: acrName
    acrResourceId: acr.outputs.acrId
  }
}

output appServiceHostname string = appService.outputs.appServiceHostname
output acrLoginServer string = acr.outputs.acrLoginServer
output appServiceId string = appService.outputs.appServiceId
