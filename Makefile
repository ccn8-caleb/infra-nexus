# Checks for modules/, environments/ and kubernetes/. CI runs `make check` and
# `make kind-test`.
# make check needs terraform, kubectl, bh (go install github.com/ccn8-caleb/build-helpers/cmd/bh@latest),
# terraform-docs (go install github.com/terraform-docs/terraform-docs@v0.25.1) and
# kubeconform (go install github.com/yannh/kubeconform/cmd/kubeconform@v0.8.0).
# Both need the flux CLI at FLUX_VERSION (https://github.com/fluxcd/flux2/releases).
# make kind-test also needs Docker and kind (go install sigs.k8s.io/kind@v0.33.0).

BH ?= bh
# bh run runs a command unchanged, with a status line and its duration, and
# when BH_REPORT names a file, adds a record of it there. CI sets BH_REPORT
# and ends each job with bh report summary; bh's terraform commands record
# into it too.
RUN = $(BH) run
TERRAFORM_DOCS ?= terraform-docs
KUBECTL ?= kubectl
KIND ?= kind
FLUX ?= flux
DOCKER ?= docker
CHECKED := modules environments
# One provider cache for every directory's terraform init, kept between runs:
# each provider is downloaded once, not once per directory. Lock files aren't
# committed here (.gitignore), so terraform has no checksums to check the
# cache against and would skip it; TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE
# lets it use the cache anyway. Set TF_PLUGIN_CACHE_DIR to use your own.
export TF_PLUGIN_CACHE_DIR ?= $(CURDIR)/.terraform-plugins
export TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE ?= true
# Every module directory: each has a README its reference is generated into.
MODULES := $(sort $(dir $(wildcard modules/*/*/versions.tf)))

.PHONY: check fmt validate test coverage docs docs-check k8s-check flux-version flux-check flux-components registry-up kind-up kind-test kind-down kind-module-list kind-module-test kind-module-down dashboards dashboards-check

check: fmt docs-check validate test coverage k8s-check flux-check dashboards-check

# Writes each module's reference (requirements, resources, inputs, outputs) into
# its README, between the BEGIN_TF_DOCS and END_TF_DOCS markers.
# Settings: .terraform-docs.yml.
docs:
	@set -e; for m in $(MODULES); do $(TERRAFORM_DOCS) -c $(CURDIR)/.terraform-docs.yml $$m; done

# Fails when a README's generated reference doesn't match its module.
docs-check:
	@set -e; for m in $(MODULES); do \
	  $(TERRAFORM_DOCS) -c $(CURDIR)/.terraform-docs.yml --output-check $$m \
	  || { echo "$${m}README.md is out of date: run make docs"; exit 1; }; done

# The Grafana dashboards are Go (tools/dashgen, with the Grafana Foundation
# SDK); their JSON, which the monitoring module loads, is written from it.
# Run after changing a dashboard, and commit the result.
dashboards:
	@cd tools/dashgen && go run . -root $(CURDIR)

# go test in tools/dashgen: fails when the committed JSON isn't what the Go
# makes, and on panels that overlap or have no query.
dashboards-check:
	@$(RUN) --name 'dashboards' -- sh -c 'cd tools/dashgen && go vet ./... && go test ./...'

fmt:
	@set -e; for d in $(CHECKED); do $(BH) terraform fmt-check $$d; done

# init -backend=false and validate in every directory with .tf files.
validate: | $(TF_PLUGIN_CACHE_DIR)
	@set -e; for d in $(CHECKED); do $(BH) terraform validate-all $$d; done

# Every directory's own tests (tests/*.tftest.hcl): plan-only with mock
# providers, so no cloud access is needed. bh tf test-all runs init and
# terraform test in each, reports every failing directory, and fails if it
# finds no tests.
test: | $(TF_PLUGIN_CACHE_DIR)
	@set -e; for d in $(CHECKED); do $(BH) terraform test-all $$d; done

$(TF_PLUGIN_CACHE_DIR):
	@mkdir -p $@

# Test coverage, which Terraform has no tool for: every directory with .tf
# files has tests, and every variable validation rule has a test run that
# triggers it (expect_failures). Fails on any gap. Reads files only.
coverage:
	@$(BH) terraform coverage $(CHECKED)

# ---- Kubernetes -------------------------------------------------------------

# kubernetes/apps/base/<app> is each app as every cluster runs it, and
# kubernetes/apps/<cluster> is the overlay applied to that cluster, with every
# app. kind-test rolls out every overlay on the kind cluster in turn, the
# clouds' first and kind's own last, so the cluster ends on its own overlay.
KIND_OVERLAY := kubernetes/apps/kind
OVERLAYS := $(filter-out $(KIND_OVERLAY),$(sort $(patsubst %/,%,$(dir $(wildcard kubernetes/apps/*/kustomization.yaml))))) $(KIND_OVERLAY)
# The Kubernetes version the manifests are validated against: the kind node
# image's (kubernetes/kind/cluster.yaml).
K8S_VERSION := 1.35.8

# ---- Flux (GitOps) ----------------------------------------------------------

# kubernetes/flux-system is Flux as every cluster installs it, generated from
# the flux CLI at this version; kubernetes/clusters/<cluster> points Flux at
# that cluster's overlay. CI installs the same CLI version.
FLUX_VERSION := 2.10.1
# Only the controllers the clusters use: sources, Kustomizations, and Helm
# releases for the platform modules (kubernetes/modules).
FLUX_COMPONENTS := source-controller,kustomize-controller,helm-controller
FLUX_INSTALL := kubernetes/flux-system/gotk-components.yaml
# The JSON schemas of Flux's custom resources, for kubeconform. Downloaded
# from the Flux release and checked against its checksums.
FLUX_SCHEMAS := .flux/schemas-$(FLUX_VERSION)

# Fails when the flux CLI isn't the version this repository installs.
flux-version:
	@v=$$($(FLUX) version --client | sed -n 's/^flux: v//p'); \
	[ "$$v" = "$(FLUX_VERSION)" ] || { echo "flux is $$v, need $(FLUX_VERSION) (FLUX_VERSION in the Makefile)"; exit 1; }

# Regenerates kubernetes/flux-system's install from the flux CLI, with every
# image pinned by the digest it has now. Run it after moving FLUX_VERSION or
# FLUX_COMPONENTS, and commit the result. Needs Docker (buildx) for the digests.
flux-components: flux-version
	@set -e; $(FLUX) install --export --components $(FLUX_COMPONENTS) > $(FLUX_INSTALL).tmp; \
	for img in $$(sed -n 's/^ *image: //p' $(FLUX_INSTALL).tmp); do \
	  digest=$$($(DOCKER) buildx imagetools inspect $$img --format '{{.Manifest.Digest}}'); \
	  sed -i "s|image: $$img\$$|image: $$img@$$digest|" $(FLUX_INSTALL).tmp; \
	done; mv $(FLUX_INSTALL).tmp $(FLUX_INSTALL)

# Fails when the committed install isn't what the flux CLI generates (a hand
# edit, or FLUX_VERSION moved without make flux-components). Digests aside.
flux-check: flux-version
	@mkdir -p .flux; $(FLUX) install --export --components $(FLUX_COMPONENTS) > .flux/install.yaml; \
	sed 's/@sha256:[0-9a-f]*$$//' $(FLUX_INSTALL) | diff -u .flux/install.yaml - > .flux/install.diff \
	|| { cat .flux/install.diff; echo "$(FLUX_INSTALL) is out of date: run make flux-components"; exit 1; }

# Downloads into a fresh directory, renamed into place only once the
# checksum matches, so an interrupted download is retried next time.
$(FLUX_SCHEMAS):
	@set -e; base=https://github.com/fluxcd/flux2/releases/download/v$(FLUX_VERSION); \
	mkdir -p .flux; tmp=$$(mktemp -d .flux/schemas.XXXXXX); \
	curl -fsSL -o $$tmp.tar.gz $$base/crd-schemas.tar.gz; \
	sum=$$(curl -fsSL $$base/flux_$(FLUX_VERSION)_checksums.txt | sed -n 's/  crd-schemas.tar.gz$$//p'); \
	echo "$$sum  $$tmp.tar.gz" | sha256sum --check --quiet; \
	tar xzf $$tmp.tar.gz -C $$tmp; mv $$tmp $@

# The Envoy Gateway chart Flux installs (kubernetes/modules), read from
# its OCIRepository so there's one pin, fetched by that digest. Its CRDs
# (Envoy Gateway's and the Gateway API's) are what bh k8s validate --crd
# checks the Gateway API resources against: the CRDs the clusters run.
EG_REPOSITORY := kubernetes/modules/envoy-gateway/repository.yaml
EG_CHART_URL := $(shell sed -n 's/^ *url: //p' $(EG_REPOSITORY))
EG_CHART_DIGEST := $(shell sed -n 's/^ *digest: //p' $(EG_REPOSITORY))
EG_CHART := .flux/envoy-gateway-$(subst sha256:,,$(EG_CHART_DIGEST))
EG_CRDS := $(EG_CHART)/gateway-helm/charts/crds/crds

$(EG_CHART):
	@set -e; mkdir -p .flux; tmp=$$(mktemp -d .flux/envoy-gateway.XXXXXX); \
	$(FLUX) pull artifact $(EG_CHART_URL)@$(EG_CHART_DIGEST) --output $$tmp >/dev/null; \
	mv $$tmp $@

# cert-manager's CRDs, for the same check. Its chart renders them as
# templates, so they come from the release's plain cert-manager.crds.yaml
# instead: the version is the tag in cert-manager's OCIRepository, and the
# file must match this checksum (from the release's asset list). Move the
# checksum when moving the chart.
CM_REPOSITORY := kubernetes/modules/cert-manager/repository.yaml
CM_VERSION := $(shell sed -n 's/^ *tag: //p' $(CM_REPOSITORY))
CM_CRDS_SHA256 := 29810b2a84c8ee0731a79679ee1dfd7e93cd750eb0244542eec47fa8700f2749
CM_CRDS := .flux/cert-manager-crds-$(CM_VERSION).yaml

# Downloaded beside the target, renamed into place only once the checksum
# matches.
$(CM_CRDS):
	@set -e; mkdir -p .flux; \
	curl -fsSL -o $@.download https://github.com/cert-manager/cert-manager/releases/download/$(CM_VERSION)/cert-manager.crds.yaml; \
	echo "$(CM_CRDS_SHA256)  $@.download" | sha256sum --check --quiet; \
	mv $@.download $@

# external-secrets' CRDs, likewise: its chart templates them, so they come
# from the release's external-secrets.yaml (the whole install; bh k8s
# validate --crd skips what isn't a CRD), for the version in its
# OCIRepository (the chart's tag is the version without the v), checked
# against this checksum. Move the checksum when moving the chart.
ESO_REPOSITORY := kubernetes/modules/external-secrets/repository.yaml
ESO_VERSION := v$(shell sed -n 's/^ *tag: //p' $(ESO_REPOSITORY))
ESO_CRDS_SHA256 := 34cf25e951da2aeefe465e6767036272a1db1f713b9be6a1b7bc811ae9a739c2
ESO_CRDS := .flux/external-secrets-$(ESO_VERSION).yaml

$(ESO_CRDS):
	@set -e; mkdir -p .flux; \
	curl -fsSL -o $@.download https://github.com/external-secrets/external-secrets/releases/download/$(ESO_VERSION)/external-secrets.yaml; \
	echo "$(ESO_CRDS_SHA256)  $@.download" | sha256sum --check --quiet; \
	mv $@.download $@

# The kube-prometheus-stack chart (the monitoring module), likewise fetched
# by the digest in its OCIRepository: its CRDs (the Prometheus Operator's)
# are what the ServiceMonitors are checked against.
KPS_REPOSITORY := kubernetes/modules/monitoring/repository.yaml
KPS_CHART_URL := $(shell sed -n 's/^ *url: //p' $(KPS_REPOSITORY))
KPS_CHART_DIGEST := $(shell sed -n 's/^ *digest: //p' $(KPS_REPOSITORY))
KPS_CHART := .flux/kube-prometheus-stack-$(subst sha256:,,$(KPS_CHART_DIGEST))
KPS_CRDS := $(KPS_CHART)/kube-prometheus-stack/charts/crds/crds

$(KPS_CHART):
	@set -e; mkdir -p .flux; tmp=$$(mktemp -d .flux/kube-prometheus-stack.XXXXXX); \
	$(FLUX) pull artifact $(KPS_CHART_URL)@$(KPS_CHART_DIGEST) --output $$tmp >/dev/null; \
	mv $$tmp $@

# Each cluster's overlays of the modules it adds components to
# (kubernetes/clusters/<cluster>/modules/<module>).
CLUSTER_MODULES := $(wildcard kubernetes/clusters/*/modules)

# No cluster needed: every image pinned by digest, and every app's, Flux's,
# every module's and each cluster's rendered manifests and every test valid
# against the Kubernetes API schemas, Flux's and the modules' CRDs (bh k8s
# validate renders each Kustomize directory and runs kubeconform -strict on
# it; a Component is checked in the overlays that use it).
k8s-check: $(FLUX_SCHEMAS) $(EG_CHART) $(CM_CRDS) $(ESO_CRDS) $(KPS_CHART)
	@$(RUN) --name 'image digests' -- \
	  $(BH) k8s image-lint --require-digest kubernetes/apps kubernetes/flux-system kubernetes/modules kubernetes/tests
	@$(RUN) --name 'manifests: apps, components, tests' -- \
	  $(BH) k8s validate --kubernetes-version $(K8S_VERSION) --crd $(EG_CRDS) --crd $(CM_CRDS) --crd $(ESO_CRDS) --crd $(KPS_CRDS) \
	  kubernetes/apps kubernetes/components kubernetes/tests
	@$(RUN) --name 'manifests: modules' -- \
	  $(BH) k8s validate --kubernetes-version $(K8S_VERSION) --crd $(EG_CRDS) --crd $(CM_CRDS) --crd $(ESO_CRDS) --crd $(KPS_CRDS) \
	  --schema-location '$(FLUX_SCHEMAS)/{{.ResourceKind}}{{.KindSuffix}}.json' kubernetes/modules $(CLUSTER_MODULES)
	@# kubeconform has no schema for CustomResourceDefinition itself (its
	@# OpenAPI definition refers to itself), so Flux's CRDs are skipped here.
	@# They're Flux's own, checked against the flux CLI by flux-check, and
	@# kind-test applies everything, so a kind with no schema still fails there.
	@$(RUN) --name 'manifests: Flux and clusters' -- \
	  $(BH) k8s validate --kubernetes-version $(K8S_VERSION) --ignore-missing-schemas \
	  --schema-location '$(FLUX_SCHEMAS)/{{.ResourceKind}}{{.KindSuffix}}.json' \
	  kubernetes/flux-system kubernetes/clusters

# The kind targets use a kubeconfig of their own, so they never change
# ~/.kube/config or its current context.
KIND_CLUSTER ?= infra-nexus
KIND_KUBECONFIG := $(CURDIR)/.kind/kubeconfig
kind-up kind-test kind-down: export KUBECONFIG = $(KIND_KUBECONFIG)
# The registry kind-test pushes the working tree to, for Flux on kind to
# fetch (kubernetes/clusters/kind/sync.yaml): on the kind Docker network as
# infra-nexus-registry:5000, and on the host at 127.0.0.1 only.
KIND_REGISTRY := infra-nexus-registry
KIND_REGISTRY_PORT := 5001
REGISTRY_IMAGE := registry:3.1.4@sha256:638d463b27fba27db23aede408d3460dbf887a5062d5035d05cfeea5505df1e7

# Creates the cluster, or reuses it if it's already up.
kind-up:
	@mkdir -p $(dir $(KIND_KUBECONFIG))
	@if $(KIND) get clusters | grep -qx '$(KIND_CLUSTER)'; then \
	  $(KIND) export kubeconfig --name $(KIND_CLUSTER) --kubeconfig $(KIND_KUBECONFIG); \
	else \
	  $(RUN) --name 'kind create cluster' -- $(KIND) create cluster --name $(KIND_CLUSTER) \
	    --config kubernetes/kind/cluster.yaml --kubeconfig $(KIND_KUBECONFIG) --wait 120s; \
	fi

# Starts the registry, or reuses it, and attaches it to the kind network.
registry-up: kind-up
	@if [ "$$($(DOCKER) inspect -f '{{.State.Running}}' $(KIND_REGISTRY) 2>/dev/null)" != true ]; then \
	  $(DOCKER) container rm --force $(KIND_REGISTRY) >/dev/null 2>&1 || true; \
	  $(DOCKER) run -d --name $(KIND_REGISTRY) -p 127.0.0.1:$(KIND_REGISTRY_PORT):5000 $(REGISTRY_IMAGE) >/dev/null; \
	fi
	@if [ "$$($(DOCKER) inspect -f '{{json .NetworkSettings.Networks.kind}}' $(KIND_REGISTRY))" = null ]; then \
	  $(DOCKER) network connect kind $(KIND_REGISTRY); \
	fi

# Two parts. First GitOps: this working tree (kubernetes/ only) is pushed to
# the registry, Flux is installed and pointed at it (kubernetes/clusters/kind),
# Flux installs every module and rolls the apps out, and every smoke test in
# kubernetes/tests runs (Jobs that must complete). So the test shows Flux
# creating the cluster's contents from the change being made.
#
# Then the overlays, with Flux's apps suspended (APP_KUSTOMIZATIONS): for each one,
# the clouds' first and kind's own last, kubectl applies it, every Deployment
# in it must roll out, and the smoke tests run again. The cloud overlays are
# rolled out for real, not dry-run: a server-side dry run validates a
# Deployment but not the pods its ReplicaSet will create, so a pod the API
# server rejects would pass it. They need the Gateway API CRDs, hence GitOps
# first. Applying kind's overlay last undoes the clouds' differences, then
# Flux resumes. The clouds' modules aren't applied: their load balancers and
# secret stores need a cloud (make k8s-check validates them).
#
# bh k8s job-run replaces a previous run, fails as soon as the Job fails, and
# prints the failed pods' exit codes and logs. A failed reconcile shows only
# as a timeout, so Flux's view of why is printed. Leaves the cluster up: make
# kind-down removes it.
FLUX_DEBUG = { $(FLUX) get all -A; $(FLUX) events -A; exit 1; }
# Pushes this working tree (kubernetes/ only) to the registry, for Flux on a
# kind cluster to fetch, and installs Flux there.
define FLUX_BOOTSTRAP
@$(RUN) --name 'GitOps: push this working tree' -- \
  $(FLUX) push artifact oci://localhost:$(KIND_REGISTRY_PORT)/infra-nexus:local --path=. \
  --source="$$(git config --get remote.origin.url || echo local)" \
  --revision="local@sha1:$$(git rev-parse HEAD)" --ignore-paths='/*,!/kubernetes/'
@$(RUN) --name 'GitOps: install Flux' -- $(KUBECTL) apply -k kubernetes/flux-system
@$(RUN) --name 'GitOps: Flux CRDs established' -- \
  $(KUBECTL) wait --for=condition=Established crd -l app.kubernetes.io/part-of=flux --timeout 1m
@$(RUN) --name 'GitOps: Flux controllers rolled out' -- \
  $(BH) k8s rollout-wait -n flux-system --timeout 3m \
  deployment/source-controller deployment/kustomize-controller deployment/helm-controller
endef
# The apps' Flux Kustomizations (kubernetes/clusters/kind/apps.yaml), which
# kind-test suspends while it applies the overlays itself.
APP_KUSTOMIZATIONS = $(KUBECTL) -n flux-system get kustomizations -l infra-nexus/layer=app -o jsonpath='{.items[*].metadata.name}'
kind-test: kind-up registry-up flux-version
	$(FLUX_BOOTSTRAP)
	@$(RUN) --name 'GitOps: point Flux at the kind cluster' -- $(KUBECTL) apply -k kubernetes/clusters/kind
	@# A reused cluster where an earlier run stopped part-way may still have
	@# the apps suspended.
	@for k in $$($(APP_KUSTOMIZATIONS)); do $(FLUX) resume kustomization $$k -n flux-system --wait=false >/dev/null 2>&1 || true; done
	@$(RUN) --name 'GitOps: reconcile flux-system' -- \
	  $(FLUX) reconcile kustomization flux-system -n flux-system --with-source --timeout 3m || $(FLUX_DEBUG)
	@# Each module and the apps: Flux applies them in dependsOn order.
	@set -e; for k in $$($(KUBECTL) -n flux-system get kustomizations -o jsonpath='{range .items[*]}{.metadata.name} {end}'); do \
	  [ "$$k" = flux-system ] && continue; \
	  $(RUN) --name "GitOps: $$k Ready" -- $(KUBECTL) -n flux-system wait kustomization/$$k --for=condition=Ready --timeout 10m \
	  || $(FLUX_DEBUG); done
	@set -e; for t in kubernetes/tests/*.yaml; do $(RUN) --name "GitOps: smoke test $$t" -- \
	  $(BH) k8s job-run --timeout 3m $$t; done
	@for k in $$($(APP_KUSTOMIZATIONS)); do $(FLUX) suspend kustomization $$k -n flux-system; done
	@set -e; for o in $(OVERLAYS); do \
	  $(RUN) --name "$$o: apply" -- $(KUBECTL) apply -k $$o; \
	  deploys=$$($(KUBECTL) get -k $$o \
	    -o jsonpath='{range .items[?(@.kind=="Deployment")]}{.metadata.namespace}/{.metadata.name} {end}'); \
	  for d in $$deploys; do $(RUN) --name "$$o: rollout $$d" -- \
	    $(BH) k8s rollout-wait -n $${d%%/*} --timeout 3m deployment/$${d#*/}; done; \
	  for t in kubernetes/tests/*.yaml; do $(RUN) --name "$$o: smoke test $$t" -- \
	    $(BH) k8s job-run --timeout 3m $$t; done; \
	done
	@set -e; for k in $$($(APP_KUSTOMIZATIONS)); do $(RUN) --name "GitOps: resume $$k" -- \
	  $(FLUX) resume kustomization $$k -n flux-system --timeout 3m || $(FLUX_DEBUG); done

kind-down:
	$(KIND) delete cluster --name $(KIND_CLUSTER) --kubeconfig $(KIND_KUBECONFIG)
	$(DOCKER) container rm --force $(KIND_REGISTRY)

# ---- kind: each module on its own -------------------------------------------

# make kind-module-test MODULE=<module>: on a new kind cluster of its own,
# Flux installs the module and only the modules it needs (its dependsOn in
# kubernetes/clusters/kind/modules.yaml, followed through), and each must get
# Ready. A module that only works because another one happened to be there
# fails here, where kind-test's full set would hide it. MODULE=none installs
# no module and rolls out every app's base, which must need nothing from the
# platform, then runs its smoke test (tests/<app>-smoke.yaml, through its
# Service). The cluster is new every time: CRDs an earlier run left behind
# would hide what a module needs. make kind-module-down deletes it; the
# registry is kind-test's (make kind-down removes it).
#
# make kind-module-list prints the modules, and none, as a JSON array: CI's
# matrix, so a new module is tested without changing the workflow.
MODULE ?=
MODULE_CLUSTER := infra-nexus-module
MODULE_KUBECONFIG := $(CURDIR)/.kind/module-kubeconfig
KIND_MODULES := kubernetes/clusters/kind/modules.yaml
# The kind cluster's module Kustomizations, as a stream of JSON objects
# (needs Flux's CRDs).
KIND_MODULES_JSON = $(KUBECTL) create --dry-run=client -o json -f $(KIND_MODULES)
# MODULE and every module it needs, one name per line.
MODULE_CLOSURE = $(KIND_MODULES_JSON) | jq -rs --arg m '$(MODULE)' \
  '(map({key: .metadata.name, value: [.spec.dependsOn[]?.name]}) | from_entries) as $$d \
   | def needs($$n): [$$n] + ([$$d[$$n][]? | needs(.)] | add // []); needs($$m) | unique | .[]'

kind-module-list:
	@{ echo none; sed -n 's/^  name: //p' $(KIND_MODULES); } | jq -R . | jq -cs .

kind-module-test kind-module-down: export KUBECONFIG = $(MODULE_KUBECONFIG)
kind-module-test: flux-version
	@[ -n "$(MODULE)" ] || { echo "set MODULE to one of: $$($(MAKE) -s kind-module-list)"; exit 2; }
	@$(KIND) delete cluster --name $(MODULE_CLUSTER) >/dev/null 2>&1 || true
	@$(MAKE) -s registry-up KIND_CLUSTER=$(MODULE_CLUSTER) KIND_KUBECONFIG=$(MODULE_KUBECONFIG)
	$(FLUX_BOOTSTRAP)
ifeq ($(MODULE),none)
	@set -e; for a in kubernetes/apps/base/*/; do a=$$(basename $$a); \
	  $(RUN) --name "$$a's base: apply" -- $(KUBECTL) apply -k kubernetes/apps/base/$$a; \
	  for d in $$($(KUBECTL) get -k kubernetes/apps/base/$$a \
	    -o jsonpath='{range .items[?(@.kind=="Deployment")]}{.metadata.namespace}/{.metadata.name} {end}'); do \
	    $(RUN) --name "$$a's base: rollout $$d" -- $(BH) k8s rollout-wait -n $${d%%/*} --timeout 3m deployment/$${d#*/}; done; \
	  $(RUN) --name "$$a's base: smoke test" -- $(BH) k8s job-run --timeout 3m kubernetes/tests/$$a-smoke.yaml; \
	done
else
	@$(KUBECTL) create --dry-run=client -o json -f kubernetes/clusters/kind/sync.yaml \
	  | jq -s '.[] | select(.kind == "OCIRepository")' > .kind/module-source.json
	@$(RUN) --name 'GitOps: the source' -- $(KUBECTL) apply -f .kind/module-source.json
	@set -e; mods=$$($(MODULE_CLOSURE)); \
	$(KIND_MODULES_JSON) | jq -se --arg m '$(MODULE)' 'any(.[]; .metadata.name == $$m)' >/dev/null \
	  || { echo "no module $(MODULE) in $(KIND_MODULES)"; exit 2; }; \
	echo "$(MODULE) needs:" $$(echo "$$mods" | grep -vx '$(MODULE)'); \
	$(KIND_MODULES_JSON) | jq -s --arg keep "$$mods" \
	  '{apiVersion: "v1", kind: "List", items: map(select(.metadata.name as $$n | $$keep | split("\n") | index($$n)))}' > .kind/module-kustomizations.json; \
	$(RUN) --name "GitOps: $(MODULE) and what it needs" -- $(KUBECTL) apply -f .kind/module-kustomizations.json; \
	for k in $$mods; do $(RUN) --name "GitOps: $$k Ready" -- \
	  $(KUBECTL) -n flux-system wait kustomization/$$k --for=condition=Ready --timeout 6m || $(FLUX_DEBUG); done
endif

kind-module-down:
	$(KIND) delete cluster --name $(MODULE_CLUSTER) --kubeconfig $(MODULE_KUBECONFIG)
