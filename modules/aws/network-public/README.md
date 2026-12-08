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
| [aws_internet_gateway.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/internet_gateway) | resource |
| [aws_route_table.public](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table) | resource |
| [aws_route_table_association.public](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association) | resource |
| [aws_subnet.public](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet) | resource |
| [aws_vpc.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc) | resource |

### Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| name | Name of the VPC, and the prefix of its subnets' and route table's Name tags. | `string` | n/a | yes |
| az\_count | How many availability zones get a public subnet, taken in order from the region's available zones. EKS needs at least 2. | `number` | `2` | no |
| cidr\_block | The VPC's address range. | `string` | `"10.42.0.0/16"` | no |
| subnet\_newbits | Bits added to the VPC's prefix for each subnet: 8 turns a /16 into /24 subnets. | `number` | `8` | no |
| subnet\_tags | Extra tags on the subnets only, such as kubernetes.io/role/elb = 1 for EKS load balancers. Tags for every resource belong in the provider's default\_tags. | `map(string)` | `{}` | no |

### Outputs

| Name | Description |
| ---- | ----------- |
| azs | The availability zones the subnets are in. |
| subnet\_ids | The public subnets' IDs, one per availability zone, in the order of azs. |
| vpc\_id | The VPC's ID. |
<!-- END_TF_DOCS -->
