# Security baseline

Pending operational items recorded on 2026-12-13, so they survive the session and can be
picked up later.

## Repo UI toggles (pending)

Enable in Settings → Code security and analysis:

- Dependency graph
- Dependabot alerts
- Dependabot security updates
- Secret scanning
- Push protection

## Why not via API

- `gh api repos/AD-Paladins/SwiftyCitizen/security_and_analysis` returns 404 with the
  current token scopes: the endpoint requires repo admin permission, and 404 means "not
  allowed to tell you", not "the feature does not exist".
- `gh api repos/AD-Paladins/SwiftyCitizen/dependabot/alerts` returns 403 "Dependabot
  alerts are disabled for this repository.": the feature itself is off, independent of
  permissions.

After toggling, re-verify with:

```bash
gh api repos/AD-Paladins/SwiftyCitizen/dependabot/alerts
```

An empty alerts array (HTTP 200) confirms alerts are live.

## Dependency graph value

The dependency graph keys off manifests. PR #30 (merged 2026-12-13) introduced the
repository's first manifest, `Packages/SwiftyCitizenCore/Package.swift`, so Dependabot
alerts and security updates now have something to scan. Secret scanning and push
protection protect from today, regardless of manifests.

## Related deliberately-absent CI candidates

Warnings-as-errors (needs a diagnostics measurement first) and a tag-driven release
workflow (FolderSizeVisualizer's `release.yml` is the reference design) remain documented
as deliberate absences in `docs/standards/ci.md`; they are candidates, not pending items.
