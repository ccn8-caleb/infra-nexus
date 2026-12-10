### Changed

- **`kubernetes/apps/base/podinfo`: objects carry `kintsugi.tier: app`.** With
  `app.kubernetes.io/part-of`, which the base already set, podinfo meets Kintsugi's workload-label
  policy. Selectors are unchanged, so nothing is replaced on the next reconcile.
- **`kubernetes/tests/podinfo-smoke.yaml`: the Job carries `app.kubernetes.io/part-of` and
  `kintsugi.tier`,** like the app it tests.
