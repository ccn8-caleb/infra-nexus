package dashboards

import (
	"github.com/grafana/grafana-foundation-sdk/go/common"
	"github.com/grafana/grafana-foundation-sdk/go/dashboard"
)

// AppsUID is the apps dashboard's uid: /d/infra-nexus-apps?var-app=<app>.
const AppsUID = "infra-nexus-apps"

// sel limits series to the selected apps: an app is its namespace.
const sel = `namespace=~"$app"`

// requests counts the apps' requests from the usual HTTP histogram
// (podinfo's, and most Go and Prometheus-client apps').
const requests = `http_request_duration_seconds_count{` + sel + `}`

// Apps shows the apps' health, requests and resources: every namespace
// labelled kintsugi.tier: app, which each app's base labels its Namespace.
func Apps() *dashboard.DashboardBuilder {
	ids := &panelIDs{}
	d := base(AppsUID, "infra-nexus apps",
		"The apps (namespaces labelled kintsugi.tier: app): pods, restarts, scraping, requests and resources. "+
			"Requests and latency need the app's metrics scraped (the service-monitor component).",
		"kubernetes").
		WithVariable(appVariable())

	d.WithPanel(tile(ids, "Ready pods", "Pods whose readiness probe passes.", "", 4,
		`sum(kube_pod_status_ready{condition="true", `+sel+`}) or vector(0)`))
	d.WithPanel(tile(ids, "Unavailable replicas", "Deployment replicas that aren't available now.", "", 4,
		`sum(kube_deployment_status_replicas_unavailable{`+sel+`}) or vector(0)`).
		Thresholds(alertSteps()))
	d.WithPanel(tile(ids, "Restarts (range)", "Container restarts in the selected time range.", "", 4,
		`sum(increase(kube_pod_container_status_restarts_total{`+sel+`}[$__range])) or vector(0)`).
		Thresholds(alertSteps()).Decimals(0))
	d.WithPanel(tile(ids, "Scrape targets down", "The apps' metrics endpoints Prometheus can't scrape.", "", 4,
		`count(up{`+sel+`} == 0) or vector(0)`).
		Thresholds(alertSteps()))
	d.WithPanel(tile(ids, "Requests", "Requests per second, all selected apps.", "reqps", 4,
		`sum(rate(`+requests+`[$__rate_interval])) or vector(0)`))
	d.WithPanel(tile(ids, "Server errors", "Share of requests answered with a 5xx status.", "percent", 4,
		`100 * (sum(rate(http_request_duration_seconds_count{`+sel+`, status=~"5.."}[$__rate_interval])) or vector(0))
  / sum(rate(`+requests+`[$__rate_interval]))`).
		Thresholds(steps("green", level{1, "orange"}, level{5, "red"})))

	d.WithPanel(graph(ids, "Requests by app and status", "Requests per second.", "reqps", 12, 9).
		WithTarget(rangeQuery("A", `sum by (namespace, status) (rate(`+requests+`[$__rate_interval]))`, "{{namespace}} {{status}}")))
	d.WithPanel(graph(ids, "Latency by app (p95)", "95% of requests took less than this.", "s", 12, 9).
		WithTarget(rangeQuery("A", `histogram_quantile(0.95, sum by (namespace, le) (rate(http_request_duration_seconds_bucket{`+sel+`}[$__rate_interval])))`, "{{namespace}}")))
	d.WithPanel(graph(ids, "CPU by pod", "100% = one full CPU core.", "percent", 12, 9).
		WithTarget(rangeQuery("A", `sum by (namespace, pod) (rate(container_cpu_usage_seconds_total{`+sel+`, container!=""}[$__rate_interval])) * 100`, "{{pod}}")))
	d.WithPanel(graph(ids, "Memory by pod (of its limit)", "Working set (without reclaimable page cache), against the pod's memory limit: orange from 85%, red from 95%.", "percent", 12, 9).
		Thresholds(memorySteps()).
		ThresholdsStyle(common.NewGraphThresholdsStyleConfigBuilder().Mode(common.GraphThresholdsStyleModeLine)).
		WithTarget(rangeQuery("A", `100 * sum by (namespace, pod) (container_memory_working_set_bytes{`+sel+`, container!=""})
  / sum by (namespace, pod) (kube_pod_container_resource_limits{`+sel+`, resource="memory"})`, "{{pod}}")))
	return d
}

// appVariable picks among the apps, all by default. All means each app in
// the list, not every namespace, so the platform's don't show up.
func appVariable() *dashboard.QueryVariableBuilder {
	const query = `label_values(kube_namespace_labels{label_kintsugi_tier="app"}, namespace)`
	return allVariable("app", "App", query).AllValue("")
}
