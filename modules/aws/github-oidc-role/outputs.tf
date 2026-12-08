output "role_arn" {
  description = "The role's ARN, for aws-actions/configure-aws-credentials' role-to-assume."
  value       = aws_iam_role.this.arn
}

output "role_name" {
  description = "The role's name, to attach inline policies to."
  value       = aws_iam_role.this.name
}

output "oidc_provider_arn" {
  description = "The GitHub OIDC provider's ARN, created or found."
  value       = local.oidc_provider_arn
}
