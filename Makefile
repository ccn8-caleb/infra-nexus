# Checks for modules/, environments/ and kubernetes/. CI runs `make check` and
# `make kind-test`.
# make check needs terraform, kubectl, bh (go install github.com/ccn8-caleb/build-helpers/cmd/bh@latest),
# terraform-docs (go install github.com/terraform-docs/terraform-docs@v0.25.1) and
# kubeconform (go install github.com/yannh/kubeconform/cmd/kubeconform@v0.8.0).
# make kind-test also needs Docker and kind (go install sigs.k8s.io/kind@v0.33.0).

BH ?= bh
TERRAFORM_DOCS ?= terraform-docs
KUBECTL ?= kubectl
KIND ?= kind
CHECKED := modules environments
# Every module directory: each has a README its reference is generated into.
MODULES := $(sort $(dir $(wildcard modules/*/*/versions.tf)))

.PHONY: check fmt validate test coverage docs docs-check k8s-check kind-up kind-test kind-down

check: fmt docs-check validate test coverage k8s-check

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

fmt:
	@set -e; for d in $(CHECKED); do $(BH) terraform fmt-check $$d; done

# init -backend=false and validate in every directory with .tf files.
validate:
	@set -e; for d in $(CHECKED); do $(BH) terraform validate-all $$d; done

# Every directory's own tests (tests/*.tftest.hcl): plan-only with mock
# providers, so no cloud access is needed. bh tf test-all runs init and
# terraform test in each, reports every failing directory, and fails if it
# finds no tests.
test:
	@set -e; for d in $(CHECKED); do $(BH) terraform test-all $$d; done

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

# No cluster needed: every image pinned by digest, and every app's rendered
# manifests and every test valid against the Kubernetes API schemas
# (bh k8s validate renders each Kustomize directory and runs kubeconform
# -strict on it).
k8s-check:
	@$(BH) k8s image-lint --require-digest kubernetes/apps kubernetes/tests
	@$(BH) k8s validate --kubernetes-version $(K8S_VERSION) kubernetes/apps kubernetes/components kubernetes/tests

# The kind targets use a kubeconfig of their own, so they never change
# ~/.kube/config or its current context.
KIND_CLUSTER ?= infra-nexus
KIND_KUBECONFIG := $(CURDIR)/.kind/kubeconfig
kind-up kind-test kind-down: export KUBECONFIG = $(KIND_KUBECONFIG)

# Creates the cluster, or reuses it if it's already up.
kind-up:
	@mkdir -p $(dir $(KIND_KUBECONFIG))
	@if $(KIND) get clusters | grep -qx '$(KIND_CLUSTER)'; then \
	  $(KIND) export kubeconfig --name $(KIND_CLUSTER) --kubeconfig $(KIND_KUBECONFIG); \
	else \
	  $(KIND) create cluster --name $(KIND_CLUSTER) --config kubernetes/kind/cluster.yaml \
	    --kubeconfig $(KIND_KUBECONFIG) --wait 120s; \
	fi

# For each overlay: applies it, waits for every Deployment in it to roll out,
# then runs every smoke test in kubernetes/tests (Jobs that must complete).
# The cloud overlays are rolled out for real, not dry-run: a server-side dry
# run validates a Deployment but not the pods its ReplicaSet will create, so
# a pod the API server rejects would pass it. bh k8s job-run replaces a
# previous run, fails as soon as the Job fails, and prints the failed pods'
# exit codes and logs. Leaves the cluster up: make kind-down removes it.
kind-test: kind-up
	@set -e; for o in $(OVERLAYS); do echo "== $$o"; \
	  $(KUBECTL) apply -k $$o; \
	  deploys=$$($(KUBECTL) get -k $$o \
	    -o jsonpath='{range .items[?(@.kind=="Deployment")]}{.metadata.namespace}/{.metadata.name} {end}'); \
	  for d in $$deploys; do $(BH) k8s rollout-wait -n $${d%%/*} --timeout 3m deployment/$${d#*/}; done; \
	  for t in kubernetes/tests/*.yaml; do echo "== $$o: $$t"; $(BH) k8s job-run --timeout 3m $$t; done; \
	done

kind-down:
	$(KIND) delete cluster --name $(KIND_CLUSTER) --kubeconfig $(KIND_KUBECONFIG)
