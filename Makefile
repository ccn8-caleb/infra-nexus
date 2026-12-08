# Checks for modules/ and environments/. CI runs `make check`.
# Needs terraform, bh (go install github.com/ccn8-caleb/build-helpers/cmd/bh@latest)
# and terraform-docs (go install github.com/terraform-docs/terraform-docs@v0.25.1).

BH ?= bh
TERRAFORM ?= terraform
TERRAFORM_DOCS ?= terraform-docs
CHECKED := modules environments
# Every module directory: each has a README its reference is generated into.
MODULES := $(sort $(dir $(wildcard modules/*/*/versions.tf)))

.PHONY: check fmt validate test docs docs-check

check: fmt docs-check validate test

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
