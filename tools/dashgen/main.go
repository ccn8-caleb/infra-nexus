// Command dashgen writes infra-nexus's Grafana dashboards as JSON, where the
// monitoring module loads them from (dashboards.All names each file).
//
//	make dashboards                 # from the repository root
//	go run . -root ../.. -check     # exits 1 if the JSON on disk is out of date
package main

import (
	"bytes"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"sort"

	"github.com/ccn8-caleb/infra-nexus/tools/dashgen/dashboards"
)

func main() {
	root := flag.String("root", "../..", "the repository root, which the dashboards' paths are relative to")
	check := flag.Bool("check", false, "only report files that differ from the generated output")
	flag.Parse()

	if err := run(*root, *check); err != nil {
		fmt.Fprintln(os.Stderr, "dashgen:", err)
		os.Exit(1)
	}
}

func run(root string, check bool) error {
	files, err := dashboards.Render()
	if err != nil {
		return err
	}
	names := make([]string, 0, len(files))
	for name := range files {
		names = append(names, name)
	}
	sort.Strings(names)

	var stale []string
	for _, name := range names {
		path := filepath.Join(root, name)
		if check {
			current, err := os.ReadFile(path)
			if err != nil || !bytes.Equal(current, files[name]) {
				stale = append(stale, name)
			}
			continue
		}
		if err := os.WriteFile(path, files[name], 0o644); err != nil {
			return err
		}
		fmt.Println("wrote", name)
	}
	if len(stale) > 0 {
		return fmt.Errorf("out of date (run make dashboards): %v", stale)
	}
	return nil
}
