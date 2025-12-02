############################
# Azure Machine Learning – pełny zestaw zależności
# Region: polandcentral
############################

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.80"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.9"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

# Dane o kliencie/subskrypcji – potrzebne do Key Vault i wygodnych outputów (URL)
data "azurerm_client_config" "current" {}
data "azurerm_subscription" "current" {}

# ---- Lokalne nazwy zasobów ----
locals {
  student_id    = "48755"
  location      = "polandcentral"
  rg_name       = "rg-aml-${local.student_id}"
  sa_name       = "stor${local.student_id}"
  kv_name       = "kv${local.student_id}"
  la_name       = "la${local.student_id}"
  ai_name       = "ai${local.student_id}"
  acr_name      = "acr${local.student_id}"
  aml_ws_name   = "amlws-${local.student_id}"
}

resource "azurerm_resource_group" "aml" {
  name     = local.rg_name
  location = local.location
}

# Wait for resource group to be fully provisioned
resource "time_sleep" "wait_for_rg" {
  depends_on = [azurerm_resource_group.aml]
  create_duration = "30s"
}

# ---- Storage Account dla AML ----
resource "azurerm_storage_account" "aml" {
  name                               = local.sa_name
  resource_group_name                = azurerm_resource_group.aml.name
  location                           = azurerm_resource_group.aml.location
  account_tier                       = "Standard"
  account_replication_type           = "LRS"
  allow_nested_items_to_be_public    = false
  min_tls_version                    = "TLS1_2"

  depends_on = [time_sleep.wait_for_rg]

  timeouts {
    create = "30m"
    update = "30m"
    delete = "30m"
  }
}

# ---- Log Analytics Workspace (monitoring) ----
resource "azurerm_log_analytics_workspace" "aml" {
  name                = local.la_name
  location            = azurerm_resource_group.aml.location
  resource_group_name = azurerm_resource_group.aml.name
  sku                 = "PerGB2018"
  retention_in_days   = 30

  depends_on = [time_sleep.wait_for_rg]

  timeouts {
    create = "30m"
    update = "30m"
    delete = "30m"
  }
}

# Wait for Log Analytics to be fully provisioned
resource "time_sleep" "wait_for_la" {
  depends_on = [azurerm_log_analytics_workspace.aml]
  create_duration = "60s"
}

# ---- Application Insights (workspace-based) ----
resource "azurerm_application_insights" "aml" {
  name                = local.ai_name
  location            = azurerm_resource_group.aml.location
  resource_group_name = azurerm_resource_group.aml.name
  application_type    = "web"
  workspace_id        = azurerm_log_analytics_workspace.aml.id

  depends_on = [time_sleep.wait_for_la]

  timeouts {
    create = "30m"
    update = "30m"
    delete = "30m"
  }
}

# ---- Key Vault (sekrety AML) ----
resource "azurerm_key_vault" "aml" {
  name                              = local.kv_name
  resource_group_name               = azurerm_resource_group.aml.name
  location                          = azurerm_resource_group.aml.location
  tenant_id                         = data.azurerm_client_config.current.tenant_id
  sku_name                          = "standard"
  purge_protection_enabled          = false
  soft_delete_retention_days        = 7
  enabled_for_deployment            = true
  enabled_for_template_deployment   = true
  public_network_access_enabled     = true

  access_policy {
    tenant_id = data.azurerm_client_config.current.tenant_id
    object_id = data.azurerm_client_config.current.object_id
    secret_permissions = ["Get", "List", "Set", "Delete", "Purge", "Recover", "Backup", "Restore"]
  }

  depends_on = [time_sleep.wait_for_rg]

  timeouts {
    create = "30m"
    update = "30m"
    delete = "30m"
  }
}

# ---- Azure Container Registry ----
resource "azurerm_container_registry" "aml" {
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.aml.name
  location            = azurerm_resource_group.aml.location
  sku                 = "Basic"
  admin_enabled       = true

  depends_on = [time_sleep.wait_for_rg]

  timeouts {
    create = "30m"
    update = "30m"
    delete = "30m"
  }
}

# ---- Azure Machine Learning Workspace (v2) ----
resource "azurerm_machine_learning_workspace" "aml" {
  name                    = local.aml_ws_name
  location                = azurerm_resource_group.aml.location
  resource_group_name     = azurerm_resource_group.aml.name

  application_insights_id = azurerm_application_insights.aml.id
  key_vault_id            = azurerm_key_vault.aml.id
  storage_account_id      = azurerm_storage_account.aml.id
  container_registry_id   = azurerm_container_registry.aml.id

  identity {
    type = "SystemAssigned"
  }

  public_network_access_enabled = true
  description                   = "AML workspace for lab (polandcentral)"

  depends_on = [
    azurerm_storage_account.aml,
    azurerm_application_insights.aml,
    azurerm_key_vault.aml,
    azurerm_container_registry.aml
  ]

  timeouts {
    create = "60m"
    update = "60m"
    delete = "60m"
  }
}

# ---- Outputs ----
output "aml_workspace_name" {
  value       = azurerm_machine_learning_workspace.aml.name
  description = "Nazwa AML Workspace"
}

output "aml_workspace_id" {
  value       = azurerm_machine_learning_workspace.aml.id
  description = "Resource ID AML Workspace"
}

output "aml_portal_url" {
  value       = "Link do AML w przeglądarce: https://ml.azure.com/?wsid=${azurerm_machine_learning_workspace.aml.id}"
  description = "Szybkie przejście do AML w przeglądarce"
}
