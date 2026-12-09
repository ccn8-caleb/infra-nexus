# Plan-only, with mock providers. The app registration's outputs are stored
# in GitHub (E2E_AZURE_CLIENT_ID and the rest), and only jobs in
# build-helpers' e2e environment may sign in as it, so neither may change.

mock_provider "azurerm" {
  # The role assignments' scope is validated as an Azure ID.
  mock_data "azurerm_subscription" {
    defaults = {
      id              = "/subscriptions/00000000-0000-0000-0000-000000000000"
      subscription_id = "00000000-0000-0000-0000-000000000000"
    }
  }
}

mock_provider "azuread" {
  mock_data "azuread_application_published_app_ids" {
    defaults = { result = { MicrosoftGraph = "00000003-0000-0000-c000-000000000000" } }
  }
  # IDs the provider validates as UUIDs or application paths.
  mock_resource "azuread_application" {
    defaults = {
      id        = "/applications/33333333-3333-3333-3333-333333333333"
      object_id = "33333333-3333-3333-3333-333333333333"
      client_id = "44444444-4444-4444-4444-444444444444"
    }
  }
  mock_resource "azuread_service_principal" {
    defaults = { object_id = "55555555-5555-5555-5555-555555555555" }
  }
  mock_data "azuread_service_principal" {
    defaults = {
      object_id = "66666666-6666-6666-6666-666666666666"
      app_role_ids = {
        "Application.ReadWrite.OwnedBy" = "18a4783c-866b-4cc7-a460-3d5e5662c884"
        "Application.ReadWrite.All"     = "1bfefb4e-e0b5-418b-a88f-73c46d2cc8e9"
      }
    }
  }
}

run "app_and_sign_in" {
  command = plan

  assert {
    condition     = azuread_application.e2e.display_name == "bh-e2e-github"
    error_message = "the app registration's name changed"
  }
  assert {
    condition     = azuread_application_federated_identity_credential.github.subject == "repo:ccn8-caleb/build-helpers:environment:e2e"
    error_message = "only build-helpers' e2e environment should be able to sign in"
  }
}

run "openbao_engine_owns_only_its_apps" {
  command = plan

  assert {
    condition     = length(azuread_application.openbao) == 1 && azuread_application.openbao[0].display_name == "bh-e2e-github-openbao"
    error_message = "the OpenBao engine's app is created by default"
  }
  assert {
    condition     = azuread_app_role_assignment.openbao_graph[0].app_role_id == "18a4783c-866b-4cc7-a460-3d5e5662c884"
    error_message = "the engine should get Application.ReadWrite.OwnedBy by default"
  }
  assert {
    condition     = length(azuread_application_owner.openbao_e2e) == 1 && length(azuread_application_owner.openbao_self) == 1
    error_message = "the engine should own the e2e app and its own app"
  }
}

run "all_apps_fallback" {
  command = plan
  variables {
    openbao_graph_permission = "Application.ReadWrite.All"
  }

  assert {
    condition     = azuread_app_role_assignment.openbao_graph[0].app_role_id == "1bfefb4e-e0b5-418b-a88f-73c46d2cc8e9"
    error_message = "the fallback should grant Application.ReadWrite.All"
  }
}

run "without_openbao" {
  command = plan
  variables {
    openbao_engine = false
  }

  assert {
    condition     = length(azuread_application.openbao) == 0 && length(azuread_app_role_assignment.openbao_graph) == 0 && output.OPENBAO_AZURE_APP_ID == null
    error_message = "openbao_engine = false should create no engine identity"
  }
}

run "rejects_other_graph_permissions" {
  command = plan
  variables {
    openbao_graph_permission = "Directory.ReadWrite.All"
  }
  expect_failures = [var.openbao_graph_permission]
}
