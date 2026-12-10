# What external-secrets on AKS (kubernetes/modules) reads secrets
# with: a managed identity its service account signs in as through workload
# identity, so the cluster holds no Azure secrets, and the secret the
# reference app uses, in a Key Vault. Only with AKS.

resource "azurerm_user_assigned_identity" "external_secrets" {
  count               = var.enable_aks ? 1 : 0
  name                = "${var.name}-external-secrets"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

# Trusts tokens the cluster issues for one service account: the one the
# external-secrets chart creates, in its namespace
# (kubernetes/modules/external-secrets).
resource "azurerm_federated_identity_credential" "external_secrets" {
  count                     = var.enable_aks ? 1 : 0
  name                      = "aks-external-secrets"
  user_assigned_identity_id = azurerm_user_assigned_identity.external_secrets[0].id
  issuer                    = azurerm_kubernetes_cluster.this[0].oidc_issuer_url
  subject                   = "system:serviceaccount:external-secrets:external-secrets"
  audience                  = ["api://AzureADTokenExchange"]
}

# Access by Azure RBAC, not access policies. Purge protection is off so
# destroy can purge it (the provider's default), and its name is free again
# for the next run.
resource "azurerm_key_vault" "this" {
  count                      = var.enable_aks ? 1 : 0
  name                       = "${var.name}-${random_string.suffix.result}"
  resource_group_name        = azurerm_resource_group.this.name
  location                   = azurerm_resource_group.this.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = false
  soft_delete_retention_days = 7
  tags                       = local.tags
}

# Read-only for external-secrets.
resource "azurerm_role_assignment" "external_secrets_read" {
  count                = var.enable_aks ? 1 : 0
  scope                = azurerm_key_vault.this[0].id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.external_secrets[0].principal_id
}

# Whoever runs terraform writes the app's secret below.
resource "azurerm_role_assignment" "key_vault_writer" {
  count                = var.enable_aks ? 1 : 0
  scope                = azurerm_key_vault.this[0].id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# A new role assignment takes a while to reach Key Vault, which refuses the
# write until it has.
resource "time_sleep" "key_vault_writer" {
  count           = var.enable_aks ? 1 : 0
  create_duration = "60s"
  depends_on      = [azurerm_role_assignment.key_vault_writer]
}

# The reference app's settings: a JSON object, one key per environment
# variable, which the store-secret component (kubernetes/components/
# store-secret) reads as infra-nexus-<app>.
resource "azurerm_key_vault_secret" "podinfo" {
  count        = var.enable_aks ? 1 : 0
  name         = "infra-nexus-podinfo"
  value        = jsonencode({ PODINFO_UI_MESSAGE = "Hello from Azure Key Vault, through external-secrets" })
  key_vault_id = azurerm_key_vault.this[0].id
  depends_on   = [time_sleep.key_vault_writer]
}

# Was podinfo's message alone (infra-nexus-podinfo-message). The name changes
# too, so the secret is still replaced.
moved {
  from = azurerm_key_vault_secret.podinfo_message
  to   = azurerm_key_vault_secret.podinfo
}
