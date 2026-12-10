### Added

- **`kubernetes/clusters`: GitOps with Flux.** Each cluster (kind, EKS, AKS) has an entry point
  that installs Flux (`kubernetes/flux-system`, Flux 2.10.1, source-controller and
  kustomize-controller, images pinned by digest) and reconciles the cluster's overlay. EKS and
  AKS follow this repository's release tags in `>=0.1.0 <0.2.0` over HTTPS, with no credentials;
  `kubernetes/README.md` says how to bootstrap one. `make kind-test` now also installs Flux on
  kind from the working tree and smoke-tests what it rolls out.
- **Decision 004 (draft):** clusters are reconciled by Flux, from release tags, before any
  add-ons.

### Changed

- **`make check` and `make kind-test` need the flux CLI at 2.10.1.** `make check` fails when
  `kubernetes/flux-system` doesn't match it; `make kind-test` also runs a registry container,
  which `make kind-down` removes.
