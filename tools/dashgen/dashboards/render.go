package dashboards

import (
	"encoding/json"
	"fmt"

	"github.com/grafana/grafana-foundation-sdk/go/dashboard"
)

// All returns every dashboard, keyed by the file it's written to, relative
// to the repository root.
func All() map[string]*dashboard.DashboardBuilder {
	return map[string]*dashboard.DashboardBuilder{
		"kubernetes/modules/monitoring/dashboards/infra-nexus-apps.json": Apps(),
	}
}

// Render builds every dashboard and returns its JSON, keyed as in All. The
// output is deterministic, so it can be diffed and committed.
func Render() (map[string][]byte, error) {
	out := map[string][]byte{}
	for name, builder := range All() {
		d, err := builder.Build()
		if err != nil {
			return nil, fmt.Errorf("%s: %w", name, err)
		}
		b, err := json.MarshalIndent(d, "", "  ")
		if err != nil {
			return nil, fmt.Errorf("%s: %w", name, err)
		}
		out[name] = append(b, '\n')
	}
	return out, nil
}
