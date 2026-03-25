targetScope = 'resourceGroup'

@description('Base name prefix for all resources (lowercase, no special chars)')
param baseName string

@description('Azure region for deployment')
param location string = resourceGroup().location

@description('Number of AKS benchmark nodes')
param nodeCount int = 4

// --- Modules ---

module network 'modules/network.bicep' = {
  name: 'network'
  params: {
    baseName: baseName
    location: location
  }
}

module acr 'modules/acr.bicep' = {
  name: 'acr'
  params: {
    baseName: baseName
    location: location
  }
}

module redis 'modules/redis.bicep' = {
  name: 'redis'
  params: {
    baseName: baseName
    location: location
    redisSubnetId: network.outputs.redisSubnetId
    vnetId: network.outputs.vnetId
  }
}

module aks 'modules/aks.bicep' = {
  name: 'aks'
  params: {
    baseName: baseName
    location: location
    aksSubnetId: network.outputs.aksSubnetId
    acrId: acr.outputs.acrId
    nodeCount: nodeCount
  }
}

// --- Outputs ---

output acrLoginServer string = acr.outputs.acrLoginServer
output acrName string = acr.outputs.acrName
output aksName string = aks.outputs.aksName
output redisHostName string = redis.outputs.redisHostName
output vnetName string = network.outputs.vnetName
