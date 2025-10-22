@allowed([
  'Dev'
  'Prod'
])
param Tags string


@description('VirtualNetwork Name')
param VirtualNetworkName string

@description('Location')
param Location string

@description('Address Prefix Vnet')
param VnetAddressPrefixes string

@description('Subnet1')
param Subnet1 string
param subnet1prefix string = '172.16.0.0/23'


@description('Subnet2')
param Subnet2 string
param subnet2prefix string = '172.16.2.0/23'


@description('SubnetBastion')
param Subnet3prefix string = '172.16.4.0/26'

@maxLength(20)
@description('Nombre NIC VM1')
param nicname string = uniqueString(resourceGroup().id)

@description('Private DNS Zone Name')
param privatednszoneName string

@maxLength(20)
@description('VM name')
param vmName string = uniqueString(resourceGroup().id)

@description('AdminUsername')
param AdminUsername string

@description('AdminPassword')
@secure()
param AdminPassword string

@maxLength(24)
@description('StorageAccount Name')
param storageaccountName string = 'jocma1${uniqueString(resourceGroup().location)}'
@maxLength(24)
param fileshareName string = 'fileshare1${uniqueString(resourceGroup().id)}'

var imageReference = {
  'Ubuntu-2004': {
    publisher: 'Canonical'
    offer: '0001-com-ubuntu-server-focal'
    sku: '20_04-lts-gen2'
    version: 'latest'
  }
}


//Virtual Network
resource VirtualNetwork 'Microsoft.Network/virtualNetworks@2024-10-01'={
  name: VirtualNetworkName
  location:Location
  properties:{
    addressSpace: {
      addressPrefixes: [
        VnetAddressPrefixes
      ]
    }
    subnets: [
      { 
        name: Subnet1
        properties: {
          addressPrefix: subnet1prefix
        
        }
      }
    ]
  }
  tags: {
    Environment: Tags
  }
  
}

resource vnetsubnet2 'Microsoft.Network/virtualNetworks/subnets@2024-10-01' = {
  name: Subnet2
  parent: VirtualNetwork
  properties: {
    addressPrefix: subnet2prefix
  }
}

resource vnetBastionSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-10-01' = {
  name: 'AzureBastionSubnet'
  parent: VirtualNetwork
  properties: {
    addressPrefix: Subnet3prefix
  }
}

resource BastionPublicIpAddress 'Microsoft.Network/publicIPAddresses@2024-10-01' = {
  name: 'BastionPublicIpAddress${uniqueString(Location)}'
  location: Location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAddressVersion: 'IPv4'
    publicIPAllocationMethod: 'Static'
    deleteOption: 'Delete'
  }

}

resource nicvm 'Microsoft.Network/networkInterfaces@2024-10-01'= {
  name: nicname
  location: Location
  properties: {
    ipConfigurations: [
      { 
        name: nicname
        properties: {
          subnet: {
            id: VirtualNetwork.properties.subnets[0].id
          }
        }
      }
    ]
  }

  tags: {
    Environment: Tags
  }
}

resource Bastion 'Microsoft.Network/bastionHosts@2024-10-01' = {
  name: 'azurebastion${uniqueString(resourceGroup().id)}'
  location: Location
  dependsOn: [
  ]
  properties: {
    enableFileCopy: true
    ipConfigurations: [
      { 
        name: 'bastion-ipconfig1'
        properties: {
          subnet: { 
            id: vnetBastionSubnet.id
          }
          
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: BastionPublicIpAddress.id
          }
        }
      }
    ]
  }
  sku: {
    name:'Standard' 
  }
   tags:{
    Environment: Tags
  }
}


resource privatedns 'Microsoft.Network/privateDnsZones@2024-06-01'= { 
  name: privatednszoneName
  location: 'Global'
  
resource privatednslink 'virtualNetworkLinks' = {
  name: privatednszoneName
  location: 'Global'
  properties:{
    registrationEnabled: true
    virtualNetwork: {
      id: VirtualNetwork.id
    }
  }
}
tags: {
  Environment: Tags
}
dependsOn: [
  VirtualNetwork
]
}

//Virtual Machine
resource vm 'Microsoft.Compute/virtualMachines@2025-04-01' = {
  name: vmName
  location: Location
  properties: {
    hardwareProfile: {
      vmSize: 'Standard_D2s_v3'
    }
    osProfile: {
      computerName: vmName
      adminUsername: AdminUsername
      adminPassword: AdminPassword
    }
    storageProfile: {
    osDisk: {
      createOption: 'FromImage'
      managedDisk: {
        storageAccountType: 'Premium_LRS'
      }
    }
    imageReference: imageReference['Ubuntu-2004']
    }
    networkProfile: {
      networkInterfaces: [
        {id: nicvm.id
        }
      ]
    }
  }
  tags: {
    Environment: Tags
  }
}

resource storageaccount 'Microsoft.Storage/storageAccounts@2024-01-01' = {
  name: storageaccountName
  location: Location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    publicNetworkAccess: 'Enabled'
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
    accessTier: 'Hot'
    allowSharedKeyAccess:true
    supportsHttpsTrafficOnly: true 
    minimumTlsVersion: 'TLS1_2'
    }
  tags: {
    Environment: Tags
  }
}

resource fileshare 'Microsoft.Storage/storageAccounts/fileServices/shares@2025-01-01' = {
  name: '${storageaccountName}/default/${fileshareName}'
dependsOn: [
  storageaccount
]
}

