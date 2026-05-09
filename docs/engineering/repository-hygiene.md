# Repository Hygiene Policy

> 🇨🇿 **Účel**: Tato politika definuje, **co patří do repository, co tam nepatří, a jak zabránit sedimentární akumulaci AI-generovaných artefaktů**. Vzniklo jako výstup mise `/archer-supreme — Repository Hygiene Eradication` (2026-05-09), která odstranila 24 GB+ junk a 137 nedopatřením-trackovaných souborů. Pilíř HYGIENE (#18) tuto politiku vynucuje.

**Status**: Active enforcement (advisory in CI, blocking when `--strict`)
**Owner**: platform-ops
**Last updated**: 2026-05-09

---

## TL;DR — what belongs in the repository

A file may be committed if **all** of the following hold:

1. It is **source-of-truth** (handwritten code, configuration, canonical docs, ADRs) **OR** explicitly required vendored input.
2. It is **referenced** somewhere — by code, tests, CI, deployment, or canonical documentation.
3. It is **stable** — not regenerated on every build/test/run.
4. It is **portable** — does not contain machine-local paths, PIDs, timestamps, secrets.
5. It does **not duplicate** content that already exists elsewhere (or has a clear consolidation plan).

If ANY of these fails → **do not commit**.

---

## Banned categories (NEVER commit)

### 1. Temporary / backup / intermediate files

Patterns: `*.tmp`, `*.temp`, `*.bak`, `*.backup`, `*.old`, `*.orig`, `*.rej`, `*.clean`, `*.count`, `*.pid`, `*.dump`, `*.log`, `*~`, `*.swp`, `*.swo`

**Why banned**: Editor backups, OS swap files, stale fix-it-later cruft. Crash dumps and PID files are runtime ephemera that change every execution.

**Special files** (banned by name): `erl_crash.dump`, `server.pid`, `tree.txt`, `tree.txt.zip`, `Dockerfile.new`, `justfile.backup`, `.trinity-hooks.log`.

### 2. Generated reports / summaries / audits at repo root

Patterns: `*_REPORT.md`, `*_SUMMARY.md`, `*_COMPLETE.md`, `*_PLAN.md`, `*_AUDIT.md`, `*_ANALYSIS.md`, `*_VALIDATION.md`, `*_ROADMAP.md`, `*_STATUS.md`, `*_IMPLEMENTATION.md`, `*_MIGRATION.md`, `*_FIX.md`, `*_ELIMINATED.md`, `*_REVOLUTION.md`, `*_TRANSCENDENCE.md`, `OPERATION_*_COMPLETE.md`, `MISSION_COMPLETE.md`

**Why banned**: AI-generated narrative-closure documents that describe past work without serving ongoing purpose. They confuse humans, mislead future AI agents, and rot quickly.

**Where to put them instead**:
- **Historical-but-useful**: `docs/reports/archive/YYYY-MM-DD/REPORT_NAME.md` (with one-line summary in commit message).
- **Pure narrative closure**: nowhere — write it in the commit message body, not a file.
- **Architecture decisions**: `docs/adr/NNN-title.md` (use `/adr` skill).

### 3. Generated machine outputs

Categories: coverage reports, test artifacts, ExDoc HTML, rendered static pages, navigation/perf reports, mission outputs, AI context dumps.

**Why banned**: Regenerable from source. Committing them wastes git history, blows up clone size, and creates merge conflicts on every test run.

**Already gitignored zones**: `_build/`, `deps/`, `doc/`, `cover/`, `coverage/`, `test-artifacts/`, `tmp/`, `node_modules/`, `.elixir_ls/`.

### 4. AIAD / mission session ephemera

Directories: `.archer/`, `.evolve/`, `.enforcement/`, `.debug-reports/`, `.deploy-checkpoints/`, `.wave2_pending/`, `.qdp-session-*/`, `_handoff/`, `EMERGENCY_BACKUP_SYSTEM/`, `ARCHER-SUPREME-MISSION-ARCHIVE/`, `prismatic_context_package/`, `cer_reports/`, `reports/`, `artifacts/`.

**Why banned**: Per-session state from AI agent runs. They duplicate `tmp/garbage-audit/`-class output but live at root, becoming impossible to distinguish from canonical content.

**Exception path**: Genuinely useful mission summaries → `docs/reports/archive/YYYY-MM-DD/`, NOT a hidden top-level dir.

### 5. AIAD backup directories

Patterns: `.aiad-backup-*/`, `.aiad.backup-*/`

**Why banned**: Snapshot copies of `.aiad/` made before structural changes. The actual `.aiad/` tree IS already version-controlled — that IS the snapshot mechanism. Duplicate backups are pure cruft.

**Resolution**: If you need to revert `.aiad/` state, use `git checkout <sha> -- .aiad/`.

### 6. Archive snapshots / tarballs at repo root

Patterns: `prismatic-all-*.zip`, `prismatic-src-*.zip`, `prismatic-platform-*.{zip,tar,tar.gz}`, `tree.txt.zip`

**Why banned**: Built artifacts of the `pack-*` recipes. Ship to release server / CI artifacts, never commit.

### 7. Duplicated vendor bundles

Multiple copies of `mermaid`, `p5`, `three`, `daisyui`, `prism`, `chartjs`, `tailwind`, `flowbite`, `alpine`, `plotly` etc.

**Why banned**: Each duplicate adds 100s of KB to clone size. Plotly alone was found 8× in this repo (24 MB waste).

**Where they belong**: Single canonical location — `priv/static/vendor/<NAME>/<NAME>.min.js` (or `assets/vendor/<NAME>/`). Reference from per-page templates / asset manifests.

---

## Out-of-scope zones (this policy does NOT apply)

- `garden/` — git submodules of legacy reference projects (managed via `/garden-*` skills).
- `data/reference/` — git submodule.
- `_build/`, `deps/`, `.elixir_ls/`, `node_modules/` — gitignored build/dep zones.
- Per-submodule working trees — submodules manage their own hygiene.

---

## Repo-root file allowlist

Only the following file types/names belong at the **repository root**:

**Canonical docs** (12):
`README.md`, `CLAUDE.md`, `AGENTS.md`, `CHANGELOG.md`, `LICENSE.md`, `SECURITY.md`, `GLOSSARY.md`, `INTENT.md`, `FOCUS.md`, `CORE_LOCK.md`, `CURRENT_STATE.md`, `ADR-NNN-*.md`

**Build / config**:
`mix.exs`, `mix.lock`, `package.json`, `bun.lockb`, `pnpm-lock.yaml`, `.tool-versions`, `.formatter.exs`, `.credo.exs`, `.dialyzer_ignore.exs`, `.editorconfig`, `.gitignore`, `.gitattributes`, `.gitmodules`, `.gitmessage`, `.dockerignore`, `.envrc`, `.envrc.example`, `.shellcheckrc`, `.sobelow-conf`, `.releaserc.js`

**CI/CD**:
`.gitlab-ci.yml`, `bitbucket-pipelines.yml`, `Dockerfile`, `Makefile`, `justfile`

**Project metadata**:
`CODEOWNERS`, `.rules`, `.windsurfrules`

**Garbage audit**:
`.garbage-audit-allowlist.yml`

Everything else at root → **VIOLATION**.

---

## How to add a legitimate exception

If you genuinely need to commit a file matching a banned pattern:

1. **Question the need first**. 95% of "exceptions" are AI-generated reports that belong in commit messages, not files.

2. If still required, add an entry to `.garbage-audit-allowlist.yml`:

```yaml
docs/reports/archive/2026-05-09/HYGIENE_ERADICATION_REPORT.md:
  reason: "Mission report from /archer-supreme hygiene eradication, kept for forensic baseline"
  owner: "korczis"
  expires: "2027-05-09"
```

3. **`expires`** is mandatory. Per TEAM doctrine (#22), no permanent bypasses. On expiry, the audit re-flags it until renewed or deleted.

4. Do **NOT** add `--no-verify` or skip the audit hook. That's a TEAM doctrine violation.

---

## Enforcement

### Local

- `bash scripts/audit_garbage.sh` — report only
- `bash scripts/audit_garbage.sh --strict` — exit 1 on findings (suitable for hooks)
- `bash scripts/audit_garbage.sh --json` — machine-readable
- `bash scripts/audit_garbage.sh --verbose` — explain each finding

### Pre-commit (optional)

Add to `.githooks/pre-commit.d/55-hygiene-audit`:

```bash
#!/usr/bin/env bash
exec scripts/audit_garbage.sh --strict
```

### CI

Add a job that runs `bash scripts/audit_garbage.sh --strict --json` and uploads the JSON as artifact.

---

## Migration — when this policy is first deployed

If you're reading this because the policy just landed:

1. Run `bash scripts/audit_garbage.sh > tmp/garbage-audit/findings.txt`.
2. Triage findings into 4 buckets:
   - **DELETE_SAFE**: untracked + already-gitignored junk → `rm`
   - **DELETE_AFTER_REGEN**: e.g., `doc/` (regen via `mix docs`) → `rm -rf` then regen
   - **MOVE_TO_ARCHIVE**: historically useful → `mkdir -p docs/reports/archive/$(date +%Y-%m-%d)` then `git mv`
   - **ALLOWLIST**: genuinely required exceptions → entry in `.garbage-audit-allowlist.yml`
3. Open an MR with the cleanup. Use `/commit` skill (NEVER `--no-verify`).

---

## Why this exists

The `/archer-supreme` mission on 2026-05-09 inventoried:
- **2.0 GB** of temp/backup files
- **1.4 GB** of generated machine outputs (137 accidentally tracked)
- **31 MB** of duplicate vendor bundles
- **53** root-level markdown landfill files
- **65+** root markdowns total (only 12 canonical)

The single root cause: **AI agents create artifacts every session and never clean them up**. Without a forcing function (this policy + `audit_garbage.sh`), the same sediment accumulates within weeks.

This policy is the forcing function. Run it. Honour it. Don't bypass it.

---

## Related policies

- [.aiad/policies/hygiene-repository.policy.md](../../.aiad/policies/hygiene-repository.policy.md) — pillar HYGIENE doctrine
- [.aiad/policies/team-no-bypass-doctrine.policy.md](../../.aiad/policies/team-no-bypass-doctrine.policy.md) — pillar TEAM (no `--no-verify`, no permanent allowlists)
- [.aiad/policies/cdup-component-duplication-prevention.policy.md](../../.aiad/policies/cdup-component-duplication-prevention.policy.md) — pillar CDUP (component dedup, applies to vendor assets)
