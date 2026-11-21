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
  subscription_id = "9e89ac34-d2e5-4a9e-ace9-780fa0064e9f"
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-portfolio"
  location = "westus2"
}
