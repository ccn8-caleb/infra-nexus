### Added

- **`kubernetes/modules/openbao`: OpenBao, a secret store in the cluster.** Installed by Flux from
  OpenBao's Helm chart (0.30.8, OpenBao 2.7.3, both pinned by digest), one server with its own
  volume. It sets itself up on its first start (self-initialization, `init.hcl`) and revokes its
  root token, so no one runs a command and no root token is kept. external-secrets signs in with
  its service account's token and can only read `secret/infra-nexus-*`; people sign in as the
  `secrets-admin` service account, so Kubernetes RBAC decides who writes the secrets. Only
  external-secrets' namespace can reach it (NetworkPolicy).
- **`kubernetes/modules/cluster-secret-store/openbao`:** the store for a cluster running the
  `openbao` module. kind's apps get their secrets from it, seeded with the clouds' keys by a Job
  that signs in as `secrets-admin` (`clusters/kind/modules/openbao/seed.yaml`); `fake` stays, for a cluster with neither a cloud
  nor OpenBao.

### Changed

- **`kubernetes/clusters`: the `cluster-secret-store` Kustomization waits for the store to be
  Ready** on every cluster (`healthCheckExprs`). Flux didn't read a `ClusterSecretStore`'s
  `Ready` condition, so it called a store external-secrets couldn't sign in to ready.
