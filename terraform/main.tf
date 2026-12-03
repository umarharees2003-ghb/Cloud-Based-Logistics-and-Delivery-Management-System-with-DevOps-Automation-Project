terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}

  resource_provider_registrations = "none"
}

# Existing Resource Group
data "azurerm_resource_group" "routeflow" {
  name = "routeflow-rg"
}

variable "vm_size" {
  type    = string
  default = "Standard_B2s"
}

variable "trusted_ip" {
  type = string
}

# Virtual Network
resource "azurerm_virtual_network" "routeflow" {
  name                = "routeflow-vnet"
  location            = var.deployment_region
  resource_group_name = data.azurerm_resource_group.routeflow.name
  address_space       = ["10.0.0.0/16"]
}

# Subnet
resource "azurerm_subnet" "routeflow" {
  name                 = "routeflow-subnet"
  resource_group_name  = data.azurerm_resource_group.routeflow.name
  virtual_network_name = azurerm_virtual_network.routeflow.name
  address_prefixes     = ["10.0.1.0/24"]
}

# Public IP
resource "azurerm_public_ip" "routeflow" {
  name                = "routeflow-public-ip"
  location            = var.deployment_region
  resource_group_name = data.azurerm_resource_group.routeflow.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# Network Security Group
resource "azurerm_network_security_group" "routeflow" {
  name                = "routeflow-nsg"
  location            = var.deployment_region
  resource_group_name = data.azurerm_resource_group.routeflow.name

  security_rule {
    name                       = "Allow-SSH"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.trusted_ip
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Allow-HTTP"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Allow-HTTPS"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# Network Interface
resource "azurerm_network_interface" "routeflow" {
  name                = "routeflow-nic"
  location            = var.deployment_region
  resource_group_name = data.azurerm_resource_group.routeflow.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.routeflow.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.routeflow.id
  }
}

# Associate Security Group
resource "azurerm_network_interface_security_group_association" "routeflow" {
  network_interface_id      = azurerm_network_interface.routeflow.id
  network_security_group_id = azurerm_network_security_group.routeflow.id
}

# Azure Virtual Machine
resource "azurerm_linux_virtual_machine" "routeflow" {
  name                = "routeflow-vm"
  resource_group_name = data.azurerm_resource_group.routeflow.name
  location            = var.deployment_region
  size                = var.vm_size
  admin_username      = "azureuser"

  disable_password_authentication = true

  network_interface_ids = [
    azurerm_network_interface.routeflow.id
  ]

  admin_ssh_key {
    username   = "azureuser"
    public_key = file(pathexpand("~/.ssh/routeflow_azure.pub"))
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }

  tags = {
    Project     = "RouteFlow"
    Environment = "University"
    ManagedBy   = "Terraform"
  }
}

# Outputs
output "resource_group_name" {
  value = data.azurerm_resource_group.routeflow.name
}

output "location" {
  value = var.deployment_region
}

output "public_ip" {
  value = azurerm_public_ip.routeflow.ip_address
}

output "vm_name" {
  value = azurerm_linux_virtual_machine.routeflow.name
}

output "ssh_command" {
  value = "ssh -i ~/.ssh/routeflow_azure azureuser@${azurerm_public_ip.routeflow.ip_address}"
}
