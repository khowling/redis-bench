@description('Base name for all resources')
param baseName string

@description('Azure region')
param location string = resourceGroup().location

// ACR names must be alphanumeric
var acrName = replace('${baseName}acr', '-', '')

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: location
  sku: {
    name: 'Basic'
  }
  properties: {
    adminUserEnabled: false
  }
}

output acrId string = acr.id
output acrName string = acr.name
output acrLoginServer string = acr.properties.loginServer
