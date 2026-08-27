---
name: analyze
description: Repository and platform analysis hub — codebase archaeology for an external/legacy repo, or gap analysis (missing docs/tests/registry entries) across this platform with GitLab issue creation. Use for "analyze this repo" or "find gaps in X".
argument-hint: "[repo-path]|gaps <documentation|testing|registry|infrastructure> [target] [--dry-run]"
allowed-tools: Agent, Read, Write, Edit, Grep, Glob, Bash
---

# /analyze — Analysis Hub

Two distinct analysis modes that share a discovery-then-report shape: architecture archaeology on
an arbitrary repository, or gap analysis on *this* platform.

## Subcommand Routing

| Input | Scope |
|-------|-------|
| `/analyze <repo-path> [architecture\|dependencies\|technical-debt\|integration]` | **REPOSITORY ANALYSIS** below |
| `/analyze gaps <scope> [target] [options]` | **GAP ANALYSIS** below (absorbed from the former `analyze-gaps` skill) |

---

## REPOSITORY ANALYSIS

For an external or legacy codebase the user wants understood before integration/migration
(hand off deeper migration work to `/modernize`):

1. **Structure**: `find <path> -maxdepth 2 -type d`, identify the language/framework/build tool.
2. **Dependencies**: read the manifest (`mix.exs`, `package.json`, `pyproject.toml`, ...), map
   internal module boundaries with `grep`/`Glob`.
3. **Technical debt signals**: TODO/FIXME density, test coverage presence, dead code candidates,
   outdated dependency versions.
4. **Output**: a written report — structure summary, dependency map, top debt items, and (only if
   asked) an integration recommendation. Do not fabricate metrics you have not actually measured.

Use the `Explore` or `general-purpose` agent for the broad file-system sweep if the repo is large;
keep the synthesis and recommendations in your own final report.

---

## GAP ANALYSIS (absorbed `analyze-gaps`)

```bash
/analyze gaps documentation [app-name|critical|quick] [--dry-run]
/analyze gaps testing [module-name]
/analyze gaps registry
/analyze gaps infrastructure
```

Scopes and what they check:

| Scope | Check |
|-------|-------|
| `documentation` | Apps under `apps/*/` missing `CLAUDE.md` or `README.md` — cross-check with `mix readme.audit` |
| `testing` | Modules with low/no test coverage — cross-check with `mix coverage.enforce` or `mix test --cover` output |
| `registry` | AIAD agent/command registries out of sync with `.claude/agents/`, `.claude/skills/` on disk |
| `infrastructure` | CI/CD config drift — compare `.gitlab-ci.yml` / `.github/workflows/` against what `mix check.ci` actually runs |

Each finding becomes a candidate GitLab issue. Per the GITL doctrine (mandatory issue linking),
create issues through the same path `/commit` uses:

```bash
just gitl-create-issue -t "type(scope): clear specific statement of the problem"
```

Pass `--dry-run` to list findings without creating issues — do this first and let the user confirm
before syncing to GitLab. Do not batch-create issues from templated/generic titles; each one needs
a specific, evidence-backed title (see the anti-pattern note in `/commit`'s GitLab-issue step).

## Rules

- Every finding in a report must be backed by a command you actually ran in this session — no
  invented file counts or coverage percentages.
- Gap analysis creates issues only after the user confirms the dry-run output, never silently.
