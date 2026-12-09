# 003 The repository is versioned and tagged as one, and test coverage is measured and enforced

## Status

Draft.

## Context

[Decision 001](001-nexus-holds-the-reference-terraform.md) gave this repository no versions,
changelog or tags: callers pin a commit, and the commit messages say what changed. It left the door
open: "tags and a changelog can be added then, by a decision that keeps the release mechanism in
build-helpers".

A commit pin works, but it doesn't name a point in time. Someone reading `?ref=3d64d2c` can't tell
which state of the modules that is, or what changed since, without reading the history. The
repository is also a portfolio, and versioned, documented releases are what a reader expects of a
module library.

Separately, the README's test claims were wrong: 6 of the 8 Terraform directories had tests, and
nothing failed CI when one had none. By a rough count, 7 of the 9 input validation rules had a
test that triggers them. Terraform has no coverage tool, so there's no number to keep a claim
honest.

### How module libraries are versioned elsewhere

Checked on 2026-12-09:

- **Version scheme.** SemVer git tags, `vX.Y.Z`, are the norm. Azure Verified Modules requires
  them ([SNFR17](https://azure.github.io/Azure-Verified-Modules/spec/SNFR17)). Before 1.0,
  `0.MINOR.PATCH`, with no compatibility promised.
- **Layout.** The large public libraries put one module in each repository, named
  `terraform-<provider>-<name>`: terraform-aws-modules, Azure Verified Modules,
  terraform-google-modules. The public Terraform Registry requires it.
- **Monorepos** do one of two things. Gruntwork's module repositories tag the whole repository, so
  every module moves with each tag
  ([Using Versioned Modules](https://docs.gruntwork.io/2.0/docs/library/guides/versioning)). Or
  each module gets path-prefixed tags (`aws/s3-bucket/v1.2.3`): HCP Terraform's private registry
  can publish from one repository with a tag prefix per module
  ([Publish private modules](https://developer.hashicorp.com/terraform/cloud-docs/registry/publish-modules)),
  and release tools such as terraform-module-releaser do the same. Per-module tags work, but need
  a note on which tags belong to which paths, and are less common.
- **Releases.** `CHANGELOG.md` is generated, never written by hand, and CI tags on a merge to the
  default branch. terraform-aws-modules uses semantic-release and terraform-google-modules uses
  release-please, both deciding the bump from Conventional Commits.
- **Live configuration** (root configurations that are applied, like `environments/`) isn't
  versioned: it pins module versions and is deployed from a branch.

## Criteria

- A caller can pin the modules at any point in time by a readable name, and see what changed.
- The model is one a reader of module libraries recognises.
- The release mechanism lives in build-helpers (decision 001): this repository only calls it.
- Versions follow the same conventions as the other concatn8 projects, so there's one way to
  release across them.
- Coverage is a number the tools compute, not a claim someone keeps up by hand, and CI enforces it.

## Options

**Versioning**

1. **Commit pins, as now.** No mechanism, but no names, no release notes, and no way to tell
   which state of the modules a pin is.
2. **One version for the whole repository** (`?ref=v0.1.3`). Gruntwork's model for a monorepo.
   Simple, and every tag is a set of modules tested together. But every module gets a new version
   when any of them changes, so a caller reads the changelog to see whether theirs did.
3. **A version per module** (`?ref=modules/aws/eks/v0.1.3`). A version moves only when that module
   changes. More moving parts: a version series, changelog and change-file check per module, and
   a less common tag layout.
4. **A repository per module** (`terraform-aws-eks`, tagged `v0.1.3`). The large public
   libraries' model, and the only one the public Terraform Registry accepts. It replaces decisions
   001 and 002: the modules leave this repository, and the environments here would pin them by
   tag instead of using them by relative path.

**Coverage**

1. **Directories with tests:** every directory with `.tf` files has `tests/*.tftest.hcl`.
2. **Directories and input validations:** also, every `validation` rule on a variable has a test
   that triggers it (`expect_failures`), since rejecting bad input early is most of what the
   plan-only tests are for.
3. **Resource or attribute coverage:** which resources and attributes the tests assert on. No
   mainstream tool measures it, and it would need build-helpers to understand plans as well as
   configuration.

## Decision

**Versioning: option 2, one version for the whole repository.**

- A `VERSION` file at the root (just `x.y.z`), `CHANGELOG.md` at the root, and change files under
  `changes/`, as in the other concatn8 projects; build-helpers'
  [releasing guide](https://github.com/ccn8-caleb/build-helpers/blob/master/docs/development/releasing.md)
  describes the same flow.
- Releases are tagged `v<x.y.z>`. Callers pin
  `git::https://github.com/ccn8-caleb/infra-nexus.git//modules/aws/eks?ref=v0.1.0`. Tags are never
  moved or deleted, so every version stays available. A commit still works as a `ref`.
- Versions follow the org's conventions: a patch bump per release, the minor number only for a
  milestone, and 0.x is alpha. The first release is 0.1.0.
- A pull request into `development` adds a change file, and CI fails if it doesn't (unless it has
  the `no changelog` label). Opening the release pull request from `development` into `master`
  turns the change files into the next version and its changelog entry. Merging it tags the
  release.
- **A change that breaks callers says so in its change file**, naming the module and what a caller
  has to change. Under the org's conventions a breaking change can arrive in a patch release, as
  0.x allows, so the changelog is where a caller learns it. Callers pin an exact tag, so nothing
  reaches them until they move the pin.
- `environments/` and `kubernetes/` are released under the same version but promise nothing to
  callers: the environments are root configurations, and build-helpers may keep pinning them by
  commit.

Two places where this differs from the libraries above, on purpose: the bump comes from change
files and the org's patch-per-release rule, not from Conventional Commits, and the tooling is
`bh changelog`, not semantic-release or release-please. Both keep one way of releasing across the
concatn8 projects. Callers still get what the industry model gives them: SemVer tags that never
move, and a generated changelog.

**Coverage: option 2, directories and input validations.**

- **Directory coverage:** every directory with `.tf` files under `modules/` and `environments/`
  has tests.
- **Validation coverage:** every variable with `validation` blocks appears in `expect_failures` in
  at least as many test runs as it has blocks.
- Both are computed by `bh tf coverage` from the configuration and test files, reported per
  directory, and `make check` fails on any gap. The README shows the numbers.
- What they don't measure, and the README says so: what the tests assert about each resource, and
  how the real clouds behave. The second is covered by build-helpers' end-to-end tests, which apply
  the environments to real AWS and Azure.

**The mechanisms live in build-helpers.** `bh changelog check`, `release` (which reads a plain
`VERSION` file) and `tag` (the version gate and release tag) do the work, as they do for
build-helpers itself, and `bh tf coverage` measures coverage. This repository's workflows only call
`bh`.

## Consequences

- Decision 001's rule that this repository has no versions, changelog or tags is replaced. Its
  other rule stands: the mechanisms are in build-helpers.
- `CLAUDE.md` and the README change when the versioning lands: "callers pin a commit" becomes
  "callers pin a tag".
- The order of work: build-helpers releases `bh changelog tag` and plain `VERSION` files
  (build-helpers PR #45). `bh tf coverage` is already on its `development`. Then this repository
  adds the Azure environments' tests and the missing validation tests (`github-oidc-role`'s
  `max_session_duration`, the Azure bootstrap's `openbao_graph_permission`), and turns on the
  coverage gate. Then it adds `VERSION`, `CHANGELOG.md`, `changes/` and the release workflows, and
  the first release is 0.1.0.
- A caller can't tell from the version whether the module they use changed: they read the
  changelog, whose items name the module.
- If a module ever needs to be published to the Terraform Registry, or released on its own
  schedule, option 4 or 3 can replace this by a decision of its own.
- Policy scanning (for example Trivy's Terraform checks) is a different kind of check, and is left
  for later.

## Input

- On 2026-12-09 the owner asked for versioning modelled as closely as possible on industry
  practice, rather than on earlier drafts of this decision, which recorded choices the owner
  hadn't made. Given the options above, they chose option 2, one version for the whole
  repository, kept in the same way as the other concatn8 projects.
- The owner asked that the mechanism stay in build-helpers, since build-helpers is meant to hold
  the scripting that builds and ships this repository's infrastructure. **[unconfirmed: carried
  over from the earlier draft]**
- Coverage option 2. **[unconfirmed: the earlier draft recorded this as the owner's choice on
  2026-12-08; to be confirmed]**
