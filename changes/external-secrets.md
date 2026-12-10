### Added

- **`kubernetes/infrastructure`: external-secrets on workload identity.** Flux installs
  [external-secrets](https://external-secrets.io/) v2.15.0 (chart and image pinned by digest).
  Each cluster has a `cluster-secrets` ClusterSecretStore: SSM Parameter Store on EKS through EKS
  Pod Identity, Azure Key Vault on AKS through workload identity, and a fake store on kind. No
  cloud credential is stored in the cluster or in Git. Only namespaces labelled
  `infra-nexus/cluster-secrets: read` can use it.
- **`kubernetes/apps/base/podinfo`: a secret from the store,** through an `ExternalSecret`, shown
  on its home page and checked by the Gateway smoke test.
- **`eks`: the EKS Pod Identity agent add-on** (`pod_identity_agent`, on by default).
- **`environments/bh-e2e`: external-secrets' cloud side.** On AWS, an IAM role
  (`bh-e2e-external-secrets`, read-only on `infra-nexus-*` parameters), its Pod Identity
  association and the `infra-nexus-podinfo-message` parameter. On Azure, AKS's OIDC issuer and
  workload identity, a managed identity with its federated credential, and a Key Vault with the
  secret. Both output `flux_cluster_settings`.

### Changed

- **`kubernetes/clusters/eks`, `aks`: a `cluster-settings` ConfigMap is required.** Flux
  substitutes the environment's values (the AWS region; the Key Vault URL and the identity's
  client ID) from it into the infrastructure. **Breaking:** create it before moving a running
  cluster to this release (`kubernetes/README.md`, Bootstrapping a cluster), or its
  infrastructure stops reconciling.
- **`environments/bh-e2e/bootstrap`: more permissions for the e2e identities.** **Breaking:**
  apply `bootstrap/aws` (SSM on `infra-nexus-*` parameters, inline policies on its own roles) and
  `bootstrap/azure` (it may also assign Key Vault Secrets User and Officer) before running the
  environments from this release.
