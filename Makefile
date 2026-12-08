# Checks for modules/, environments/ and kubernetes/. CI runs `make check` and
# `make kind-test`.
# make check needs terraform, kubectl, bh (go install github.com/ccn8-caleb/build-helpers/cmd/bh@latest),
# terraform-docs (go install github.com/terraform-docs/terraform-docs@v0.25.1) and
# kubeconform (go install github.com/yannh/kubeconform/cmd/kubeconform@v0.8.0).
# make kind-test also needs Docker and kind (go install sigs.k8s.io/kind@v0.33.0).

BH ?= bh
TERRAFORM ?= terraform
TERRAFORM_DOCS ?= terraform-docs
KUBECTL ?= kubectl
KUBECONFORM ?= kubeconform
KIND ?= kind
CHECKED := modules environments
# Every module directory: each has a README its reference is generated into.
MODULES := $(sort $(dir $(wildcard modules/*/*/versions.tf)))

.PHONY: check fmt validate test docs docs-check k8s-check kind-up kind-test kind-down

check: fmt docs-check validate test k8s-check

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
# providers, so no cloud access is needed. Runs after validate, which
# initialises each directory.
test: validate
	@set -e; for t in $$(find $(CHECKED) -path '*/.terraform' -prune -o -type d -name tests -print | sort); do \
	  d=$$(dirname $$t); echo "== $$d"; $(TERRAFORM) -chdir=$$d test -no-color; done

# ---- Kubernetes -------------------------------------------------------------

# Every app under kubernetes/apps: a Kustomize directory whose namespace is
# named after it.
APPS := $(sort $(patsubst %/,%,$(dir $(wildcard kubernetes/apps/*/kustomization.yaml))))
# The Kubernetes version the manifests are validated against: the kind node
# image's (kubernetes/kind/cluster.yaml).
K8S_VERSION := 1.35.8
KUBECONFORM_FLAGS := -strict -summary -kubernetes-version $(K8S_VERSION)

# No cluster needed: every image pinned by digest, and every app's rendered
# manifests and every test valid against the Kubernetes API schemas.
k8s-check:
	$(BH) k8s image-lint --require-digest kubernetes/apps kubernetes/tests
	@set -e; for a in $(APPS); do echo "== $$a"; \
	  $(KUBECTL) kustomize $$a | $(KUBECONFORM) $(KUBECONFORM_FLAGS) -; done
	$(KUBECONFORM) $(KUBECONFORM_FLAGS) kubernetes/tests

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

# Applies every app, waits for its rollouts, then runs every smoke test in
# kubernetes/tests (Jobs that must complete; a rerun replaces the old Job).
# Leaves the cluster up: make kind-down removes it.
kind-test: kind-up
	@set -e; for a in $(APPS); do ns=$$(basename $$a); echo "== $$a"; \
	  $(KUBECTL) apply -k $$a; \
	  $(BH) k8s rollout-wait -n $$ns --timeout 3m $$($(KUBECTL) get deploy -n $$ns -o name); done
	@set -e; for t in kubernetes/tests/*.yaml; do echo "== $$t"; \
	  $(KUBECTL) delete --ignore-not-found --wait -f $$t; \
	  $(KUBECTL) apply -f $$t; \
	  $(KUBECTL) wait --for=condition=complete --timeout=150s -f $$t \
	  || { $(KUBECTL) describe -f $$t; exit 1; }; done

kind-down:
	$(KIND) delete cluster --name $(KIND_CLUSTER) --kubeconfig $(KIND_KUBECONFIG)
