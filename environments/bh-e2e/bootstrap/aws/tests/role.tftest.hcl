# Plan-only, with a mock AWS provider. The role's name is stored in GitHub
# (E2E_AWS_ROLE_ARN), so it mustn't change.

mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
}

run "role_and_openbao_user" {
  command = plan

  assert {
    condition     = module.e2e_role.role_name == "bh-e2e-github-e2e"
    error_message = "the e2e role's name changed"
  }
  assert {
    condition     = length(aws_iam_user.openbao) == 1
    error_message = "the OpenBao user is created by default"
  }
}
