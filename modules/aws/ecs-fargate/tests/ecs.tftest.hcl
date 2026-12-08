# Plan-only tests with a mock AWS provider: no credentials or cloud access.

mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
}

variables {
  name       = "test"
  vpc_id     = "vpc-123"
  subnet_ids = ["subnet-a", "subnet-b"]
  family     = "test-app"
  services   = { test-app = { desired_count = 1 }, test-app-pre = { desired_count = 0 } }
}

run "app_and_pre_environment" {
  command = plan

  assert {
    condition     = aws_ecs_service.this["test-app"].desired_count == 1 && aws_ecs_service.this["test-app-pre"].desired_count == 0
    error_message = "each service starts at its own desired count"
  }
  assert {
    condition     = aws_ecs_service.this["test-app-pre"].deployment_circuit_breaker[0].rollback
    error_message = "failed rollouts must roll back"
  }
  assert {
    condition     = aws_iam_role.execution.name == "test-ecs-execution" && aws_cloudwatch_log_group.this.name == "/test/ecs"
    error_message = "names are prefixed with var.name"
  }
  assert {
    condition     = jsondecode(aws_ecs_task_definition.this.container_definitions)[0].logConfiguration.options.awslogs-region == "us-east-1"
    error_message = "logs go to the provider's region"
  }
}

run "rejects_no_services" {
  command = plan
  variables {
    services = {}
  }
  expect_failures = [var.services]
}

run "rejects_no_subnets" {
  command = plan
  variables {
    subnet_ids = []
  }
  expect_failures = [var.subnet_ids]
}
