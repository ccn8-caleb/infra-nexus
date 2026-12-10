# environments/bh-e2e

The short-lived cloud environments that [build-helpers](https://github.com/ccn8-caleb/build-helpers)'
end-to-end tests run `bh release` against, and the one-time identities its GitHub workflow signs in
with. They're also a working reference for setting up each deploy target.

| Directory | Creates | Lives |
| --- | --- | --- |
| [`aws`](aws) | A VPC with public subnets, an ECR repository, an **ECS** Fargate cluster with a service (1 task) and its pre-environment (0 tasks), and an **EKS** cluster with one node, with an IAM role for external-secrets (EKS Pod Identity) and the SSM parameter it reads. Built from [`modules/aws`](../../modules/aws/README.md) | One test run |
| [`azure`](azure) | A resource group, an Azure Container Registry, a **Container Apps** environment with an app (1 replica) and its pre-environment (scaled to zero), and an **AKS** cluster with one node and Microsoft Entra ID sign-in, with workload identity: a managed identity for external-secrets and the Key Vault it reads | One test run |
| [`bootstrap/aws`](bootstrap/aws) | The IAM role the e2e workflow assumes through GitHub OIDC (from [`aws/github-oidc-role`](../../modules/aws/github-oidc-role/README.md)), and the IAM user an OpenBao AWS secrets engine uses for local runs | Permanent |
| [`bootstrap/azure`](bootstrap/azure) | The app registration the e2e workflow signs in as through OIDC, and the app an OpenBao Azure secrets engine uses | Permanent |

Every resource is named `bh-e2e…`. Resources that take tags get `env`, `owner` and `managed-by`
(Kintsugi's `tf-required-tags` policy), and the short-lived ones also get `bh-e2e`, which
build-helpers' leftover check looks for. Each environment outputs the pipeline variables `bh release`
reads.

## How build-helpers uses them

build-helpers holds the mechanism: its Makefile fetches this repository at one pinned commit and
runs `terraform apply`, the tests and `terraform destroy` in these directories, then deletes the
ECS task definition revisions `bh` registered. Running the tests, their cost and what they check:
build-helpers'
[Reference environments guide](https://github.com/ccn8-caleb/build-helpers/blob/master/docs/guides/reference-environments.md).
A change here reaches build-helpers when it moves its pin, and an e2e run checks it against the real
clouds.

## Keep these stable

- **Names.** The bootstrap role may only manage IAM roles named `bh-e2e-*` and SSM parameters
  named `infra-nexus-*`, and the e2e runner reads the outputs by name. `aws/tests` checks them.
  The parameter is the exception to the `bh-e2e` prefix: the Kubernetes manifests read it by the
  same name on every cluster. It's still tagged `bh-e2e`.
- **The bootstrap identities.** Their IDs are stored in build-helpers' repository variables
  (`E2E_AWS_ROLE_ARN`, `E2E_AZURE_CLIENT_ID` and the rest of each bootstrap's outputs). A change that would replace them needs a
  `moved` block. `bootstrap/aws` already has these for the resources that moved into
  `aws/github-oidc-role`: the first `terraform plan` after updating should show them moved, with
  nothing to add, change or destroy.
- **State.** No backend is configured, so state is a local `terraform.tfstate` in the directory you
  apply from. That's enough for the short-lived environments. The bootstrap state is how you'd change
  or remove the identities: keep it backed up.
