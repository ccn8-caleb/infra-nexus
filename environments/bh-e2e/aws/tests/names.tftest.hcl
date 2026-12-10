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
  assert {
    condition     = aws_iam_role.external_secrets[0].name == "bh-e2e-external-secrets"
    error_message = "the external-secrets role must be named bh-e2e-*, the only roles the bootstrap role can manage"
  }
  assert {
    condition     = aws_eks_pod_identity_association.external_secrets[0].namespace == "external-secrets" && aws_eks_pod_identity_association.external_secrets[0].service_account == "external-secrets"
    error_message = "the association must match external-secrets' service account in kubernetes/modules"
  }
  assert {
    condition     = aws_ssm_parameter.podinfo[0].name == "infra-nexus-podinfo" && aws_ssm_parameter.podinfo[0].type == "SecureString" && can(jsondecode(aws_ssm_parameter.podinfo[0].value).PODINFO_UI_MESSAGE)
    error_message = "the store-secret component reads infra-nexus-<app> as a JSON object of environment variables, and the bootstrap role may only manage infra-nexus-* parameters"
  }
  assert {
    condition     = output.flux_cluster_settings == { AWS_REGION = "us-east-1" }
    error_message = "Flux's cluster settings for EKS are the region"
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
  assert {
    condition     = length(aws_iam_role.external_secrets) == 0 && length(aws_ssm_parameter.podinfo) == 0 && output.flux_cluster_settings == null
    error_message = "enable_eks = false should create nothing for external-secrets"
  }
}
