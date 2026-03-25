@description('Base name for all resources')
param baseName string

@description('Azure region')
param location string = resourceGroup().location

@description('Subnet ID for AKS nodes')
param aksSubnetId string

@description('ACR resource ID for role assignment')
param acrId string

@description('Number of benchmark nodes')
param nodeCount int = 4

var aksName = '${baseName}-aks'

resource aks 'Microsoft.ContainerService/managedClusters@2024-09-01' = {
  name: aksName
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    dnsPrefix: '${baseName}-dns'
    networkProfile: {
      networkPlugin: 'azure'
      networkPolicy: 'calico'
      serviceCidr: '10.1.0.0/16'
      dnsServiceIP: '10.1.0.10'
    }
    agentPoolProfiles: [
      {
        name: 'system'
        count: 1
        vmSize: 'Standard_D2s_v5'
        mode: 'System'
        osType: 'Linux'
        osSKU: 'AzureLinux'
        vnetSubnetID: aksSubnetId
        enableAutoScaling: false
      }
      {
        name: 'bench'
        count: nodeCount
        vmSize: 'Standard_D4s_v5'
        mode: 'User'
        osType: 'Linux'
        osSKU: 'AzureLinux'
        vnetSubnetID: aksSubnetId
        enableAutoScaling: false
        nodeTaints: [
          'workload=benchmark:NoSchedule'
        ]
        nodeLabels: {
          workload: 'benchmark'
        }
      }
    ]
  }
}

// Grant AKS kubelet identity AcrPull on ACR
var acrPullRoleId = '7f951dda-4ed3-4680-a7ca-43fe172d538d'

resource acrPull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(aks.id, acrId, acrPullRoleId)
  scope: resourceGroup()
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPullRoleId)
    principalId: aks.properties.identityProfile.kubeletidentity.objectId
    principalType: 'ServicePrincipal'
  }
}

output aksName string = aks.name
output aksId string = aks.id
