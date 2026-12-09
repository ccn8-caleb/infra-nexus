### Added

- **`kubernetes/apps`: an overlay per cluster.** `apps/kind`, `apps/eks` and `apps/aks` each
  apply every app; the EKS and AKS ones add the `kubernetes/components/managed-cluster`
  Component: three replicas spread across availability zones, on Linux nodes. `make kind-test`
  rolls out and smoke-tests every overlay on the kind cluster in turn, ending on kind's.

### Changed

- **`kubernetes/apps/podinfo` moved to `kubernetes/apps/base/podinfo`.** **Breaking:** apply
  your cluster's overlay (`kubernetes/apps/kind`, `eks` or `aks`) instead of the app's directory.
