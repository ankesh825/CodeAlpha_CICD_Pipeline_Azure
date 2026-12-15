param appServiceName string
param location string
param imageName string
param imageTag string
param containerRegistry string
param sku string = 'B1'
param instanceCount int = 1
param acrName string
param acrResourceId string

var supportsSlotsAndAutoscale = !contains(['F1', 'B1', 'B2', 'B3'], sku)

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = {
  name: acrName
}

var containerImageName = '${containerRegistry}/${imageName}:${imageTag}'

resource serverFarm 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: '${appServiceName}-plan'
  location: location
  sku: {
    name: sku
    capacity: instanceCount
  }
  properties: {
    reserved: true
  }
}

resource appService 'Microsoft.Web/sites@2023-01-01' = {
  name: appServiceName
  location: location
  properties: {
    serverFarmId: serverFarm.id
    siteConfig: {
      linuxFxVersion: 'DOCKER|${containerImageName}'
      acrUseManagedIdentityCreds: true
      alwaysOn: sku != 'F1'
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      http20Enabled: true
      appSettings: [
        {
          name: 'DOCKER_REGISTRY_SERVER_URL'
          value: 'https://${containerRegistry}'
        }
        {
          name: 'DOCKER_ENABLE_CI'
          value: 'true'
        }
        {
          name: 'WEBSITES_ENABLE_APP_SERVICE_STORAGE'
          value: 'false'
        }
        {
          name: 'WEBSITES_PORT'
          value: '5000'
        }
        {
          name: 'APP_VERSION'
          value: imageTag
        }
        {
          name: 'BUILD_ID'
          value: imageTag
        }
        {
          name: 'APP_ENV'
          value: 'production'
        }
        {
          name: 'CONTAINER_NAME'
          value: appServiceName
        }
        {
          name: 'REGION'
          value: location
        }
      ]
    }
    httpsOnly: true
  }
  identity: {
    type: 'SystemAssigned'
  }
}

resource acrPullRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(appService.id, acrResourceId, 'acrpull')
  scope: acr
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d')
    principalId: appService.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource stagingSlot 'Microsoft.Web/sites/slots@2023-01-01' = if (supportsSlotsAndAutoscale) {
  parent: appService
  name: 'staging'
  location: location
  properties: {
    serverFarmId: serverFarm.id
    siteConfig: {
      linuxFxVersion: 'DOCKER|${containerImageName}'
      acrUseManagedIdentityCreds: true
      alwaysOn: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      http20Enabled: true
      appSettings: [
        {
          name: 'DOCKER_REGISTRY_SERVER_URL'
          value: 'https://${containerRegistry}'
        }
        {
          name: 'DOCKER_ENABLE_CI'
          value: 'true'
        }
        {
          name: 'WEBSITES_ENABLE_APP_SERVICE_STORAGE'
          value: 'false'
        }
        {
          name: 'WEBSITES_PORT'
          value: '5000'
        }
        {
          name: 'APP_VERSION'
          value: imageTag
        }
        {
          name: 'BUILD_ID'
          value: imageTag
        }
        {
          name: 'APP_ENV'
          value: 'staging'
        }
        {
          name: 'CONTAINER_NAME'
          value: appServiceName
        }
        {
          name: 'REGION'
          value: location
        }
      ]
    }
    httpsOnly: true
  }
}

resource autoscaleSettings 'Microsoft.Insights/autoscalesettings@2022-10-01' = if (supportsSlotsAndAutoscale) {
  name: '${appServiceName}-autoscale'
  location: location
  properties: {
    enabled: instanceCount > 1
    profiles: [
      {
        name: 'Default profile'
        capacity: {
          minimum: '1'
          maximum: string(instanceCount)
          default: '1'
        }
        rules: [
          {
            metricTrigger: {
              metricName: 'CpuPercentage'
              metricNamespace: ''
              metricResourceUri: serverFarm.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT5M'
              timeAggregation: 'Average'
              operator: 'GreaterThan'
              threshold: 70
            }
            scaleAction: {
              direction: 'Increase'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT5M'
            }
          }
          {
            metricTrigger: {
              metricName: 'CpuPercentage'
              metricNamespace: ''
              metricResourceUri: serverFarm.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT5M'
              timeAggregation: 'Average'
              operator: 'LessThan'
              threshold: 30
            }
            scaleAction: {
              direction: 'Decrease'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT5M'
            }
          }
        ]
      }
    ]
    targetResourceUri: serverFarm.id
  }
}

output appServiceHostname string = appService.properties.defaultHostName
output appServiceId string = appService.id
