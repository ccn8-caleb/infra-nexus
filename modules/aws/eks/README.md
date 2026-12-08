# aws/eks

An EKS cluster with one managed node group. Access goes through EKS access entries
(authentication mode `API`), not the `aws-auth` ConfigMap: whoever creates the cluster becomes
its admin, and `admin_principal_arns` adds more. Nodes can pull from ECR.

```hcl
module "eks" {
  source = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/eks?ref=<commit>"

  name       = "demo"
  subnet_ids = module.network.subnet_ids # at least two zones
  node_count = { desired = 1, min = 1, max = 1 }
}
```

The control plane costs about $0.10 an hour plus the nodes, and takes around 15 minutes to create.
Kubernetes objects aren't created here: apply them with `kubectl` or GitOps after
`aws eks update-kubeconfig --name <cluster_name>`.

Outputs: `cluster_name`, `cluster_arn`, `cluster_endpoint`, `node_role_arn`. Inputs:
[`variables.tf`](variables.tf).
