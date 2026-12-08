# aws/network-public

A VPC with one public subnet per availability zone, an internet gateway and a route table. There's
no NAT gateway (about $32 a month each), so whatever runs here needs a public IP to reach
registries and AWS APIs. It suits test and short-lived environments; a production network with
private subnets is a different module.

Nothing in it accepts inbound traffic by itself: that's up to the security groups of what you
put in it.

```hcl
module "network" {
  source = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/network-public?ref=<commit>"

  name        = "demo"
  cidr_block  = "10.42.0.0/16" # the default
  az_count    = 2              # EKS needs at least 2
  subnet_tags = { "kubernetes.io/role/elb" = "1" }
}
```

Outputs: `vpc_id`, `subnet_ids` (in zone order) and `azs`. Inputs: [`variables.tf`](variables.tf).
