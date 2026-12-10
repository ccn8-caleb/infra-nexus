# Changelog

Releases of infra-nexus, newest first. The version lives in `VERSION`, and every release is tagged
`v<version>`: pin a module with `?ref=v<version>`. Every release bumps the patch number; the minor
number only moves for a milestone. 0.x is alpha: inputs and outputs may change in any release, so
read the entries between your pin and the new one before moving it. An item that breaks callers
says so, and names the module and what to change.

## [0.1.2] — 2026-12-10 — GitOps with Flux

Each cluster now runs Flux, which keeps it in sync with this repository. EKS and AKS follow release tags, and kind, in CI, follows the commit under test.

### Added

- **`kubernetes/clusters`: GitOps with Flux.** Each cluster (kind, EKS, AKS) has an entry point
  that installs Flux (`kubernetes/flux-system`, Flux 2.10.1, source-controller and
  kustomize-controller, images pinned by digest) and reconciles the cluster's overlay. EKS and
  AKS follow this repository's release tags in `>=0.1.0 <0.2.0` over HTTPS, with no credentials;
  `kubernetes/README.md` says how to bootstrap one. `make kind-test` now also installs Flux on
  kind from the working tree and smoke-tests what it rolls out.
- **Decision 004:** clusters are reconciled by Flux, from release tags, before any
  add-ons.

### Changed

- **`make check` and `make kind-test` need the flux CLI at 2.10.1.** `make check` fails when
  `kubernetes/flux-system` doesn't match it; `make kind-test` also runs a registry container,
  which `make kind-down` removes.

## [0.1.1] — 2026-12-10 — Kustomize overlays per cluster

Each cluster now has its own overlay: kind, EKS and AKS. The managed clusters run the apps
spread across availability zones. Apps moved under `kubernetes/apps/base`.

### Added

- **`kubernetes/apps`: an overlay per cluster.** `apps/kind`, `apps/eks` and `apps/aks` each
  apply every app; the EKS and AKS ones add the `kubernetes/components/managed-cluster`
  Component: three replicas spread across availability zones, on Linux nodes. `make kind-test`
  rolls out and smoke-tests every overlay on the kind cluster in turn, ending on kind's.

### Changed

- **`kubernetes/apps/podinfo` moved to `kubernetes/apps/base/podinfo`.** **Breaking:** apply
  your cluster's overlay (`kubernetes/apps/kind`, `eks` or `aks`) instead of the app's directory.

## [0.1.0] — 2026-12-09 — First versioned release

The first versioned release: modules are pinned by tag (`?ref=v0.1.0`) instead of a commit, and every Terraform directory and input validation rule is tested, with CI failing on any gap.

### Added

- **Versioned releases.** The repository is released as one version, tagged `v<version>`, so a
  module can be pinned by a readable name (`?ref=v0.1.0`) instead of a commit, and `CHANGELOG.md`
  says what changed between pins. A commit still works as a `ref`.
- **Tests in every Terraform directory, enforced.** All 8 directories have tests, and every input
  validation rule has a test that triggers it; CI fails when one loses them.
