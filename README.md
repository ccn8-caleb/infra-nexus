# infra-nexus

Reference infrastructure for the [concatn8](https://concatn8.com) projects: Terraform modules,
complete cloud environments built from them, and the Kubernetes layer that runs on those
clusters. Everything is tested in CI, including on a throwaway kind cluster, and the environments
are applied against real AWS and Azure by [build-helpers](https://github.com/ccn8-caleb/build-helpers)' end-to-end tests.

[![Checks](https://github.com/ccn8-caleb/infra-nexus/actions/workflows/check.yml/badge.svg?branch=master)](https://github.com/ccn8-caleb/infra-nexus/actions/workflows/check.yml)

| | |
| --- | --- |
| **Status** | Alpha: inputs and outputs may change. No versions or tags; pin a commit |
| **Tests** | Plan-only tests with mock providers for every module and environment, and every Kubernetes app applied and smoke-tested on kind, in CI. Real-cloud runs in [build-helpers' end-to-end tests](https://github.com/ccn8-caleb/build-helpers/blob/master/docs/guides/reference-environments.md) |
| **Use** | `source = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/<module>?ref=<commit>"` |
| **Requires** | Terraform 1.9 or later; AWS provider 6.0 or later |

**Contents:** [How it fits together](#how-it-fits-together) · [Modules](#modules) ·
[Environments](#environments) · [Kubernetes](#kubernetes) · [Developing](#developing) ·
[Decisions](#decisions) · [Licence](#licence)

---

## How it fits together

```text
infra-nexus (this repository)                 build-helpers (bh)
  modules/        reusable Terraform    ──►     bh release push | deploy | cleanup
  environments/   applied root configs  ──►     e2e tests: apply, release, destroy
  kubernetes/     workloads, checked on kind
```

This repository holds the infrastructure and nothing that deploys or releases it. The
mechanisms live in build-helpers, which pins a commit of this repository and runs it
([decision 001](docs/decisions/001-nexus-holds-the-reference-terraform.md)).

## Modules

| Module | What it creates |
| --- | --- |
| [`aws/network-public`](modules/aws/network-public/README.md) | A VPC with public subnets and no NAT gateway |
| [`aws/ecs-fargate`](modules/aws/ecs-fargate/README.md) | An ECS Fargate cluster whose services a deploy tool updates |
| [`aws/eks`](modules/aws/eks/README.md) | An EKS cluster with access entries and one node group |
| [`aws/github-oidc-role`](modules/aws/github-oidc-role/README.md) | An IAM role GitHub Actions assumes without stored keys |

Pin a commit with `?ref=`, so a change only reaches you when you move the pin:

```hcl
module "network" {
  source = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/network-public?ref=<commit>"
  name   = "demo"
}

module "ecs" {
  source     = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/ecs-fargate?ref=<commit>"
  name       = "demo"
  vpc_id     = module.network.vpc_id
  subnet_ids = module.network.subnet_ids
  family     = "demo-app"
  services   = { demo-app = { desired_count = 1 } }
}
```

Tags come from your provider's `default_tags`: see [AWS modules](modules/aws/README.md). Before
moving a pin, read the commits since your old one: they say what changed, including anything
that breaks callers.

## Environments

Complete root configurations built from the modules, applied as they are.

| Environment | What it is |
| --- | --- |
| [`environments/bh-e2e`](environments/bh-e2e/README.md) | The AWS and Azure environments build-helpers' end-to-end tests deploy to (ECS, EKS, Container Apps, AKS), and the one-time GitHub OIDC identities its workflow signs in with, so CI holds no cloud keys |

## Kubernetes

Reference Kubernetes configuration, applied to a throwaway [kind](https://kind.sigs.k8s.io/)
cluster in CI on every push and pull request: rolled out, then smoke-tested through its Service.
Details: [kubernetes/README.md](kubernetes/README.md).

| App | What it shows |
| --- | --- |
| [`apps/podinfo`](kubernetes/apps/podinfo/) | A web service under the restricted Pod Security standard: non-root, read-only filesystem, no capabilities; image pinned by digest; probes, a PodDisruptionBudget and zero-downtime rollouts |

Next, one pull request per topic ([decision 002](docs/decisions/002-infra-nexus-is-the-public-reference-infrastructure.md)):
Kustomize overlays for kind, EKS and AKS, core add-ons (ingress, cert-manager, external-secrets
on workload identity), GitOps, and admission policy.

---

## Developing

```sh
go install github.com/ccn8-caleb/build-helpers/cmd/bh@latest
go install github.com/terraform-docs/terraform-docs@v0.25.1
go install github.com/yannh/kubeconform/cmd/kubeconform@v0.8.0
make check

go install sigs.k8s.io/kind@v0.33.0   # and Docker, for the cluster tests
make kind-test                         # create the cluster, apply, smoke-test
make kind-down
```

`make check` runs `terraform fmt`, `init -backend=false` and `validate` in every directory under
`modules/` and `environments/`, and every directory's `terraform test` (`bh tf test-all`). It also
fails when a module README's generated reference (requirements, resources, inputs, outputs) no longer matches
the module: `make docs` rewrites it from `variables.tf` and `outputs.tf`. The tests are
plan-only with mock providers, so they need no cloud account. For `kubernetes/`, it checks that
every image is pinned by digest and validates the manifests against the Kubernetes API schemas
(needs kubectl). `make kind-test` applies them to a real cluster: see
[kubernetes/README.md](kubernetes/README.md#checks). CI runs both on every push and pull
request.

**Adding a module:** `modules/<cloud>/<module>/` with `versions.tf`, `main.tf`, `variables.tf`,
`outputs.tf`, a `README.md` with an example and the `BEGIN_TF_DOCS`/`END_TF_DOCS` markers `make docs`
fills, and `tests/*.tftest.hcl`. Every variable and output
has a description, input checks that would otherwise fail late in the cloud are `validation`
blocks, and the tests cover their rejections. Renaming a resource needs a `moved` block, or
callers' next apply replaces it.

**Branches:** `feature/*` → `development` → `master`, checked the same way at each step. No
versions, changelog or tags: callers pin a commit, and the commit message says what changed for
them.

## Decisions

- [001](docs/decisions/001-nexus-holds-the-reference-terraform.md): the reference Terraform lives here; build-helpers holds the mechanisms
- [002](docs/decisions/002-infra-nexus-is-the-public-reference-infrastructure.md): infra-nexus is the public reference infrastructure, Terraform and Kubernetes

## Licence

[MIT](LICENSE). Part of the [concatn8](https://concatn8.com) projects.
