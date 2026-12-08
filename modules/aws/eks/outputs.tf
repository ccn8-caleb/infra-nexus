output "cluster_name" {
  description = "The cluster's name, for aws eks update-kubeconfig."
  value       = aws_eks_cluster.this.name
}

output "cluster_arn" {
  description = "The cluster's ARN."
  value       = aws_eks_cluster.this.arn
}

output "cluster_endpoint" {
  description = "The API server's URL."
  value       = aws_eks_cluster.this.endpoint
}

output "node_role_arn" {
  description = "The nodes' IAM role, to give them more access (other registries, S3)."
  value       = aws_iam_role.node.arn
}
