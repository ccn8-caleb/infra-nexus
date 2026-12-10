# aws/eks

An EKS cluster with one managed node group. Access goes through EKS access entries
(authentication mode `API`), not the `aws-auth` ConfigMap: whoever creates the cluster becomes
its admin, and `admin_principal_arns` adds more. Nodes can pull from ECR. The
[EKS Pod Identity](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html) agent is
installed, so a workload gets an IAM role from an `aws_eks_pod_identity_association` for its
service account, with no keys and no OIDC provider (`pod_identity_agent = false` leaves it out).

```hcl
module "eks" {
  source = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/eks?ref=v0.1.0"

  name       = "demo"
  subnet_ids = module.network.subnet_ids # at least two zones
  node_count = { desired = 1, min = 1, max = 1 }
}
```

The control plane costs about $0.10 an hour plus the nodes, and takes around 15 minutes to create.
Kubernetes objects aren't created here: apply them with `kubectl` or GitOps after
`aws eks update-kubeconfig --name <cluster_name>`.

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
| [aws_eks_access_entry.admins](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_entry) | resource |
| [aws_eks_access_policy_association.admins](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_policy_association) | resource |
| [aws_eks_addon.pod_identity_agent](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aws_eks_cluster.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster) | resource |
| [aws_eks_node_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_node_group) | resource |
| [aws_iam_role.cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy_attachment.cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_iam_role_policy_attachment.node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |

### Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| name | Name of the cluster, and the prefix of its IAM roles (`<name>-eks-cluster`, `<name>-eks-node`) and node group (`<name>-nodes`). | `string` | n/a | yes |
| subnet\_ids | Subnets of the control plane's network interfaces and the nodes. EKS requires subnets in at least two availability zones. | `list(string)` | n/a | yes |
| admin\_principal\_arns | IAM users or roles to make cluster admins, besides whoever creates the cluster (who always is). | `list(string)` | `[]` | no |
| endpoint\_public\_access | Reach the API server from the internet (true) or only from inside the VPC (false). | `bool` | `true` | no |
| kubernetes\_version | Kubernetes version. Null takes EKS's default for new clusters. | `string` | `null` | no |
| node\_ami\_type | AMI type of the nodes. | `string` | `"AL2023_x86_64_STANDARD"` | no |
| node\_count | Size of the node group: desired, min and max nodes. | `object({ desired = number, min = number, max = number })` | <pre>{<br/>  "desired": 1,<br/>  "max": 1,<br/>  "min": 1<br/>}</pre> | no |
| node\_instance\_type | Instance type of the nodes. | `string` | `"t3.medium"` | no |
| pod\_identity\_agent | Install the EKS Pod Identity agent add-on, so pods can get IAM roles through aws\_eks\_pod\_identity\_association. | `bool` | `true` | no |

### Outputs

| Name | Description |
| ---- | ----------- |
| cluster\_arn | The cluster's ARN. |
| cluster\_endpoint | The API server's URL. |
| cluster\_name | The cluster's name, for aws eks update-kubeconfig. |
| node\_role\_arn | The nodes' IAM role, to give them more access (other registries, S3). |
<!-- END_TF_DOCS -->
