# 003 Each module is versioned and tagged on its own, and test coverage is measured and enforced

## Status

Decided (2026-12-08).

## Context

[Decision 001](001-nexus-holds-the-reference-terraform.md) gave this repository no versions,
changelog or tags: callers pin a commit, and the commit messages say what changed. It left the door
open: "tags and a changelog can be added then, by a decision that keeps the release mechanism in
build-helpers".

A commit pin works, but it doesn't name a point in time. Someone reading
`?ref=3d64d2c` can't tell which state of a module that is, or what changed since, without reading
the history. Using one module at an older point in time while taking another's newer changes
needs commit IDs picked from that history. The repository is also a portfolio, and versioned,
documented releases of each module are what a reader expects of a module library.

Separately, the README's test claims were wrong: 6 of the 8 Terraform directories had tests, and
nothing failed CI when one had none. By a rough count, 7 of the 9 input validation rules had a
test that triggers them. Terraform has no coverage tool, so there's no number to keep
a claim honest.

## Criteria

- A caller can pin any module at any point in time by a readable name, and see what changed.
- A caller only gets a new version of the module they use when that module changes.
- The release mechanism lives in build-helpers (decision 001): this repository only calls it.
- Coverage is a number the tools compute, not a claim someone keeps up by hand, and CI enforces it.
- Nothing is copied between the two repositories.

## Options

**Versioning**

1. **Commit pins, as now.** No mechanism, but no names, no release notes, and no way to tell a
   module's changes from the rest of the repository's.
2. **One version for the whole repository** (`?ref=v0.1.3`). Simple, and every tag is a set
   tested together. But every module gets a new version when any of them changes, and a caller
   can't tell from the version whether the module they use changed.
3. **A version per module** (`?ref=modules/aws/eks/v0.1.3`). Each module has its own version,
   changelog and tags, so a version moves only when that module changes. More moving parts: a
   version series per module, and the release has to work out which modules changed.

**Coverage**

1. **Directories with tests:** every directory with `.tf` files has `tests/*.tftest.hcl`.
2. **Directories and input validations:** also, every `validation` rule on a variable has a test
   that triggers it (`expect_failures`), since rejecting bad input early is most of what the
   plan-only tests are for.
3. **Resource or attribute coverage:** which resources and attributes the tests assert on. No
   mainstream tool measures it, and it would need build-helpers to understand plans as well as
   configuration.

## Decision

**Versioning: option 3, a version per module.**

- Each module, `modules/<cloud>/<module>/`, has a `VERSION` file (just `x.y.z`), a `CHANGELOG.md`
  and a `changes/` directory of change files, in the same format as build-helpers'.
- Releases are tagged `modules/<cloud>/<module>/v<x.y.z>`. Callers pin
  `git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/eks?ref=modules/aws/eks/v0.1.0`.
  Tags are never moved or deleted, so every version stays available. A commit still works as a
  `ref`.
- Versions follow the org's conventions: a patch bump per release, the minor number only for a
  milestone, and 0.x is alpha. Each module starts at 0.1.0.
- A pull request that changes a module adds a change file to that module's `changes/`, and CI
  fails if it doesn't. The release pull request from `development` into `master` turns each
  module's change files into its next version and changelog entry. Merging it tags every module
  whose version isn't tagged yet.
- **Not versioned:** `environments/` and `kubernetes/`. The environments are root configurations
  applied as they are, using the modules by relative path, and build-helpers pins them by commit.
  Nothing outside this repository uses `kubernetes/` yet. Either can get versions later, by a
  decision of its own, when it has a caller that needs them.

**Coverage: option 2, directories and input validations.**

- **Directory coverage:** every directory with `.tf` files under `modules/` and `environments/`
  has tests.
- **Validation coverage:** every variable with `validation` blocks appears in `expect_failures` in
  at least as many test runs as it has blocks.
- Both are computed by build-helpers from the configuration and test files, reported per directory,
  and `make check` fails on any gap. The README shows the numbers.
- What they don't measure, and the README says so: what the tests assert about each resource, and
  how the real clouds behave. The second is covered by build-helpers' end-to-end tests, which apply
  the environments to real AWS and Azure.

**The mechanisms live in build-helpers.** It gains plain `VERSION` files and tag prefixes in
`bh changelog`, a command that checks and creates release tags (replacing its own
`tools/release-tag.sh`, so both repositories use the same code), a change-file check per module,
and the coverage command. This repository's workflows only call `bh`.

## Consequences

- Decision 001's rule that this repository has no versions, changelog or tags is replaced for
  `modules/`. Its other rule stands: the mechanisms are in build-helpers.
- `CLAUDE.md` and the README change when the versioning lands: "callers pin a commit" becomes
  "callers pin a module's tag".
- The order of work: build-helpers gets the coverage command, then the changelog and tag support,
  and is released. Then this repository adds the Azure environments' tests and the missing
  validation tests (`github-oidc-role`'s `max_session_duration`, the Azure bootstrap's
  `openbao_graph_permission`), and turns on the coverage gate. Then it adds the versioning files and workflows, and the first release tags every
  module at 0.1.0.
- More to maintain: four version series instead of none, and a change file for every module
  change. A pull request that changes several modules needs a change file in each.
- Modules are released separately but are still tested together: the environments use them by
  relative path, so every check runs against the current state of every module.
- Policy scanning (for example Trivy's Terraform checks) is a different kind of check, and is left
  for later.

## Input

The owner chose per-module versions over one version for the repository, and directory and
validation coverage, on 2026-12-08. They asked that the mechanism stay in build-helpers, since
build-helpers is meant to hold the scripting that builds and ships this repository's
infrastructure.
