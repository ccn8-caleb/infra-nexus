# 002 infra-nexus is the public reference infrastructure; terraform-nexus becomes private

## Status

Decided (2026-12-08).

## Context

The concatn8 projects are a public portfolio, and this repository's main job is to show platform
engineering: how cloud infrastructure, clusters and the workloads on them fit together, tested.

The reference Terraform ([decision 001](001-nexus-holds-the-reference-terraform.md)) was built in
terraform-nexus, on a branch that hadn't merged. terraform-nexus also holds older Terraform
experiments (`terraform-aws/`, `terraform-az/`, `terraform-gcp/`) that don't validate. Kubernetes
reference material had no home: the clusters were in terraform-nexus, and the only manifest was
build-helpers' e2e fixture.

## Criteria

- One public place a reviewer can follow from network to cluster to workload.
- Nothing public that doesn't validate or that reads as unfinished.
- One copy of each piece of Terraform (AI build rule 7).
- build-helpers' end-to-end tests keep fetching their environments from a public repository, with
  no token.

## Options

1. **Rename terraform-nexus and add Kubernetes to it.** Keeps history, but the older experiments
   stay in the same repository as the reference material, or have to be deleted.
2. **A separate kubernetes-nexus next to terraform-nexus.** Splits the cluster Terraform from what
   runs on it, so the link between them is hard to see.
3. **A new infra-nexus holding the reference Terraform and Kubernetes; terraform-nexus goes
   private** and stays a Terraform-only area for experiments.

## Decision

Option 3.

- infra-nexus is public and holds everything decision 001 gave nexus: `modules/` and
  `environments/`, including `environments/bh-e2e`. They move here from terraform-nexus's
  `feature/reference-terraform` branch, which won't merge there.
- infra-nexus also holds reference Kubernetes material (cluster add-ons, workloads, a local
  cluster checked in CI), added one pull request per topic.
- Decision 001's split still holds: reference infrastructure here, mechanisms (deploy, release,
  clean-up) in build-helpers. Applying configuration to a throwaway local cluster in CI counts
  as a check, like `terraform validate`, not as deploying.
- terraform-nexus is made private by the owner and keeps its older Terraform. Nothing public
  links to it.

## Consequences

- build-helpers' `feature/testenv-from-nexus` branch fetches infra-nexus instead of
  terraform-nexus, at a commit pinned after this repository's first merge to `master`.
- The commit history from terraform-nexus isn't carried over: the files arrive in one commit
  that names their source commit.
- The bootstrap identities' Terraform state goes wherever the owner applies
  `environments/bh-e2e/bootstrap/*` from, as in decision 001. The first plan there should show
  only moves.
- concatn8.com's project page for terraform-nexus needs replacing with one for infra-nexus.
- A CI check for Kubernetes material (kind, manifest validation) is added with the first
  Kubernetes pull request.
