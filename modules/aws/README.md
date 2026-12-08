# AWS modules

| Module | What it creates |
| --- | --- |
| [`network-public`](network-public/README.md) | A VPC with one public subnet per availability zone and an internet gateway; no NAT gateway |
| [`ecs-fargate`](ecs-fargate/README.md) | An ECS Fargate cluster, its execution role, logs and security group, and services that a deploy tool updates |
| [`eks`](eks/README.md) | An EKS cluster with access entries and one managed node group |
| [`github-oidc-role`](github-oidc-role/README.md) | An IAM role GitHub Actions assumes through OIDC, without stored keys |

Every resource is tagged by the caller's provider `default_tags`, not by the modules. Kintsugi's
`tf-required-tags` policy asks for `env`, `owner` and `managed-by`:

```hcl
provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = { env = "dev", owner = "ccn8-caleb", "managed-by" = "terraform" }
  }
}
```

Each module needs Terraform 1.9 or later and the AWS provider 6.0 or later. Its inputs and
outputs, with descriptions, are in its `variables.tf` and `outputs.tf`.
