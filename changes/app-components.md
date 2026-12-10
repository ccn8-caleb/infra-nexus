### Added

- **`kubernetes/components`: what an app uses from the platform, as Components its overlay
  adds.** `gateway-route` exposes the app through the public Gateway (an `HTTPRoute` to its
  Service's `http` port); `store-secret` gives it its settings from the cluster's secret store
  (the store's `infra-nexus-<app>`, a JSON object, as environment variables). Each reads the app
  from its overlay, so the same component serves any app.
- **`kubernetes/clusters/<cluster>/apps.yaml`: each app declares what it needs.** One Flux
  `Kustomization` per app, whose `dependsOn` lists the modules its components need (podinfo:
  `gateway`, `cluster-secret-store`), so it's applied only once they're Ready.

### Changed

- **podinfo's base is the app alone,** with no route or secret, so it runs on any cluster;
  `apps/<cluster>/podinfo` adds them. **Breaking:** a cluster running 0.1.2 has one `apps`
  Kustomization, which this release replaces with `podinfo`. Before it upgrades, run
  `kubectl -n flux-system patch kustomization apps --type merge -p '{"spec":{"prune":false}}'`,
  or Flux deletes podinfo's namespace, and everything in it, before recreating it.
- **`environments/bh-e2e`: podinfo's settings are one JSON secret,** `infra-nexus-podinfo`
  (`{"PODINFO_UI_MESSAGE": ...}`), in Parameter Store and Key Vault, replacing
  `infra-nexus-podinfo-message`. Applying it replaces the parameter and the secret.
