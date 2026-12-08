# Plan-only, with a mock AWS provider. build-helpers' e2e runner and the
# bootstrap role's IAM scope (bh-e2e-*) rely on these names.

mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
  override_data {
    target = module.network.data.aws_availability_zones.available
    values = { names = ["us-east-1a", "us-east-1b", "us-east-1c"] }
  }
}

run "names_bh_expects" {
  command = plan

  assert {
    condition     = output.ecs_cluster == "bh-e2e" && output.ecs_service == "bh-e2e-app" && output.ecs_pre_service == "bh-e2e-app-pre" && output.ecs_task_family == "bh-e2e-app"
    error_message = "ECS names changed"
  }
  assert {
    condition     = output.eks_cluster == "bh-e2e"
    error_message = "EKS cluster name changed"
  }
  assert {
    condition     = output.DEST_IMAGE == "bh-e2e-app"
    error_message = "ECR repository name changed"
  }
}

run "ecs_only" {
  command = plan
  variables {
    enable_eks = false
  }

  assert {
    condition     = output.eks_cluster == null && length(module.eks) == 0
    error_message = "enable_eks = false should create no EKS cluster"
  }
}
