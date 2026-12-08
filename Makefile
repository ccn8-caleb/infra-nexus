# Checks for modules/ and environments/. CI runs `make check`.
# Needs terraform and bh (go install github.com/ccn8-caleb/build-helpers/cmd/bh@latest).

BH ?= bh
TERRAFORM ?= terraform
CHECKED := modules environments

.PHONY: check fmt validate test

check: fmt validate test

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
