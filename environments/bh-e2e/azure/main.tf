# Reference environment on Azure for bh's end-to-end tests: an Azure
# Container Registry, a Container Apps environment with an app and its
# pre-environment, and an AKS cluster with Microsoft Entra ID sign-in.
# Built to be created, tested against and destroyed in one go.
# See README.md here; build-helpers' docs/guides/reference-environments.md
# explains running the tests.

terraform {
  required_version = ">= 1.9"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 5.15" }
    random  = { source = "hashicorp/random", version = "~> 3.9" }
    time    = { source = "hashicorp/time", version = "~> 0.13" }
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id # null: from ARM_SUBSCRIPTION_ID or the az CLI
}

data "azurerm_client_config" "current" {}

locals {
  tags = { "bh-e2e" = var.name, "managed-by" = "terraform", "env" = var.env_tag, "owner" = var.owner_tag }
}

resource "azurerm_resource_group" "this" {
  name     = "${var.name}-rg"
  location = var.location
  tags     = local.tags
}

# Registry and Key Vault names are global, hence the suffix (registry names
# are alphanumeric only).
resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_container_registry" "this" {
  name                = "${replace(var.name, "-", "")}${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = local.tags
}
