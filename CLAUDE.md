# infra-nexus

The concatn8 projects' public reference infrastructure: reusable Terraform modules under
`modules/<cloud>/<module>/`, complete environments built from them under `environments/`, and
reference Kubernetes configuration under `kubernetes/`. It holds no deployment or release mechanisms: those
belong to build-helpers, which pins a commit of this repository and runs the environments; this
repository's release workflows only call `bh`. Why: decisions
[001](docs/decisions/001-nexus-holds-the-reference-terraform.md),
[002](docs/decisions/002-infra-nexus-is-the-public-reference-infrastructure.md),
[003](docs/decisions/003-the-repository-is-versioned-as-one-and-coverage-is-measured.md) and
[004](docs/decisions/004-clusters-are-reconciled-by-flux-from-release-tags.md).

It's a portfolio display case: keep everything here validating and tested, and don't add
experiments. terraform-nexus (private) is the place for Terraform experiments; don't link to it.

Follow the AI build rules in the private repository `ccn8-caleb/org-philosophy`
(`ai-build-rules.md`); its `docs/project-conventions.md` holds the branch conventions this
repository shares with the other concatn8 projects. If this session can't read that repository,
say so before starting.

## Commands

- `make check`: `terraform fmt`, `init -backend=false` + validate, and every directory's
  `terraform test` with `bh tf test-all` (mock providers, no cloud access), across `modules/` and
  `environments/`. Needs terraform, `bh` and terraform-docs on `PATH`. CI runs it. It also fails
  when a module README's generated reference is stale, and on any coverage gap (`bh tf coverage`):
  a Terraform directory without tests, or a `validation` rule no test run triggers.
- `make docs`: rewrites each module README's reference between the `BEGIN_TF_DOCS` and
  `END_TF_DOCS` markers from its variables and outputs (settings: `.terraform-docs.yml`). Run it
  after changing a variable, output, resource or provider requirement, and commit the result.
- `make check` also runs `k8s-check`: images pinned by digest (`bh k8s image-lint`) and
  `bh k8s validate` (`kubeconform -strict` on every app's `kubectl kustomize` output and on
  `kubernetes/tests`). Needs kubectl and kubeconform.
- `make check` also runs `flux-check`: `kubernetes/flux-system/gotk-components.yaml` must be what
  the flux CLI at `FLUX_VERSION` generates. Regenerate it with `make flux-components` (needs
  Docker buildx for the digests); never edit it by hand. The flux CLI must be `FLUX_VERSION`.
- `make kind-test`: creates (or reuses) the kind cluster from `kubernetes/kind/cluster.yaml` and a
  registry next to it, rolls out every overlay in turn (EKS's and AKS's, then kind's), waiting
  with `bh k8s rollout-wait` and running the smoke-test Jobs after each with `bh k8s job-run`.
  Then it deletes kind's overlay, pushes the working tree (`kubernetes/` only) to the registry,
  installs Flux, applies `kubernetes/clusters/kind`, waits for Flux and runs the smoke tests
  again. `make kind-down` deletes the cluster and the registry. They use `.kind/kubeconfig` only,
  never `~/.kube/config`. Needs Docker, kind and flux; CI runs it.
- `make dashboards`: writes the Grafana dashboards' JSON from their Go (`tools/dashgen`, a Go
  module of its own); `make check` runs its tests (`dashboards-check`), which fail when the
  committed JSON is stale. Never edit the JSON by hand.
- `make kind-module-test MODULE=<module>`: a new kind cluster with only that module and the
  modules its `dependsOn` names (followed through); each must get Ready. `MODULE=none`: every
  app's base with no module. CI runs one job per module (`make kind-module-list`). A module
  that fails here but passes in kind-test needs something its `dependsOn` doesn't say.

## Releases

- `VERSION` holds the version (`x.y.z`); every release is tagged `v<version>` and gets a
  `## [x.y.z] — YYYY-MM-DD — Title` entry in `CHANGELOG.md`. Patch bump per release; minor only
  when the user calls a milestone; 0.x is alpha.
- **Don't bump `VERSION` or write `CHANGELOG.md` entries by hand.** Every PR into `development`
  adds a change file under `changes/` (format: `changes/README.md`; CI runs `bh changelog check`;
  the `no changelog` label skips it). A change that breaks callers says **Breaking:** in its
  change file, naming the module and what to change.
- Opening the `development` → `master` PR runs `.github/workflows/release.yml`, which bumps the
  version and writes the entry with `bh changelog release`. Its title is the entry's title; a
  `minor` label is a milestone, a `maintenance` label releases with no change files.
- Every push to `master` is a release: `check.yml` fails it if `v<version>` is already released,
  then tags it with `bh changelog tag`. Don't tag by hand, and never move or delete a tag.

## Kubernetes

- Each app's base, `kubernetes/apps/base/<name>/` with namespace `<name>`, is the app alone and
  needs nothing from the platform. Its overlay per cluster, `kubernetes/apps/<cluster>/<name>/`,
  adds Components from `kubernetes/components/` (`gateway-route`, `store-secret`,
  `service-monitor`, `managed-cluster`); `kubernetes/apps/<cluster>/` lists every app's
  overlay. Each app is one Flux `Kustomization` in `clusters/<cluster>/apps.yaml`, labelled
  `infra-nexus/layer: app`, with `dependsOn` naming the modules its components need: its
  requirements. Components take no
  `${...}` variables (kind-test applies the overlays with kubectl): they read the app from its
  overlay with Kustomize `replacements`. The Makefile rolls out every `apps/*/kustomization.yaml`
  on kind, `apps/kind` last.
  Don't swap that for `--dry-run=server`: it validates a Deployment, not the pods it creates.
  Each app gets a smoke-test Job in `kubernetes/tests/` that reaches it through its Service.
- Labels: each app's base `kustomization.yaml` sets `app.kubernetes.io/name`,
  `app.kubernetes.io/part-of: infra-nexus` and `kintsugi.tier` (for Kintsugi's workload-label
  policy) with `includeSelectors: false`, so selectors don't change. Smoke-test Jobs set
  `part-of` and `kintsugi.tier` in their own metadata, since no kustomization includes them.
- Images pinned by digest (`tag@sha256:...`); the namespace enforces a Pod Security level
  (restricted unless there's a stated reason). Numeric `runAsUser` when the image's user is a
  name.
- `K8S_VERSION` in the Makefile, the kind node image and `KUBECTL_VERSION` in CI move together.
- GitOps with Flux ([decision 004](docs/decisions/004-clusters-are-reconciled-by-flux-from-release-tags.md)):
  `kubernetes/clusters/<cluster>/` is each cluster's entry point (Flux, its source, its
  modules, a Flux `Kustomization` per app). EKS and AKS follow release tags in a semver range; kind
  follows the OCI artifact `make kind-test` pushes. A new cluster gets a `clusters/` directory
  as well as an overlay. Only the Flux controllers in use are installed (`FLUX_COMPONENTS`).
- `FLUX_VERSION` in the Makefile and in CI move together, with `make flux-components` after.
- Platform pieces are modules in `kubernetes/modules/<module>/`: a Helm chart as a `HelmRelease`
  with an `OCIRepository` pinned by digest, images pinned in the values and `crds: CreateReplace`;
  what uses its CRDs in a module of its own that needs it. Each module is one Flux `Kustomization`
  in `clusters/<cluster>/modules.yaml`, with `dependsOn` naming only what it really needs. Options
  that add to a module are Kustomize Components in `modules/<module>/components/`, chosen in the
  cluster's overlay (`clusters/<cluster>/modules/<module>/`); options that replace each other are
  directories of their own. Custom resources are validated against the chart's
  CRDs in `make k8s-check` (`bh k8s validate --crd`), never with `--ignore-missing-schemas`:
  from the chart by its digest, or, when the chart templates them, the release's CRD file checked
  against a checksum in the Makefile.
- Nothing in kind's overlays contacts an outside service on its own (Let's Encrypt issuers are
  cloud-only): CI creates them on every run.
- Per-environment values (region, vault URL, client IDs) never go in Git: the clouds'
  modules take them as `${NAME}` from the `cluster-settings` ConfigMap (Flux
  `postBuild.substituteFrom`), which the environment's Terraform outputs as
  `flux_cluster_settings`. Not in `apps/`: kind-test applies the overlays with kubectl, which
  doesn't substitute.
- Workloads reach cloud services through workload identity (EKS Pod Identity, AKS workload
  identity), never stored keys. A new cloud permission for the e2e environments usually means a
  change to `environments/bh-e2e/bootstrap/*` too, which the owner applies: say so in the PR.
  Their bases label everything `app.kubernetes.io/part-of: infra-nexus` and `kintsugi.tier: platform`.
  Check the Flux release's supported Kubernetes versions when moving either.

## What goes here

- Terraform and Kubernetes configuration, with their tests and READMEs, and the Go that
  generates configuration (`tools/dashgen`: the Grafana dashboards). No scripts that deploy,
  release, tag or clean up: put those in build-helpers. The workflows only call `bh`.
- One version for the whole repository ([decision 003](docs/decisions/003-the-repository-is-versioned-as-one-and-coverage-is-measured.md)):
  callers pin a release tag (`?ref=v<version>`). See Releases below.

## Modules

- Each module has `versions.tf` (Terraform >= 1.9, minimum provider versions only), `main.tf`,
  `variables.tf`, `outputs.tf`, a `README.md` with an example, and `tests/*.tftest.hcl`.
- Every variable and output has a description: `make docs` turns them into the README's
  reference, so don't repeat inputs or outputs by hand. Put placeholders like `<name>` in
  backticks, or GitHub hides them as HTML.
- Validate inputs that would otherwise fail late in the cloud (`validation` blocks), and test the
  rejections with `expect_failures`.
- Tags come from the caller's provider `default_tags` (`env`, `owner`, `managed-by` for
  Kintsugi's policy), not from module inputs, on AWS.

## Environments

- Environments use this repository's modules by relative path (`../../../modules/aws/...`), so
  they always match the modules in the same commit.
- `environments/bh-e2e/` is build-helpers' test environment: keep its names and outputs stable
  (its README says why), and test them in `tests/`.
- Renaming a resource address replaces it on the next apply: add a `moved` block, and say so in
  the commit. The bootstrap identities are permanent, so this matters most there.
- Real-cloud runs happen from build-helpers (`make e2e-aws`), only when the owner asks: they
  create billed resources.

Branches: feature → `development` → `master`. Only the owner merges to `master`.
