### Added

- **`kubernetes/modules/monitoring`: Prometheus and Grafana.** Installed by Flux from the
  kube-prometheus-stack Helm chart (94.7.1, pinned by digest, its seven images too): the
  Prometheus Operator, Prometheus (7 days, a volume of its own), Grafana, kube-state-metrics and
  node-exporter. Prometheus scrapes every `ServiceMonitor` in the cluster. Grafana's admin
  password is random, kept in a Secret. The module is Ready once Prometheus is up. node-exporter
  runs alone in a privileged namespace, so the rest stays restricted. kind runs it.
- **`kubernetes/components/service-monitor`:** an app's metrics scraped by Prometheus (`/metrics`
  on its Service's `http` port); needs `monitoring`. podinfo adds it on kind, with a smoke test
  that Prometheus scrapes it.
- **`tools/dashgen`: Grafana dashboards as Go,** with Grafana's Foundation SDK, started from
  Kintsugi's. `make dashboards` writes their JSON; `make check` fails when it's stale. The first
  is **infra-nexus apps**: each app's pods, restarts, requests, errors, latency, CPU and memory.
