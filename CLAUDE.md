# infra-nexus

The concatn8 projects' public reference infrastructure: reusable Terraform modules under
`modules/<cloud>/<module>/`, complete environments built from them under `environments/`, and
reference Kubernetes configuration under `kubernetes/`. It holds no deployment or release mechanisms: those
belong to build-helpers, which pins a commit of this repository and runs the environments. Why:
decisions [001](docs/decisions/001-nexus-holds-the-reference-terraform.md) and
[002](docs/decisions/002-infra-nexus-is-the-public-reference-infrastructure.md).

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
- `make kind-test`: creates (or reuses) the kind cluster from `kubernetes/kind/cluster.yaml`,
  applies every app, waits with `bh k8s rollout-wait`, runs the smoke-test Jobs with
  `bh k8s job-run`. `make kind-down` deletes it. They use `.kind/kubeconfig` only, never
  `~/.kube/config`. Needs Docker and kind; CI runs it.

## Kubernetes

- Apps are Kustomize directories, `kubernetes/apps/<name>/`, with namespace `<name>`: the
  Makefile relies on that. Each gets a smoke-test Job in `kubernetes/tests/` that reaches it
  through its Service.
- Images pinned by digest (`tag@sha256:...`); the namespace enforces a Pod Security level
  (restricted unless there's a stated reason). Numeric `runAsUser` when the image's user is a
  name.
- `K8S_VERSION` in the Makefile, the kind node image and `KUBECTL_VERSION` in CI move together.

## What goes here

- Terraform and Kubernetes configuration, with their tests and READMEs. No scripts that deploy,
  release, tag or clean up: put those in build-helpers.
- No version file, changelog or tags. Callers pin a commit (`?ref=<commit>`), and the commit
  messages say what changed, including anything that breaks callers.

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
