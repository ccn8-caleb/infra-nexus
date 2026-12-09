### Added

- **Versioned releases.** The repository is released as one version, tagged `v<version>`, so a
  module can be pinned by a readable name (`?ref=v0.1.0`) instead of a commit, and `CHANGELOG.md`
  says what changed between pins. A commit still works as a `ref`.
- **Tests in every Terraform directory, enforced.** All 8 directories have tests, and every input
  validation rule has a test that triggers it; CI fails when one loses them.
