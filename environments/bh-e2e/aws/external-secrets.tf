# What external-secrets on EKS (kubernetes/modules) reads secrets
# with: an IAM role its service account gets through EKS Pod Identity, so
# the cluster holds no AWS keys, and the secret the reference app uses, in
# SSM Parameter Store. Only with EKS.

# EKS Pod Identity assumes the role for pods (the agent the eks module
# installs); the association below says which service account gets it.
data "aws_iam_policy_document" "external_secrets_assume" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "external_secrets" {
  count              = var.enable_eks ? 1 : 0
  name               = "${var.name}-external-secrets"
  assume_role_policy = data.aws_iam_policy_document.external_secrets_assume.json
}

# Read-only, and only the cluster's own parameters (named infra-nexus-*).
# external-secrets reads a parameter with GetParameter alone; SecureStrings
# under the AWS managed key (aws/ssm) need no KMS permission of their own.
data "aws_iam_policy_document" "external_secrets" {
  statement {
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter/infra-nexus-*"]
  }
}

resource "aws_iam_role_policy" "external_secrets" {
  count  = var.enable_eks ? 1 : 0
  name   = "read-parameters"
  role   = aws_iam_role.external_secrets[0].id
  policy = data.aws_iam_policy_document.external_secrets.json
}

# The service account the external-secrets chart creates, in its namespace
# (kubernetes/modules/external-secrets).
resource "aws_eks_pod_identity_association" "external_secrets" {
  count           = var.enable_eks ? 1 : 0
  cluster_name    = module.eks[0].cluster_name
  namespace       = "external-secrets"
  service_account = "external-secrets"
  role_arn        = aws_iam_role.external_secrets[0].arn
}

# The reference app's settings, encrypted with the AWS managed key: a JSON
# object, one key per environment variable, which the store-secret component
# (kubernetes/components/store-secret) reads as infra-nexus-<app>.
resource "aws_ssm_parameter" "podinfo" {
  count = var.enable_eks ? 1 : 0
  name  = "infra-nexus-podinfo"
  type  = "SecureString"
  value = jsonencode({ PODINFO_UI_MESSAGE = "Hello from AWS Systems Manager Parameter Store, through external-secrets" })
}

# Was podinfo's message alone (infra-nexus-podinfo-message). The name changes
# too, so the parameter is still replaced.
moved {
  from = aws_ssm_parameter.podinfo_message
  to   = aws_ssm_parameter.podinfo
}
