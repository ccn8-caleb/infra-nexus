# Change files

Every pull request into `development` adds a file here describing its change for the person using
the modules or environments. Name it after the change (`eks-zone-spread.md`), and use the sections
of a changelog entry:

```markdown
### Changed

- **`eks`: nodes spread across three zones.** `subnet_ids` now needs a subnet in each zone.
  **Breaking:** pass three subnets, one per zone, before moving your pin.
```

- The sections are `### Added`, `### Changed`, `### Deprecated`, `### Removed`, `### Fixed` and
  `### Security`, each with list items; nothing goes before the first heading.
- Start each item with the module or directory it's about (`eks`, `environments/bh-e2e/azure`).
- **A change that breaks callers says so** with **Breaking:** and what a caller has to change. In
  0.x a breaking change can ship in a patch release, so the changelog is where callers learn it.

Don't bump `VERSION` or add a `CHANGELOG.md` entry yourself. When the release pull request from
`development` into `master` opens, the Prepare release workflow runs `bh changelog release`: it
bumps the version, writes these files into the new `CHANGELOG.md` entry and deletes them. Merging
it tags the release `v<version>`. A pull request callers won't notice (a typo, CI) can skip the
file with the `no changelog` label; if a release has nothing else, the `maintenance` label on the
release pull request releases it anyway. A `minor` label makes it a milestone.
