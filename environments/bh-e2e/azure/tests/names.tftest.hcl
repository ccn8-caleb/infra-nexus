# Plan-only, with mock providers. build-helpers' e2e runner reads these
# outputs as bh's pipeline variables, so the names mustn't change.
#
# The AKS cluster isn't planned here: its AcrPull assignment reads the
# kubelet_identity block, which only Azure fills in, and a mock provider
# leaves it empty (mocks can't fill in a block). So neither is what needs
# the cluster: external-secrets' identity, its federated credential and the
# Key Vault (external-secrets.tf). build-helpers' end-to-end tests create
# them on real Azure.

mock_provider "azurerm" {}

mock_provider "random" {
  override_during = plan
  override_resource {
    target = random_string.suffix
    values = { result = "abc123" }
  }
}

variables {
  enable_aks = false
}

run "names_bh_expects" {
  command = plan

  assert {
    condition     = output.DEST_IMAGE == "bh-e2e-app" && output.CONTAINER_GROUP == "bh-e2e-rg"
    error_message = "the image or resource group name changed"
  }
  assert {
    condition     = output.aca_app == "bh-e2e-app" && output.aca_pre_app == "bh-e2e-app-pre"
    error_message = "the container app names changed"
  }
  assert {
    condition     = azurerm_container_registry.this.name == "bhe2eabc123"
    error_message = "the registry name should be the prefix without hyphens, then the random suffix"
  }
}

run "pre_environment_scales_to_zero" {
  command = plan

  assert {
    condition     = azurerm_container_app.app["main"].template[0].min_replicas == 1 && azurerm_container_app.app["pre"].template[0].min_replicas == 0
    error_message = "the app should run 1 replica and its pre-environment none"
  }
  assert {
    condition     = length(azurerm_role_assignment.aca_pull) == 1
    error_message = "the apps should pull with their identity's AcrPull role"
  }
}

run "registry_only" {
  command = plan
  variables {
    enable_aca = false
  }

  assert {
    condition     = output.aca_app == null && output.aca_pre_app == null && output.aks_cluster == null
    error_message = "disabled targets should output null"
  }
  assert {
    condition     = length(azurerm_container_app.app) == 0 && length(azurerm_role_assignment.aca_pull) == 0 && length(azurerm_kubernetes_cluster.this) == 0 && length(azurerm_role_assignment.aks_pull) == 0
    error_message = "disabled targets should create nothing"
  }
}
