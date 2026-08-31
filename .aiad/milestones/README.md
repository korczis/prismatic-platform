# Milestone specifications

Human-authored, versioned milestone specifications — the source that `mix milestone.*` compiles into
a validated issue DAG and projects into GitLab (the system of record).

- `<key>.milestone.yaml` — the specification (schema documented in
  `docs/architecture/milestones/specification.md`; skeleton via `mix milestone.new <key>`).
- `<key>.gitlab.json` — projection cache written by `mix milestone.sync --apply`: GitLab identities
  only. It is a cache: reconciliation re-verifies against GitLab and deleting it is safe.

Tooling never rewrites a `.milestone.yaml`; bump `metadata.revision` when you change one so the
managed regions in GitLab are regenerated (human text outside them is preserved).

Commands: `mix milestone.validate <key>` · `mix milestone.inspect <key> [--remote]` ·
`mix milestone.sync <key> [--apply]` · skill `/milestone`. Design record: ADR-0112.
