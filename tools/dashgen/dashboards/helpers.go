// Package dashboards defines infra-nexus's Grafana dashboards with the
// Grafana Foundation SDK. dashgen writes them as JSON, which Grafana loads.
// Started from Kintsugi's dashboards (ccn8-caleb/kintsugi, infra/monitoring),
// whose house style and thresholds they keep.
package dashboards

import (
	"github.com/grafana/grafana-foundation-sdk/go/cog"
	"github.com/grafana/grafana-foundation-sdk/go/common"
	"github.com/grafana/grafana-foundation-sdk/go/dashboard"
	"github.com/grafana/grafana-foundation-sdk/go/prometheus"
	"github.com/grafana/grafana-foundation-sdk/go/stat"
	"github.com/grafana/grafana-foundation-sdk/go/timeseries"
)

// DatasourceUID is the uid of the Prometheus datasource kube-prometheus-stack
// gives Grafana.
const DatasourceUID = "prometheus"

var promDS = common.DataSourceRef{Type: cog.ToPtr("prometheus"), Uid: cog.ToPtr(DatasourceUID)}

// Builders are mutable, so each call returns a new one.

func memorySteps() *dashboard.ThresholdsConfigBuilder {
	return steps("green", level{85, "orange"}, level{95, "red"})
}

// alertSteps turns any non-zero count red.
func alertSteps() *dashboard.ThresholdsConfigBuilder {
	return steps("green", level{1, "red"})
}

func base(uid, title, description string, tags ...string) *dashboard.DashboardBuilder {
	return dashboard.NewDashboardBuilder(title).
		Uid(uid).
		Description(description).
		Tags(append([]string{"infra-nexus"}, tags...)).
		Timezone(common.TimeZoneBrowser).
		Tooltip(dashboard.DashboardCursorSyncCrosshair).
		Readonly(). // provisioned from Git; edits in the UI could not be saved anyway
		Refresh("30s").
		Time("now-6h", "now")
}

// panelIDs hands out stable panel ids in declaration order (needed for
// ?viewPanel= links).
type panelIDs struct{ n uint32 }

func (p *panelIDs) next() uint32 {
	p.n++
	return p.n
}

// level is a threshold: from At upwards, values are shown in Color.
type level struct {
	At    float64
	Color string
}

// steps builds absolute thresholds: a base color, then increasing levels.
func steps(baseColor string, levels ...level) *dashboard.ThresholdsConfigBuilder {
	list := []dashboard.Threshold{{Color: baseColor}}
	for _, l := range levels {
		list = append(list, dashboard.Threshold{Value: cog.ToPtr(l.At), Color: l.Color})
	}
	return dashboard.NewThresholdsConfigBuilder().Mode(dashboard.ThresholdsModeAbsolute).Steps(list)
}

func thresholdColors() *dashboard.FieldColorBuilder {
	return dashboard.NewFieldColorBuilder().Mode(dashboard.FieldColorModeIdThresholds)
}

// rangeQuery is a time-series query; legend uses Prometheus label templates.
func rangeQuery(ref, expr, legend string) *prometheus.DataqueryBuilder {
	return prometheus.NewDataqueryBuilder().Datasource(promDS).RefId(ref).Expr(expr).LegendFormat(legend).Range()
}

// instantQuery returns only the latest value (stat panels).
func instantQuery(ref, expr, legend string) *prometheus.DataqueryBuilder {
	return prometheus.NewDataqueryBuilder().Datasource(promDS).RefId(ref).Expr(expr).LegendFormat(legend).Instant()
}

// lastValue reduces a series to its latest non-null value.
func lastValue() *common.ReduceDataOptionsBuilder {
	return common.NewReduceDataOptionsBuilder().Calcs([]string{"lastNotNull"})
}

// tile is a single-number stat panel with a background color and sparkline.
func tile(ids *panelIDs, title, description, unit string, w uint32, expr string) *stat.PanelBuilder {
	p := stat.NewPanelBuilder().
		Id(ids.next()).
		Title(title).
		Description(description).
		Datasource(promDS).
		Span(w).Height(4).
		WithTarget(instantQuery("A", expr, "")).
		Thresholds(steps("green")).
		ColorScheme(thresholdColors()).
		ColorMode(common.BigValueColorModeBackground).
		GraphMode(common.BigValueGraphModeArea).
		TextMode(common.BigValueTextModeValue).
		Orientation(common.VizOrientationAuto). // the SDK default "" stacks values vertically
		ReduceOptions(lastValue())
	if unit != "" {
		p.Unit(unit)
	}
	return p
}

// graph is the house style for time series: thin lines, a table legend on the
// right with mean/max/last, and a shared tooltip sorted by value.
func graph(ids *panelIDs, title, description, unit string, w, h uint32) *timeseries.PanelBuilder {
	p := timeseries.NewPanelBuilder().
		Id(ids.next()).
		Title(title).
		Description(description).
		Datasource(promDS).
		Span(w).Height(h).
		Thresholds(steps("green")).
		FillOpacity(10).
		LineWidth(1).
		ShowPoints(common.VisibilityModeNever).
		SpanNulls(common.BoolOrFloat64{Bool: cog.ToPtr(false)}).
		Legend(common.NewVizLegendOptionsBuilder().
			DisplayMode(common.LegendDisplayModeTable).
			Placement(common.LegendPlacementRight).
			ShowLegend(true).
			Calcs([]string{"mean", "max", "lastNotNull"}).
			SortBy("Max").
			SortDesc(true)).
		Tooltip(common.NewVizTooltipOptionsBuilder().
			Mode(common.TooltipDisplayModeMulti).
			Sort(common.SortOrderDescending))
	if unit != "" {
		p.Unit(unit)
	}
	return p
}

// allVariable is a multi-select query variable that defaults to All and
// matches everything (including series without the label) when All is chosen.
func allVariable(name, label, query string) *dashboard.QueryVariableBuilder {
	return dashboard.NewQueryVariableBuilder(name).
		Label(label).
		Datasource(promDS).
		Query(dashboard.StringOrMap{Map: map[string]any{"query": query, "refId": name}}).
		Definition(query).
		Refresh(dashboard.VariableRefreshOnTimeRangeChanged).
		Sort(dashboard.VariableSortAlphabeticalAsc).
		Multi(true).
		IncludeAll(true).
		AllValue(".*").
		Current(dashboard.VariableOption{
			Selected: cog.ToPtr(true),
			Text:     dashboard.StringOrArrayOfString{ArrayOfString: []string{"All"}},
			Value:    dashboard.StringOrArrayOfString{ArrayOfString: []string{"$__all"}},
		})
}
