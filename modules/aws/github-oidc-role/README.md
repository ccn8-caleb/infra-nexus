# aws/github-oidc-role

An IAM role that GitHub Actions jobs assume through OpenID Connect, so no AWS keys are stored in
GitHub. Only jobs whose token subject is listed in `subjects` can assume it. Pin it to a GitHub
environment, which can require approval, or a branch, not a whole repository. Wildcards are
rejected.

It creates the account's GitHub OIDC provider, or with `create_oidc_provider = false` uses the
one the account already has (an account can have only one per URL).

```hcl
module "deploy_role" {
  source = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/github-oidc-role?ref=<commit>"

  role_name           = "demo-github-deploy"
  subjects            = ["repo:OWNER/REPO:environment:production"]
  managed_policy_arns = ["arn:aws:iam::aws:policy/AmazonECS_FullAccess"]
}

# Permissions no managed policy covers go inline, next to the module.
resource "aws_iam_role_policy" "deploy" {
  role   = module.deploy_role.role_name
  policy = data.aws_iam_policy_document.deploy.json
}
```

In the workflow:

```yaml
permissions:
  id-token: write
steps:
  - uses: aws-actions/configure-aws-credentials@v4
    with:
      role-to-assume: ${{ vars.AWS_ROLE_ARN }} # the role_arn output
      aws-region: us-east-1
```

`extra_trusted_arns` lets other AWS principals assume the role too, such as the IAM user of an
OpenBao or Vault AWS secrets engine that hands out short-lived credentials for it.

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
| [aws_iam_openid_connect_provider.github](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_openid_connect_provider) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy_attachment.managed](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |

### Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| role\_name | Name of the IAM role. | `string` | n/a | yes |
| subjects | GitHub OIDC token subjects allowed to assume the role, such as repo:OWNER/REPO:environment:NAME or repo:OWNER/REPO:ref:refs/heads/master. Matched exactly. | `list(string)` | n/a | yes |
| create\_oidc\_provider | Create the account's GitHub OIDC provider. Set false when the account already has one for token.actions.githubusercontent.com. | `bool` | `true` | no |
| extra\_trusted\_arns | Other AWS principals (users or roles) that may assume the role with sts:AssumeRole. | `list(string)` | `[]` | no |
| managed\_policy\_arns | Managed policies to attach to the role. Attach inline policies to the role\_name output instead. | `list(string)` | `[]` | no |
| max\_session\_duration | Longest session, in seconds (3600 to 43200). | `number` | `3600` | no |

### Outputs

| Name | Description |
| ---- | ----------- |
| oidc\_provider\_arn | The GitHub OIDC provider's ARN, created or found. |
| role\_arn | The role's ARN, for aws-actions/configure-aws-credentials' role-to-assume. |
| role\_name | The role's name, to attach inline policies to. |
<!-- END_TF_DOCS -->
