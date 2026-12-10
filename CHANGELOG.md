# Changelog

Releases of infra-nexus, newest first. The version lives in `VERSION`, and every release is tagged
`v<version>`: pin a module with `?ref=v<version>`. Every release bumps the patch number; the minor
number only moves for a milestone. 0.x is alpha: inputs and outputs may change in any release, so
read the entries between your pin and the new one before moving it. An item that breaks callers
says so, and names the module and what to change.

## [0.1.1] — 2026-12-10 — Kustomize overlays per cluster

Releases the Kustomize overlays. Opening this PR runs Prepare release, which bumps the version to 0.1.1 and writes the changelog entry onto `development`. Merging it tags `v0.1.1`.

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
