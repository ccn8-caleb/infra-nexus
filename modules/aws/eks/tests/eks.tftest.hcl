# Plan-only tests with a mock AWS provider: no credentials or cloud access.

mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
}

variables {
  name       = "test"
  subnet_ids = ["subnet-a", "subnet-b"]
}

run "cluster_with_one_node" {
  command = plan
  variables {
    admin_principal_arns = ["arn:aws:iam::123456789012:role/ci"]
  }

  assert {
    condition     = aws_eks_cluster.this.access_config[0].authentication_mode == "API"
    error_message = "access goes through access entries"
  }
  assert {
    condition     = aws_eks_node_group.this.scaling_config[0].desired_size == 1 && aws_eks_node_group.this.node_group_name == "test-nodes"
    error_message = "one node by default, in test-nodes"
  }
  assert {
    condition     = length(aws_eks_access_policy_association.admins) == 1
    error_message = "each extra admin gets the cluster admin policy"
  }
  assert {
    condition     = contains(keys(aws_iam_role_policy_attachment.node), "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly")
    error_message = "nodes can pull from ECR"
  }
  assert {
    condition     = length(aws_eks_addon.pod_identity_agent) == 1 && aws_eks_addon.pod_identity_agent[0].addon_name == "eks-pod-identity-agent"
    error_message = "the Pod Identity agent is installed by default"
  }
}

run "without_pod_identity_agent" {
  command = plan
  variables {
    pod_identity_agent = false
  }

  assert {
    condition     = length(aws_eks_addon.pod_identity_agent) == 0
    error_message = "pod_identity_agent = false installs no agent"
  }
}

run "rejects_one_subnet" {
  command = plan
  variables {
    subnet_ids = ["subnet-a"]
  }
  expect_failures = [var.subnet_ids]
}

run "rejects_min_above_desired" {
  command = plan
  variables {
    node_count = { desired = 1, min = 2, max = 3 }
  }
  expect_failures = [var.node_count]
}
