### Added

- **`kubernetes/modules`: the platform as modules a cluster picks from.** Envoy Gateway,
  cert-manager, external-secrets, the issuers, the public Gateway and the secret store are each a
  module, reconciled by its own Flux `Kustomization` in `clusters/<cluster>/modules.yaml` once the
  modules it needs are ready (`dependsOn`), so a module that fails holds up only what needs it,
  and a cluster can leave one out. Options are Kustomize Components a cluster adds in its overlay
  of the module (the Gateway's `tls`, `cluster-ip` and `aws-nlb`; the issuers' `letsencrypt`;
  external-secrets' `azure-workload-identity`); the secret stores are alternatives (`fake`,
  `aws-parameter-store`, `azure-key-vault`). Each cluster gets the same objects as before, and
  the secret store now has the platform labels too.
