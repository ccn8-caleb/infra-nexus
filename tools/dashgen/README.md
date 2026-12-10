# dashgen

infra-nexus's Grafana dashboards, as Go, built with Grafana's
[Foundation SDK](https://github.com/grafana/grafana-foundation-sdk): one file per dashboard in
`dashboards/`, shared panel styles and thresholds in `helpers.go`. Started from Kintsugi's
dashboards, whose style and thresholds they keep.

```sh
make dashboards          # from the repository root: writes each dashboard's JSON
make dashboards-check    # go vet and go test: fails if the JSON is stale, or panels overlap or lack a query
```

`dashboards.All` names the file each dashboard is written to, relative to the repository root.
The JSON is committed, because that's what Grafana loads: the monitoring module
(`kubernetes/modules/monitoring/dashboards/`) makes each a ConfigMap Grafana's sidecar picks up.
Never edit the JSON by hand. To experiment, use **Save as** in Grafana, then port the change here.

| Dashboard | uid | Written to |
| --- | --- | --- |
| infra-nexus apps | `infra-nexus-apps` | `kubernetes/modules/monitoring/dashboards/infra-nexus-apps.json` |
