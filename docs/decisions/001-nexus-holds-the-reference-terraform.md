# 001 terraform-nexus holds the reference Terraform; build-helpers holds the mechanisms

## Status

Decided (2026-12-04) in terraform-nexus. Still in force, with "nexus" now meaning
infra-nexus: [decision 002](002-infra-nexus-is-the-public-reference-infrastructure.md) moved the
reference Terraform here and widened the repository to Kubernetes. Kept as written otherwise.

Its rule that nexus has no versions, changelog or tags is superseded for `modules/` by
[decision 003](003-modules-are-versioned-one-by-one-and-coverage-is-measured.md): each module is
versioned and tagged on its own, with the mechanism still in build-helpers.

## Context

build-helpers kept Terraform templates in `testenv/`: the environments its end-to-end tests run
`bh release` against (a public-only VPC, ECS Fargate, EKS, Container Apps, AKS) and the one-time
GitHub OIDC identities its e2e workflow uses. They are the only Terraform in the concatn8 projects
that has been applied and checked against real clouds, and the guide in build-helpers already
offered them as a starting point for other environments. terraform-nexus held older examples
that no longer validate. Kintsugi plans Terraform modules of its own but hasn't started them.

A first attempt made nexus a versioned module library with its own release system (version file,
changelog, release workflow, tag script). The owner rejected that: nexus shouldn't hold deployment
mechanisms, and build-helpers shouldn't hold reference Terraform of its own.

## Criteria

- Each repository has one job: Terraform in nexus, mechanisms (tools, scripts, workflows) in
  build-helpers.
- One source of truth: no hand-kept copies that drift apart (AI build rule 7).
- The reference Terraform has a real user, so it stays correct.
- Callers choose when to take a change.

## Options

1. **Nexus holds modules and the environments; build-helpers fetches nexus at a pinned commit and
   runs them.** Each repository does one job. Every e2e run checks the Terraform against real
   clouds. Commits instead of tags: no release machinery in nexus.
2. **Nexus holds versioned modules with its own release system; build-helpers keeps its
   environments and pins module tags.** Rejected: nexus gains mechanisms, build-helpers keeps
   Terraform.
3. **Copies in nexus as examples.** Rejected: two copies that drift.

## Decision

Option 1.

- `modules/<cloud>/<module>/`: reusable pieces, each with plan-only tests using mock providers.
  AWS first: `network-public`, `ecs-fargate`, `eks`, `github-oidc-role`.
- `environments/bh-e2e/`: build-helpers' test environments and bootstraps, moved here whole. The
  AWS ones use the modules by relative path; Azure is moved as it was, and gets modules later.
- Nexus has CI checks (fmt, validate, tests, through bh's Terraform helpers) and nothing that
  deploys, releases or tags. Callers pin a commit:
  `git::https://github.com/ccn8-caleb/terraform-nexus.git//modules/<cloud>/<module>?ref=<commit>`.
- build-helpers keeps the mechanism: fetching nexus at one pinned commit, apply, test, destroy and
  clean-up, the e2e tests and their workload manifest.

## Consequences

- A change to the environments is two steps: a nexus pull request, then a build-helpers pull
  request that moves the pin and runs the e2e tests.
- build-helpers' e2e runs need GitHub to serve nexus before anything is created.
- A commit pin doesn't say what changed. The commit messages do, until a second caller needs
  release notes; tags and a changelog can be added then, by a decision that keeps the release
  mechanism in build-helpers.
- The bootstrap identities' state now lives wherever the owner applies `environments/bh-e2e/bootstrap/*`
  from. `moved` blocks keep the AWS role when it moved into the module.
- Kintsugi's planned modules are expected to start here. **[guess]** Not yet decided for
  Kintsugi; decide when its Terraform work starts.
