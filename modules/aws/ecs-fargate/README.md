# aws/ecs-fargate

An ECS Fargate cluster for services that a deploy tool (such as `bh release`) updates. Terraform
creates the cluster, the task execution role, a log group (`/<name>/ecs`), an outbound-only
security group, a starting task definition and the services. After that the services' task
definition and desired count belong to the deploy tool, and Terraform doesn't put them back.

Every service runs the same task definition family, so an app and its idle pre-environment for
canary deploys are two entries in `services`. Failed rollouts roll back (deployment circuit
breaker), so a deploy tool sees `rolloutState: FAILED` instead of waiting for its timeout.

```hcl
module "ecs" {
  source = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/ecs-fargate?ref=<commit>"

  name       = "demo"
  vpc_id     = module.network.vpc_id
  subnet_ids = module.network.subnet_ids
  family     = "demo-app"
  services = {
    demo-app     = { desired_count = 1 }
    demo-app-pre = { desired_count = 0 } # canary pre-environment
  }
}
```

The image registry isn't part of it: create an `aws_ecr_repository` next to it.

## Reference

Generated from the module's variables and outputs by `make docs`.

<!-- BEGIN_TF_DOCS -->
### Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| aws | >= 6.0 |

### Providers

| Name | Version |
| ---- | ------- |
| aws | >= 6.0 |

### Resources

| Name | Type |
| ---- | ---- |
| [aws_cloudwatch_log_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_ecs_cluster.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster) | resource |
| [aws_ecs_service.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service) | resource |
| [aws_ecs_task_definition.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition) | resource |
| [aws_iam_role.execution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy_attachment.execution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_security_group.tasks](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |

### Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| family | Task definition family, and the name of its one container. The deploy tool registers new revisions of it. | `string` | n/a | yes |
| name | Name of the cluster, and the prefix of the execution role, security group and log group (`/<name>/ecs`). | `string` | n/a | yes |
| services | Services to run the family in, by name, with their starting task count. For canary deploys, an app and its pre-environment: { app = { desired\_count = 1 }, app-pre = { desired\_count = 0 } }. | `map(object({ desired_count = number }))` | n/a | yes |
| subnet\_ids | Subnets the tasks run in. | `list(string)` | n/a | yes |
| vpc\_id | VPC of the tasks' security group. | `string` | n/a | yes |
| assign\_public\_ip | Give tasks a public IP, so public subnets without a NAT gateway can still pull images. Turn off in private subnets. | `bool` | `true` | no |
| container\_port | Port the container listens on. | `number` | `80` | no |
| cpu | Task CPU units (256 = 0.25 vCPU). Must be a Fargate combination with memory. | `string` | `"256"` | no |
| image | Image of the starting task definition, used until the first deploy. | `string` | `"public.ecr.aws/nginx/nginx:stable-alpine"` | no |
| log\_retention\_days | Days to keep the tasks' logs. | `number` | `7` | no |
| memory | Task memory in MiB. | `string` | `"512"` | no |

### Outputs

| Name | Description |
| ---- | ----------- |
| cluster\_name | The cluster's name. |
| execution\_role\_arn | The task execution role, for task definitions the deploy tool registers. |
| family | The task definition family the deploy tool registers revisions of. |
| log\_group\_name | The tasks' CloudWatch log group. |
| security\_group\_id | The tasks' security group, to allow traffic in from a load balancer. |
| service\_names | The services' names, keyed like var.services. |
<!-- END_TF_DOCS -->
