# ADR: ExDoc Documentation Portal at `/docs`

**Date**: 2026-07-12
**Status**: Accepted
**Worktree**: `wt/claude/exdoc-docs-portal/20260712-205755`
**Refs**: GitLab #1883 (prompt extraction), see `.aiad/prompts/exdoc-docs-portal/` for the full mission prompt set

## Context

A parallel 6-agent discovery audit (see prompt `02-discovery-phase.prompt.md`) found this mission is
**not greenfield**. A partial implementation already exists:

- `PrismaticWeb.Plugs.ExDocStatic` (`apps/prismatic_web/lib/prismatic_web/plugs/ex_doc_static.ex`)
  serves a `doc/` directory (release root in prod, `File.cwd!()/doc` in dev) at `/docs*`, mounted
  in `endpoint.ex:283` — **before** `CSPNonce`, `SecurityHeaders`, and `Plug.Session`.
- If `doc/` is missing (always true in prod today), it 302-redirects to `/api/perimeter/docs`
  (Swagger UI) instead of 404ing.
- The Dockerfile explicitly documents skipping ExDoc generation (`Dockerfile:169,205`).
- `mix.exs` release config already sets `strip_beams: [keep: ["Docs", "Dbgi"]]` — BEAM doc chunks
  are preserved, unrelated to but compatible with this mission.
- No `mix prismatic.docs.*` task family exists; justfile's `docs` recipe references a nonexistent
  `mix docs.serve` / `mix docs.validate`.
- No GitLab CI job builds or verifies ExDoc output (GitLab is the authoritative CI system here).
- Auth: `PrismaticWeb.Plugs.Auth` always assigns a synthetic guest user when unauthenticated, which
  neutralizes `RequireAuthenticatedUser`'s redirect for plug-pipeline routes (this is a pre-existing
  gap shared with `/admin`, not something introduced by this mission).

## Decision

**Extend the existing custom-Plug architecture (mission prompt `03`'s "Option B"), not switch to
Option A (bare `Plug.Static` under `priv/static/docs`).** `ExDocStatic` is already built, tested,
and encodes the `doc/`-at-release-root convention; re-architecting to `priv/static/docs` would
throw away working code and its regression test for no benefit.

Concretely:

1. **Serving/auth** (prompt `05`, `08`, `14`): move `PrismaticWeb.Plugs.ExDocStatic` to mount
   *after* `CSPNonce`, `SecurityHeaders`, and `Plug.Session` in the endpoint pipeline. Add a runtime
   config gate (`Prismatic.DocsPortal`, mirroring the `Prismatic.Demo` boolean-flag shape) with
   `PRISMATIC_DOCS_ENABLED` / `PRISMATIC_DOCS_REQUIRE_AUTH` / `PRISMATIC_DOCS_PATH`. When auth is
   required, check `assigns[:guest?] == true` directly in the plug (not just
   `RequireAuthenticatedUser`, which the guest-fallback neutralizes) and redirect to `/login`. This
   is a narrow, local fix scoped to `/docs` — it does **not** attempt to fix the platform-wide
   guest-bypass gap affecting `/admin` and others, which is out of scope for this mission.
2. **Mix task family** (prompt `04`): `Mix.Tasks.Prismatic.Docs.{Build,Clean,Verify,Open}` in the
   `Mix.Tasks.Prismatic.X.Y` namespace (avoids collision with the unrelated existing
   `Mix.Tasks.Docs.*` platform-doc-generator family and ExDoc's own built-in `mix docs`).
3. **Docker** (prompt `06`): add a dedicated `docs-build` stage running with `MIX_ENV=dev` (deps
   fetched unrestricted, so `:ex_doc` — currently `only: :dev, runtime: false` — is available
   without changing its dependency declaration), running `mix docs`, producing static HTML, copied
   forward into the `builder` stage at the `doc/` path the existing plug already expects. No change
   to the `ex_doc` dependency's `only: :dev` scoping is needed.
4. **CI** (prompt `07`): add GitLab CI jobs (`docs:build`, `docs:verify`) to `.gitlab-ci/`, matching
   the authoritative pipeline.
5. **Release** (prompt `10`): verify the Docker-generated `doc/` directory survives into the
   assembled release tree at the path `ExDocStatic` already reads from.

## Consequences

- Smaller diff than a from-scratch Option-A/B/C rebuild — extends working code.
- The plug-reorder is a real (if narrow) security-relevant change; scoped and tested explicitly.
- Does not fix the platform-wide `Plugs.Auth` guest-bypass gap (tracked as a separate, larger
  concern — flagged here for future action, not silently ignored).
- Docker image gains a docs-build stage (image/build-time cost); accepted per explicit user
  decision (2026-07-12) to have production `/docs` serve real content instead of redirecting to
  Swagger UI.
