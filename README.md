<h1 align="center">infra-nexus</h1>

<p align="center">
  Reference infrastructure for the <a href="https://concatn8.com">concatn8</a> projects: Terraform modules,<br>
  complete AWS and Azure environments built from them, and the Kubernetes layer that runs on those clusters.
</p>

<p align="center">
  <a href="https://github.com/ccn8-caleb/infra-nexus/actions/workflows/check.yml"><img alt="Checks" src="https://github.com/ccn8-caleb/infra-nexus/actions/workflows/check.yml/badge.svg?branch=master"></a>
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-64748b"></a>
</p>

<p align="center">
  <b><a href="#modules">Browse the modules</a></b> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="https://github.com/ccn8-caleb/infra-nexus/issues">Report a problem</a>
</p>

## At a glance

| | |
| --- | --- |
| **Version** | 0.1.0, alpha: inputs and outputs may still change in any release. Pin a tag, and read the [changelog](CHANGELOG.md) between your pin and the new one before moving it |
| **Tests** | 29 plan-only Terraform test runs with mock providers, in all 8 Terraform directories, and a test for each of the 9 input validation rules. CI fails when a directory or rule loses its tests. The Kubernetes app is applied and smoke-tested on a kind cluster in CI. [Details](#tests-and-coverage) |
| **Real clouds** | The environments are applied to real AWS and Azure by [build-helpers' end-to-end tests](https://github.com/ccn8-caleb/build-helpers/blob/master/docs/guides/reference-environments.md), which run by hand because they're billed |
| **Use** | `source = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/<module>?ref=v0.1.0"` |
| **Requires** | Terraform 1.9 or later and the AWS provider 6.0 or later for the modules; Kubernetes 1.35 for the manifests |

## Contents

- [Using infra-nexus](#using-infra-nexus)
  - [Getting started](#getting-started) · [Modules](#modules) · [Environments](#environments) · [Kubernetes](#kubernetes)
- [Developing](#developing)
  - [Running it locally](#running-it-locally) · [Tests and coverage](#tests-and-coverage) · [Layout](#layout) · [Adding a module](#adding-a-module) · [Decisions](#decisions) · [Versions and releases](#versions-and-releases)
- [Credits and licence](#credits-and-licence)

---

## Using infra-nexus

infra-nexus is the infrastructure the concatn8 projects run on, kept as a reference: reusable
Terraform modules, the environments built from them, and Kubernetes configuration for the
clusters they create. It holds no deploy or release scripts: those live in
[build-helpers](https://github.com/ccn8-caleb/build-helpers), whose `bh` releases this repository
and which runs its environments ([decision 001](docs/decisions/001-nexus-holds-the-reference-terraform.md)):

```text
infra-nexus (this repository)                 build-helpers (bh)
  modules/        reusable Terraform    ──►     bh release push | deploy | cleanup
  environments/   applied root configs  ──►     e2e tests: apply, release, destroy
  kubernetes/     workloads, checked on kind
```

### Getting started

1. **Pick a module** from the [table below](#modules) and read its README: an example, then its
   inputs and outputs.
2. **Pin a release** in the module's `source` with `?ref=v<version>`, so a change only reaches
   you when you move the pin. [CHANGELOG.md](CHANGELOG.md) says what each release changed,
   including anything that breaks callers.
3. **Set your tags** in the AWS provider's `default_tags`: the modules take none as inputs
   ([AWS modules](modules/aws/README.md)).
4. **Run `terraform init` and `plan`.** Inputs that would fail late in the cloud are checked at
   plan time.

```hcl
module "network" {
  source = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/network-public?ref=v0.1.0"
  name   = "demo"
}

module "ecs" {
  source     = "git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/ecs-fargate?ref=v0.1.0"
  name       = "demo"
  vpc_id     = module.network.vpc_id
  subnet_ids = module.network.subnet_ids
  family     = "demo-app"
  services   = { demo-app = { desired_count = 1 } }
}
```

### Modules

| Module | What it creates |
| --- | --- |
| [`aws/network-public`](modules/aws/network-public/README.md) | A VPC with public subnets and no NAT gateway |
| [`aws/ecs-fargate`](modules/aws/ecs-fargate/README.md) | An ECS Fargate cluster whose services a deploy tool updates |
| [`aws/eks`](modules/aws/eks/README.md) | An EKS cluster with access entries and one node group |
| [`aws/github-oidc-role`](modules/aws/github-oidc-role/README.md) | An IAM role GitHub Actions assumes without stored keys |

Each module's README has a reference (requirements, resources, inputs, outputs) generated from
its code, so it can't drift from it.

### Environments

Complete root configurations built from the modules, applied as they are.

| Environment | What it is |
| --- | --- |
| [`environments/bh-e2e`](environments/bh-e2e/README.md) | The AWS and Azure environments build-helpers' end-to-end tests deploy to (ECS, EKS, Container Apps, AKS), and the one-time GitHub OIDC identities its workflow signs in with, so CI holds no cloud keys |

### Kubernetes

Reference Kubernetes configuration, applied to a throwaway [kind](https://kind.sigs.k8s.io/)
cluster in CI on every push and pull request: rolled out, then smoke-tested through its Service
and through the Gateway. Each app is a Kustomize base that needs nothing from the platform, and
each cluster (kind, EKS, AKS) has an overlay of it that adds what it uses, a route through the
Gateway or its settings from the secret store, as Components, with the modules those need as the
app's requirements; CI rolls out and smoke-tests every cluster's overlays on the kind cluster in
turn.
Each cluster runs [Flux](https://fluxcd.io/), which installs the infrastructure the apps need,
then reconciles its overlay: EKS and AKS from this repository's release tags, and kind, in CI,
from the commit under test. Details: [kubernetes/README.md](kubernetes/README.md).

| App | What it shows |
| --- | --- |
| [`apps/base/podinfo`](kubernetes/apps/base/podinfo/) | A web service under the restricted Pod Security standard: non-root, read-only filesystem, no capabilities; image pinned by digest; probes, a PodDisruptionBudget and zero-downtime rollouts; on EKS and AKS, three replicas spread across availability zones; exposed through the public Gateway |

| Modules | What they show |
| --- | --- |
| [`modules/`](kubernetes/modules/) | The platform as modules a cluster picks from, each reconciled by Flux once only the modules it needs are ready, with options as Kustomize Components. [Envoy Gateway](https://gateway.envoyproxy.io/), [cert-manager](https://cert-manager.io/), [external-secrets](https://external-secrets.io/), [OpenBao](https://openbao.org/) and [kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack) (Prometheus and Grafana) installed by Flux from their Helm charts (pinned by digest, CRDs kept current), and a public [Gateway API](https://gateway-api.sigs.k8s.io/) Gateway behind each cloud's load balancer: HTTPS with a certificate cert-manager renews, HTTP redirected to it, and only namespaces that opt in can route through it. Certificates come from the cluster's own CA until there's a public hostname; Let's Encrypt issuers are ready for one. Apps get secrets from the cloud's store (Parameter Store on EKS, Key Vault on AKS) through external-secrets, which signs in with workload identity: no cloud credential in the cluster or in Git. On kind the store is OpenBao, which sets itself up from its configuration and keeps no root token. Apps ask Prometheus to scrape them, and Grafana's dashboards are generated from Go (`tools/dashgen`). Its custom resources are validated strictly against the add-ons' own CRDs |

Next, one pull request per topic ([decision 002](docs/decisions/002-infra-nexus-is-the-public-reference-infrastructure.md)):
the apps' requirements on the modules, with the pieces an app adds (a route through the Gateway,
a secret from the store) as Components; each module tested on kind with only what it needs;
OpenBao and monitoring as modules; the development machine's shared services from Kintsugi; Flux
reporting each release it applies on a cluster back to GitHub as a commit status; then admission
policy.

---

## Developing

Terraform for the modules and environments, tested with `terraform test` and mock providers;
Kustomize for the Kubernetes configuration, validated with kubeconform and run on
[kind](https://kind.sigs.k8s.io/). The checks run through
[build-helpers](https://github.com/ccn8-caleb/build-helpers) (`bh`), from a Makefile that CI runs
as it is, so a local run and a CI run are the same.

### Running it locally

```sh
go install github.com/ccn8-caleb/build-helpers/cmd/bh@latest
go install github.com/terraform-docs/terraform-docs@v0.25.1
go install github.com/yannh/kubeconform/cmd/kubeconform@v0.8.0
# and the flux CLI at FLUX_VERSION (Makefile): https://github.com/fluxcd/flux2/releases
make check       # formatting, validation, Terraform tests, generated docs, manifests (needs terraform, kubectl)
make docs        # rewrite each module README's generated reference

go install sigs.k8s.io/kind@v0.33.0   # and Docker, for the cluster tests
make kind-test   # create the cluster, apply every app, smoke-test it, then the same through Flux
make kind-down   # delete the cluster
```

`make check` prints one line per directory and the full output of anything that fails. The kind
targets use `.kind/kubeconfig` only, so they never change `~/.kube/config`.

Every directory's `terraform init` shares one provider cache, `.terraform-plugins/` (set
`TF_PLUGIN_CACHE_DIR` to use your own), so each provider is downloaded once per run instead of
once per directory, and not again on the next run. CI starts with an empty one each time.

Every check runs through bh: the Terraform ones through `bh tf`, and the Kubernetes and kind steps
through [`bh run`](https://build-docs.concatn8.com/helpers/run/), which runs each command as it
is and times it. With `BH_REPORT=bh-report.json` set, each one adds a record (duration, outcome,
test counts) to that file, and `bh report summary` shows them as a table. CI does that in every
job: the job's summary page lists every step, a failed one included, and the report is kept as
an artifact.

### Tests and coverage

`make check` runs `terraform fmt`, `init -backend=false` and `validate` in every directory under
`modules/` and `environments/`, then every directory's `terraform test` (`bh tf test-all`) and
`bh tf coverage`. The
tests are plan-only with mock providers, so they need no cloud account: they check what would be
created and that bad inputs are rejected. It also fails when a module README's generated
reference no longer matches the module. For `kubernetes/`, it checks that every image is pinned
by digest and validates the manifests against the Kubernetes 1.35 API schemas
(`kubeconform -strict`). `make kind-test` applies them to a real cluster and runs the smoke
tests ([details](kubernetes/README.md#checks)). CI runs both on every push and pull request.

Terraform has no coverage tool, so coverage here is two counts that `bh tf coverage` computes from
the configuration and test files: which directories have tests, and which input validation rules
have a test that triggers them (`expect_failures`). On 2026-12-10:

| Directory | Test runs | Validation rules tested |
| --- | ---: | ---: |
| `modules/aws/github-oidc-role` | 7 | 2 of 2 |
| `modules/aws/network-public` | 4 | 2 of 2 |
| `modules/aws/ecs-fargate` | 3 | 2 of 2 |
| `modules/aws/eks` | 4 | 2 of 2 |
| `environments/bh-e2e/aws` | 2 | |
| `environments/bh-e2e/azure` | 3 | |
| `environments/bh-e2e/bootstrap/aws` | 1 | |
| `environments/bh-e2e/bootstrap/azure` | 5 | 1 of 1 |
| **All** | **29 runs, 8 of 8 directories** | **9 of 9** |

What the counts don't measure: what the tests assert about each resource, and how the real
clouds behave. The second is what build-helpers' end-to-end tests are for. The Azure
environment's tests leave out the AKS cluster, because its registry access reads an identity
only Azure fills in, so AKS is covered by those end-to-end tests alone.

`make check` fails on any gap, so a new directory or validation rule needs its tests in the same
change. On the Kubernetes side, the one app has a smoke test.

### Layout

```
modules/<cloud>/<module>/   reusable Terraform: versions, main, variables, outputs, README, tests/
environments/bh-e2e/        build-helpers' test environments (aws, azure) and their bootstrap identities
kubernetes/apps/base/<name>/ a Kustomize app, in namespace <name>
kubernetes/apps/<cluster>/  a cluster's apps (kind, eks, aks): an overlay per app, with the components it adds
kubernetes/components/      what an app's overlay can add (Kustomize Components)
kubernetes/tests/           smoke-test Jobs, one per file, run by make kind-test
kubernetes/kind/            the kind test cluster
docs/decisions/             decision records
.terraform-docs.yml         settings for the generated module references
```

### Adding a module

`modules/<cloud>/<module>/` with `versions.tf`, `main.tf`, `variables.tf`, `outputs.tf`, a
`README.md` with an example and the `BEGIN_TF_DOCS`/`END_TF_DOCS` markers `make docs` fills, and
`tests/*.tftest.hcl`. Every variable and output has a description, input checks that would
otherwise fail late in the cloud are `validation` blocks, and the tests cover their rejections.
Renaming a resource needs a `moved` block, or callers' next apply replaces it.

For a Kubernetes app, see [Adding an app](kubernetes/README.md#adding-an-app).

### Decisions

- [001](docs/decisions/001-nexus-holds-the-reference-terraform.md): the reference Terraform lives here; build-helpers holds the mechanisms
- [002](docs/decisions/002-infra-nexus-is-the-public-reference-infrastructure.md): infra-nexus is the public reference infrastructure, Terraform and Kubernetes
- [003](docs/decisions/003-the-repository-is-versioned-as-one-and-coverage-is-measured.md): one version for the whole repository, and test coverage enforced
- [004](docs/decisions/004-clusters-are-reconciled-by-flux-from-release-tags.md): clusters are reconciled by Flux, from release tags, before any add-ons

### Versions and releases

`feature/*` → `development` → `master`, checked the same way at each step. The whole repository
has one version, in [`VERSION`](VERSION) ([decision 003](docs/decisions/003-the-repository-is-versioned-as-one-and-coverage-is-measured.md)),
and every release is tagged `v<version>` by CI. Tags are never moved or deleted, so every release
stays pinnable. Every release bumps the patch number, the minor number moves only for a
milestone, and 0.x is alpha.

Nobody edits `VERSION` or `CHANGELOG.md` by hand:

1. Every pull request into `development` adds a change file under [`changes/`](changes/README.md),
   and CI fails one that doesn't (the `no changelog` label skips it). A change that breaks callers
   says so in it.
2. Opening the pull request from `development` into `master` runs the Prepare release workflow
   (`bh changelog release`), which bumps the version and writes the change files into a new
   `CHANGELOG.md` entry on `development`. The entry can be reworded in review.
3. Merging it releases: the push to `master` runs the checks and the version gate, then tags the
   release (`bh changelog tag`).

build-helpers' end-to-end tests still pin `environments/bh-e2e` by commit: the environments are
released with everything else, but they're root configurations, not modules for callers.

---

## Credits and licence

infra-nexus is [MIT licensed](LICENSE). It's one of the [concatn8](https://concatn8.com)
projects, alongside [build-helpers](https://github.com/ccn8-caleb/build-helpers), which runs its
environments.

- **Terraform providers** (downloaded by `terraform init`, not bundled):
  [hashicorp/aws](https://github.com/hashicorp/terraform-provider-aws),
  [azurerm](https://github.com/hashicorp/terraform-provider-azurerm),
  [azuread](https://github.com/hashicorp/terraform-provider-azuread) and
  [random](https://github.com/hashicorp/terraform-provider-random) (all MPL 2.0).
- **Reference workload:** [podinfo](https://github.com/stefanprodan/podinfo) by Stefan Prodan
  (Apache 2.0), pulled by digest from `ghcr.io`.
- **Tools the checks use:** [terraform-docs](https://github.com/terraform-docs/terraform-docs)
  (MIT), [kubeconform](https://github.com/yannh/kubeconform) (Apache 2.0),
  [kind](https://github.com/kubernetes-sigs/kind) and its node image (Apache 2.0), and
  [build-helpers](https://github.com/ccn8-caleb/build-helpers) (MIT).
