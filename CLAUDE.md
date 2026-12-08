# infra-nexus

The concatn8 projects' public reference infrastructure: reusable Terraform modules under
`modules/<cloud>/<module>/`, complete environments built from them under `environments/`, and
(being added) reference Kubernetes material. It holds no deployment or release mechanisms: those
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

- `make check`: `terraform fmt`, `init -backend=false` + validate, and every `tests/` folder's
  `terraform test` (mock providers, no cloud access), across `modules/` and `environments/`. Needs
  terraform and `bh` on `PATH`. CI runs it.

## What goes here

- Terraform and Kubernetes configuration, with their tests and READMEs. No scripts that deploy,
  release, tag or clean up: put those in build-helpers.
- No version file, changelog or tags. Callers pin a commit (`?ref=<commit>`), and the commit
  messages say what changed, including anything that breaks callers.

## Modules

- Each module has `versions.tf` (Terraform >= 1.9, minimum provider versions only), `main.tf`,
  `variables.tf`, `outputs.tf`, a `README.md` with an example, and `tests/*.tftest.hcl`.
- Every variable and output has a description: they're the module's reference, so READMEs link to
  them instead of repeating them.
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
