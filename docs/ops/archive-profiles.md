# Archive Packaging Profiles — Operational Guide

**Version**: 2.0.0
**Last Updated**: 2026-05-09
**Generator**: `scripts/pack-sources.sh` (canonical, version 6.x — single source of truth)

> **History (2026-05-09)**: The historical `scripts/pack-sources-v3.sh` (deterministic packer) and `scripts/pack-sources-v5.sh` (DX/CI snapshot wrapper) have been **deleted**. All packing functionality lives in the single canonical `scripts/pack-sources.sh`. There are no compatibility shims.

---

## Purpose

`scripts/pack-sources.sh` produces deterministic source-tree archives for hand-off to AI assistants (Claude, ChatGPT, Gemini), external auditors, and incident reviewers. Each archive carries a JSON manifest recording exactly what was packed, why, what was *not* packed (with reason categorization), and the dirty-tree state at archive time.

`--snapshot` and `--ci` modes produce a snapshot folder containing the archive plus operational deliverables: INTENT.md, FOCUS.md, AI_README.md, SNAPSHOT_REPORT.md, UPLOAD_INSTRUCTIONS.md, summary.json (and optional CHANGELOG_SINCE.md / MANIFEST_DIFF.md / artifact bundle).

The default profile (no `--profile` flag) is **balanced LLM source snapshot** — actual code, tests, configs, and key docs, with `_build/`, `deps/`, `node_modules/`, minified vendor JS/CSS, lockfiles, generated reports (including `*_report.json` patterns like `phase1_report.json`), rendered static assets, and large data blobs all excluded by default. This is intentional: the historical "default = pack the whole attic" behavior produced 60+ MB / 26k-file / ~80M-token archives that were not LLM-usable.

---

## Profile catalog

13 profiles defined in `scripts/pack-sources.sh::apply_profile()`. Tests, vendor JS, lockfiles, generated reports, and rendered static assets are gated by explicit `--include-*` flags or by the profile.

| Profile | Source | Tests | Docs | AIAD | Claude ctx | Session | Infra | Vendor / Generated / Reports / Lockfiles | Git bundle | Use case |
|---------|--------|-------|------|------|-----------|---------|-------|------------------------------------------|------------|----------|
| `default` *(alias)* | ✓ | ✓ | ✓ | ✓ (registry) | ✓ (registry) | — | ✓ | — | — | Same as `balanced` |
| `balanced` *(no flag)* | ✓ | ✓ | ✓ | ✓ (registry) | ✓ (registry) | — | ✓ | — | — | LLM-usable snapshot for everyday hand-off |
| `core` | ✓ | ✓ | ✓ | — | — | — | — | — | — | Smallest reviewable snapshot — compile + test from scratch |
| `claude` | ✓ | ✓ | ✓ | ✓ (full) | ✓ (full) | — | ✓ | — | — | Claude Code project hand-off |
| `chatgpt` | ✓ | ✓ | ✓ | — | — | — | ✓ | — | — | ChatGPT upload (zip output, lean) |
| `bugfix` | ✓ | ✓ | ✓ | — | ✓ | — | ✓ | — | ✓ depth=50 | Bug repro context (recent git) |
| `infra` | — | — | — | — | — | — | ✓ | — | — | CI / Docker / scripts only (no Elixir source) |
| `product` | ✓ | — | ✓ | — | — | — | — | — | — | Product-facing source + docs (external review) |
| `dd` | ✓ | ✓ | ✓ | ✓ | ✓ | — | ✓ | static only | ✓ depth=500 | Due diligence (max transparency) |
| `promo` | ✓ web only | — | ✓ | — | — | — | ✓ | static only | — | Zola site iteration |
| `analyst` | ✓ | ✓ | ✓ | ✓ (full) | ✓ (full) | ✓ | ✓ | static + generated + reports | — | Broad analysis (everything except binaries / build / deps / node_modules) |
| `full` | ✓ | ✓ | ✓ | ✓ (full) | ✓ (full) | ✓ | ✓ | static + reports | — | Source-full minus build / deps / node_modules / binaries |
| `llm-max` | ✓ **sweep** | ✓ | ✓ | ✓ (full) | ✓ (full) | ✓ | ✓ | static + generated + reports + lockfiles | — (text `_meta/git/` instead) | Largest LLM-upload zip (≤512 MB): every git-known text file incl. untracked, minus binaries / bulk data / submodules / secrets, plus `_meta/` layer + `AI_README.md`. Skill `/llm-bundle`, recipe `just pack-llm-max` |
| `llm-max` | ✓ **sweep** | ✓ | ✓ | ✓ (full) | ✓ (full) | ✓ | ✓ | static + generated + reports + lockfiles | — | Largest LLM-upload zip (≤512 MB): every git-known text file incl. untracked, minus binaries / bulk data / submodules / secrets. Skill: `/llm-bundle`, recipe: `just pack-llm-max` |
| `forensic` | ✓ | ✓ | ✓ | ✓ (full) | ✓ (full) | ✓ | ✓ | vendor + static + generated + reports + large-data + lockfiles | ✓ depth=1000 | Offline incident review / external auditor |

`--include-vendor`, `--include-lockfiles`, `--include-generated`, `--include-static`, `--include-large-data`, `--include-reports` open individual gates without switching profile. Profiles set the default; explicit flags always win.

---

## Sweep mode (`--sweep`, implied by `llm-max`)

Every other profile starts from a curated allowlist of path patterns in
`select_all_relevant_files`. Sweep mode starts from `git ls-files -co --exclude-standard`
(tracked **and** untracked-but-not-ignored) and subtracts:

- binary/media/archive/font/database extensions (`SWEEP_BINARY_EXT_RE`),
- bulk trees `data/reference/`, `data/geonames/`, `garden/`, `ai_drift_standalone/`,
  `perimeter_standalone/priv/geoip/` (`SWEEP_BULK_DIR_RE`),
- `node_modules/`, `_build/`, `deps/`, `.elixir_ls/`, `test-results/`, `playwright-report/`, `.cache/`,
- everything the standard categorizer drops (secrets, junk, minified, vendor unless enabled),
- files over `--max-file-mb` measured with `stat` (the tracked-size filter cannot see untracked files).

Reference run 2026-08-26 on `main`: 53,995 files, 561 MB raw, ~170 MB zip, ~147M tokens.
Use `--allow-dirty` to keep in-progress work; `--dry-run --json` to inspect `top_largest_included`.

## Sweep mode (`--sweep`, implied by `llm-max`)

Every other profile starts from a curated allowlist of path patterns in
`select_all_relevant_files`. Sweep mode starts from `git ls-files -co --exclude-standard`
(tracked **and** untracked-but-not-ignored) and subtracts:

- binary/media/archive/font/database extensions (`SWEEP_BINARY_EXT_RE`),
- bulk trees `data/reference/`, `data/geonames/`, `garden/`, `ai_drift_standalone/`,
  `perimeter_standalone/priv/geoip/` (`SWEEP_BULK_DIR_RE`),
- `node_modules/`, `_build/`, `deps/`, `.elixir_ls/`, `test-results/`, `playwright-report/`, `.cache/`,
- everything the standard categorizer drops (secrets, junk, minified, vendor unless enabled),
- files over `--max-file-mb`, measured with `stat` (the tracked-size filter cannot see untracked files).

## LLM meta layer (`--llm-meta`, implied by `llm-max`)

A git bundle is useless to a model; derived text is not. `generate_llm_meta` writes `_meta/`
plus a root `AI_README.md` into the archive:

| Path | Content | Cap |
|------|---------|-----|
| `_meta/git/HEAD.txt` | commit, branch, remotes, dirty state, `git status`, submodules | — |
| `_meta/git/commits-stat.log` | full history with per-file `--stat` (`LLM_META_LOG_COMMITS=0` = all) | `LLM_META_LOG_CAP_MB` (96) |
| `_meta/git/commits-oneline.txt`, `merges-oneline.txt` | one line per commit / merge | — |
| `_meta/git/recent-patches.diff` (+ `.skipped.tsv`) | full diffs of last `LLM_META_PATCH_COMMITS` (400) non-merge commits, text paths, ≤ `LLM_META_PATCH_PER_COMMIT_MB` (2) each; oversize commits listed in the skipped table | `LLM_META_PATCH_CAP_MB` (96) |
| `_meta/git/merge-bodies.txt` | full merge-commit messages (MR/PR descriptions — project narrative) | 8 MB |
| `_meta/git/file-last-touched.tsv` | path → last commit date/sha/subject (staleness map) | — |
| `_meta/repo/modules.tsv`, `behaviours.tsv`, `routes.tsv`, `umbrella-dep-graph.tsv`, `todo-inventory.tsv` | Elixir module map, OTP/LiveView surface, Phoenix routes, umbrella dependency edges, TODO/FIXME markers | — |
| `_meta/git/worktree-diff.{stat,patch}` | uncommitted changes vs HEAD | 8 MB |
| `_meta/git/authors.txt`, `tags.tsv`, `branches.tsv` | contributors, refs with dates | — |
| `_meta/git/churn-files.tsv`, `churn-dirs.tsv` | change frequency hot spots | top 2000 / 400 |
| `_meta/git/activity-by-month*.tsv` | cadence overall and per author | — |
| `_meta/repo/archive-file-list.txt`, `files-by-dir.tsv`, `loc-by-extension.tsv`, `loc-by-app.tsv` | shape statistics | — |
| `_meta/repo/apps.tsv`, `deps.tsv` | umbrella apps (version/description/README title), locked deps | — |
| `_meta/repo/{mix-tasks,just-recipes,routers,otp-applications,migrations,claude-agents,claude-skills,aiad-commands,adrs,readmes}.txt` | entry-point inventories | — |
| `AI_README.md` | reading order, table of the above, conventions, exclusions, rebuild command | — |

Tunables are environment variables (`LLM_META_*`). Use `--no-llm-meta` to skip the layer.
Use `--allow-dirty` to keep in-progress work; `--dry-run --json` to inspect `top_largest_included`.

## Quick start

```bash
# Default (balanced LLM snapshot — code + tests + docs + key context).
# Real archive creation REQUIRES a clean working tree; pass --allow-dirty to override.
./scripts/pack-sources.sh --allow-dirty

# Smallest reviewable snapshot.
./scripts/pack-sources.sh --profile core --allow-dirty

# Audit-ready archive with deep git history.
./scripts/pack-sources.sh --profile forensic --allow-dirty

# Iteration on the Zola promo site.
./scripts/pack-sources.sh --profile promo --allow-dirty

# Hand-off to Claude (source + AIAD + docs + tests).
./scripts/pack-sources.sh --profile claude --allow-dirty

# Largest possible LLM upload (ChatGPT / Claude Projects), includes uncommitted work.
./scripts/pack-sources.sh --profile llm-max --allow-dirty

# Largest possible LLM upload (ChatGPT / Claude Projects) incl. uncommitted work + _meta/ layer.
./scripts/pack-sources.sh --profile llm-max --allow-dirty

# Verify an existing archive.
./scripts/pack-sources.sh --verify path/to/archive.tar.gz

# Dry-run with JSON summary (no archive created, dirty tree is fine).
./scripts/pack-sources.sh --profile core --dry-run --json | jq .

# Snapshot folder (INTENT/FOCUS/AI_README/SNAPSHOT_REPORT/UPLOAD_INSTRUCTIONS/summary.json + archive).
./scripts/pack-sources.sh --snapshot --name handoff --allow-dirty

# CI artifact bundle (snapshot + tarred bundle, requires clean tree or --allow-dirty).
./scripts/pack-sources.sh --ci --since origin/main --allow-dirty
```

---

## Dirty-tree policy

Real archive creation **fails** on a dirty working tree by default (mission v6 requirement: `Default behavior: If git working tree is dirty, fail`). The intent is reproducibility: archives shipped to auditors / LLMs / external systems should reflect a known commit, not a developer's mid-edit state.

Override with `--allow-dirty`. When this is used:
- The script emits a console warning before creating the archive.
- The manifest records `git.dirty: true`, `git.dirty_changed_count`, `git.dirty_untracked_count`, `git.dirty_porcelain` (full porcelain snapshot), `options.allow_dirty: true`, and a top-level `warnings` array entry.
- `--verify ARCHIVE` echoes a warning when reading a manifest with `dirty=true`.

`--dry-run`, `--estimate`, and `--verify` never check dirty state — they're read-only and informational.

---

## Manifest fields

Each archive ships with a JSON manifest at `<archive>.manifest.json`. Key fields (v6):

```json
{
  "version": "6.0.0",
  "generator": "pack-sources",
  "created": "2026-05-09T17:55:00Z",
  "platform": "prismatic-platform",
  "archive": {
    "name": "prismatic-platform-core-20260509-175500.tar.gz",
    "format": "tar.gz",
    "size_bytes": 12345678,
    "uncompressed_bytes": 45678901,
    "compression_ratio": "27.0%",
    "file_count": 1234,
    "regular_file_count": 1232,
    "symlink_count": 1,
    "directory_count": 1,
    "member_count": 1234,
    "checksum_sha256": "abc123..."
  },
  "git": {
    "branch": "main",
    "commit_short": "...",
    "commit_full": "...",
    "commit_time": "...",
    "dirty": false,
    "dirty_changed_count": 0,
    "dirty_untracked_count": 0,
    "dirty_porcelain": "",
    "bundle_included": false,
    "bundle_depth": 100
  },
  "options": {
    "profile": "core",
    "include_tests": true,
    "include_vendor": false,
    "include_lockfiles": false,
    "max_file_mb": 10,
    "excluded_threshold_bytes": 65536,
    "allow_dirty": false,
    "...": "..."
  },
  "breakdown": {
    "by_extension": { ".ex": 800, ".exs": 200, ".md": 150, ... },
    "by_directory": { "apps": 1100, "config": 8, "docs": 60, ... },
    "by_app": { "prismatic_web": 350, "prismatic_core": 280, ... },
    "top_largest_files": [{ "path": "...", "size_bytes": 1234567 }, ...],
    "excluded_large_candidates": [
      { "path": "sites/promo/scripts/phase1_report.json", "size_bytes": 213080, "reason": "report" },
      { "path": "deps/some-package/lib/foo.ex",          "size_bytes": 132456, "reason": "build" },
      { "path": "apps/web/assets/vendor/plotly.min.js",  "size_bytes": 4500000, "reason": "minified" },
      ...
    ],
    "exclusion_reason_counts": {
      "build": 12345, "vendor": 67, "minified": 24, "report": 8, "lockfile": 5, "static": 32, ...
    },
    "large_duplicates": [
      { "sha": "...", "size_bytes": 222050, "paths": ["LICENSE", "LICENSE.md"] }
    ]
  },
  "analysis": {
    "estimated_tokens": 11419725,
    "pack_duration_seconds": 3
  },
  "reproducibility": {
    "deterministic_tar": true,
    "normalized_ownership": true,
    "normalized_timestamps": true,
    "sorted_file_list": true,
    "copyfile_disabled": true
  },
  "tools": { "pigz": true, "zstd": true, "pzstd": true, "gtar": true, "cpu_cores": 16 },
  "warnings": []
}
```

The manifest is the **canonical record of what was packed**. When debugging "why is this archive 63 MB instead of 30," read `breakdown.top_largest_files`, `breakdown.excluded_large_candidates`, and `breakdown.exclusion_reason_counts`.

`excluded_large_candidates` lists every file in the git tree (a) larger than the configurable threshold (default 64 KB, see `--excluded-threshold-bytes`) and (b) NOT in the included list, tagged with the reason category that caused the exclusion. This is mandatory telemetry — empty `excluded_large_candidates` is only acceptable in tiny repos where no excluded candidates exceed 64 KB (which never happens in this monorepo).

`large_duplicates` lists files >64 KB that share a git SHA, useful for detecting LICENSE/LICENSE.md style duplications. The packer never silently drops duplicates; it just reports them.

---

## Snapshot mode (DX/CI)

`--snapshot` and `--ci` produce a folder under `.pack/snapshot-YYYYMMDD-HHMMSS[-tag]/` containing:

- `prismatic-platform-*.tar.gz` (and `.manifest.json`)
- `INTENT.md` — purpose statement (override with `--intent "..."`)
- `FOCUS.md` — primary focus paths (override with `--focus apps/,scripts/`)
- `AI_README.md` — guidance for the receiving AI
- `SNAPSHOT_REPORT.md` — timestamp / repo / branch / commit / dirty / archive size + sha
- `UPLOAD_INSTRUCTIONS.md` — file list + first message to send to the AI
- `CHANGELOG_SINCE.md` — only when `--since REF` is provided
- `MANIFEST_DIFF.md` — only when `--prev-manifest PATH` is provided
- `summary.json` — machine-readable snapshot summary

`--ci` additionally:
- Forces `--snapshot`
- Sets non-interactive mode
- Requires a clean tree unless `--allow-dirty`
- Creates `<outdir>/snapshot-<label>.tar.gz` artifact bundle (override with `--no-artifact-bundle`)
- Writes `$GITHUB_STEP_SUMMARY` when running in GitHub Actions

---

## Verification

`./scripts/pack-sources.sh --verify ARCHIVE` performs a full audit:

- Archive integrity (tar.gz / tar.zst / zip).
- Checksum matches manifest's `archive.checksum_sha256`.
- No forbidden hard-exclude paths leaked (`_build/`, `deps/`, `node_modules/`).
- No compiled binary outputs (`.beam`, `.so`, `.dylib`, `.a`, `.o`, `.ez`, `.plt`, `.class`, `.jar`, `.exe`, `.dll`, `.wasm`).
- No archive/database files inside the archive (warning).
- No macOS resource forks (`._*`).
- No minified vendor files unless manifest's `include_vendor=true` or profile is forensic/analyst/full.
- No duplicate paths in archive.
- Critical files present (`CLAUDE.md`, `mix.exs`, `README.md`) — except for `infra` profile.
- Manifest `file_count` and `member_count` match the actual archive listing.
- Warning emitted when manifest records `git.dirty=true`.

---

## Failure scenarios

### "Working tree is dirty" error

The new default fails real archive creation on dirty trees. Fix:
1. Commit/stash your changes, OR
2. Pass `--allow-dirty` (manifest will record dirty=true with porcelain snapshot).

### Archive too large

**Diagnosis:** `./scripts/pack-sources.sh --profile <X> --dry-run --json | jq '.top_largest_included, .top_excluded_large'`

**Resolution:** switch to a tighter profile (`core` instead of `full`), pass `--max-file-mb 5`, or add per-path exclusion (`--exclude '^apps/<heavy-app>/'`).

### Archive too small / missing files

**Cause:** profile excluded something you needed.

**Resolution:** re-run with the right profile (`forensic` for audit, `full` for general snapshot) or open a relevant `--include-*` gate.

### Manifest says `"profile": null` but I passed `--profile`

**Diagnosis:** check stderr for the `Profile:` line in the configuration banner. Absent → profile dispatch was skipped (typo will fail loudly with `Unknown profile`).

### `excluded_large_candidates` is empty

**Cause:** repo has no files >64 KB outside the included list (extremely unlikely in this monorepo). More likely cause: `--excluded-threshold-bytes` was raised, or telemetry computation failed silently.

**Diagnosis:** raise `--excluded-threshold-bytes` to a tiny number; re-run; confirm output. Or `git ls-tree -r -l HEAD | awk '$4 > 65536 {print $4, $5}' | head` to see what the script *should* be counting.

---

## CI integration

```
.github/workflows/                   → see project workflows for archive jobs
.gitlab-ci/chatgpt-sync.yml          → uses scripts/pack-sources.sh --profile {chatgpt,full,core}
scripts/pack-sources.sh              → canonical packer (v6, this doc)
scripts/test-pack-sources.sh         → integration tests (~40 cases)
scripts/tests/unit/pack-sources_test.sh → unit tests via scripts/lib/test-framework.sh
scripts/pack-sources-completion.bash → bash/zsh completion for the v6 surface
justfile                             → pack-* recipes invoking the canonical script
```

For automated nightly snapshots, prefer:

```bash
./scripts/pack-sources.sh --ci --profile core --since origin/main --allow-dirty
```

This produces a snapshot folder + artifact bundle suitable for upload as a CI artifact.

---

## Avoiding hidden regressions

1. **Always run `--dry-run --json` before the real pack** when changing the profile definition — confirms file count + size budget + exclusion telemetry.
2. **Diff manifests** between two consecutive runs (`./scripts/pack-sources.sh --diff-manifest old.json` or `jq '.breakdown.by_app' a.json b.json | diff`).
3. **Don't grow `forensic` with new flags** — it's already "everything"; if you find yourself needing more, add a new profile.
4. **Profile definitions are version-controlled** — changes need PR review.
5. **Re-run tests after profile changes**: `scripts/test-pack-sources.sh` and `scripts/tests/unit/pack-sources_test.sh`.

---

## Updating profiles safely

If you need to change a profile (e.g., `claude` no longer needs AIAD):

1. Open PR with the change in `scripts/pack-sources.sh::apply_profile()`.
2. Update this doc's profile catalog table.
3. Note in PR description: "BREAKING for downstream consumers expecting old `claude` shape" or "Additive — old shape preserved".
4. **Tag the change** in commit message: `feat(pack): claude profile drop AIAD (X% size reduction)`.
5. Re-run `scripts/test-pack-sources.sh` and `scripts/tests/unit/pack-sources_test.sh`.

---

## See also

- [`scripts/pack-sources.sh`](../../scripts/pack-sources.sh) — canonical packer (v6)
- [`scripts/test-pack-sources.sh`](../../scripts/test-pack-sources.sh) — integration tests
- [`scripts/tests/unit/pack-sources_test.sh`](../../scripts/tests/unit/pack-sources_test.sh) — unit tests
- [`docs/ops/promo-validation.md`](./promo-validation.md) — Promo content validation runbook
- [`docs/quality/ratchets.md`](../quality/ratchets.md) — Quality enforcement runbook
