# Plan-only tests with a mock AWS provider: no credentials or cloud access.
# The mock doesn't render policy documents, so the trust policy's contents
# aren't checked here; variable validation guards its subjects.

mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  override_resource {
    target = aws_iam_openid_connect_provider.github
    values = { arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com" }
  }
  override_data {
    target = data.aws_iam_openid_connect_provider.github
    values = { arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com" }
  }
}

variables {
  role_name = "test-github"
  subjects  = ["repo:owner/app:environment:e2e"]
}

run "creates_the_provider" {
  command = plan

  assert {
    condition     = length(aws_iam_openid_connect_provider.github) == 1 && length(data.aws_iam_openid_connect_provider.github) == 0
    error_message = "the provider is created by default"
  }
  assert {
    condition     = aws_iam_role.this.max_session_duration == 3600
    error_message = "sessions last an hour by default"
  }
}

run "uses_an_existing_provider" {
  command = plan
  variables {
    create_oidc_provider = false
    managed_policy_arns  = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
  }

  assert {
    condition     = length(aws_iam_openid_connect_provider.github) == 0 && output.oidc_provider_arn == "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
    error_message = "an existing provider is looked up, not created"
  }
  assert {
    condition     = length(aws_iam_role_policy_attachment.managed) == 1
    error_message = "managed policies are attached"
  }
}

run "rejects_a_wildcard_subject" {
  command = plan
  variables {
    subjects = ["repo:owner/app:*"]
  }
  expect_failures = [var.subjects]
}

run "rejects_no_subjects" {
  command = plan
  variables {
    subjects = []
  }
  expect_failures = [var.subjects]
}

run "accepts_the_longest_session" {
  command = plan
  variables {
    max_session_duration = 43200
  }

  assert {
    condition     = aws_iam_role.this.max_session_duration == 43200
    error_message = "a 12-hour session is the longest IAM allows"
  }
}

run "rejects_a_session_under_an_hour" {
  command = plan
  variables {
    max_session_duration = 3599
  }
  expect_failures = [var.max_session_duration]
}

run "rejects_a_session_over_12_hours" {
  command = plan
  variables {
    max_session_duration = 43201
  }
  expect_failures = [var.max_session_duration]
}
