@description('Base name for all resources')
param baseName string

@description('Azure region')
param location string = resourceGroup().location

var vnetName = '${baseName}-vnet'
var aksSubnetName = 'aks-subnet'
var redisSubnetName = 'redis-pe-subnet'
var nsgName = '${baseName}-aks-nsg'

resource nsg 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: nsgName
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowRedisEnterprise'
        properties: {
          priority: 100
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '10000'
          sourceAddressPrefix: '10.0.0.0/22'
          destinationAddressPrefix: '10.0.4.0/24'
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: aksSubnetName
        properties: {
          addressPrefix: '10.0.0.0/22'
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
      {
        name: redisSubnetName
        properties: {
          addressPrefix: '10.0.4.0/24'
        }
      }
    ]
  }
}

output vnetId string = vnet.id
output vnetName string = vnet.name
output aksSubnetId string = vnet.properties.subnets[0].id
output redisSubnetId string = vnet.properties.subnets[1].id
