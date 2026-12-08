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

Outputs: `cluster_name`, `service_names`, `family`, `execution_role_arn`, `security_group_id`,
`log_group_name`. Inputs: [`variables.tf`](variables.tf).
