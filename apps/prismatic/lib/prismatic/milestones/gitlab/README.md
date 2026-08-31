# Gitlab

Projection of a validated milestone specification into GitLab (the system of record) and
reconciliation of GitLab state back into the planning plane.

_Path: `apps/prismatic/lib/prismatic/milestones/gitlab`_

## Navigation

- **Parent**: [milestones/](../README.md)
- **Children**: (leaf directory) # RDME:NO_CHILDREN

## Modules

- `Prismatic.Milestones.GitLab.Reconcile` — fetches the remote milestone and its issues through the
  canonical adapter (`Prismatic.Issues.Adapters.GitLab`), matches them to spec keys by correlation
  marker (title as fallback), derives per-issue status from GitLab state and labels, and reports
  drift (human edits, renames, missing markers).
- `Prismatic.Milestones.GitLab.Projection` — preview, plan and apply: computes the minimal set of
  idempotent operations (create/update milestone, create/update issues, `relates_to` links) from the
  spec and the reconciled remote state. Human text outside the managed region is preserved; a human
  edit inside the region at the current spec revision is reported and skipped, never overwritten.
- `Prismatic.Milestones.GitLab.Cache` — the projection cache (`<key>.gitlab.json`) that records
  GitLab identities produced by a sync. It is a cache, not a source of truth: reconciliation always
  re-verifies against GitLab.

## Safety model

`plan` never mutates; `apply` refuses an invalid spec, runs the plan operation by operation, and
writes the cache only after GitLab confirmed each identity. Retries converge: an existing issue is
found by its marker before anything is created.

[Up to prismatic](../../../../README.md)
