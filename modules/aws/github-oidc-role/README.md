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

Outputs: `role_arn`, `role_name`, `oidc_provider_arn`. Inputs: [`variables.tf`](variables.tf).
