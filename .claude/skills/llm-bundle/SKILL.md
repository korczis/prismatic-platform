---
name: llm-bundle
description: Build the largest useful zip of the whole repository (source, configs, docs, tooling, .claude/.aiad) for upload to ChatGPT, Claude Projects or any external LLM — capped at 512 MB, binaries/secrets/build artifacts excluded. Use when the user asks to "pack the project for ChatGPT", "zip everything for an LLM", "export the repo for analysis" or similar.
---

# /llm-bundle — Whole-repository LLM upload bundle

**Command**: `/llm-bundle [--output-dir PATH] [--dry-run] [--allow-dirty] [--exclude REGEX]`
**Backing tool**: `scripts/pack-sources.sh --profile llm-max` (`just pack-llm-max`)
**Category**: DX / AI integration **Priority**: normal

## What it produces

One zip archive (default name `prismatic-platform-llm-max-<timestamp>.zip` in the repo root, or
the snapshot directory in `--snapshot` mode) containing every *text* file git knows about:

| Included | Excluded |
|----------|----------|
| Elixir/Phoenix sources (`apps/`, `lib/`, `test/`, `priv/*.ex*`, `.heex`) | `_build/`, `deps/`, `node_modules/`, `tmp/`, `.git/`, anything in `.gitignore` |
| Configs: `config/`, `mix.exs`, `mix.lock`, `justfile`, `.formatter.exs`, `.credo.exs`, CI YAML, Docker, `fly.toml` | Binaries & media: png/jpg/gif/webp/ico, fonts, pdf/pptx/docx, video/audio, archives |
| Tooling: `scripts/`, `.githooks/`, Playwright/E2E suites | GeoIP `.mmdb`, `.beam`, `.dets`, sqlite, `.so`/`.dylib` |
| Docs: `docs/`, README/CHANGELOG, ADRs, `obsidian/` vault, `sites/` content | Bulk reference data: `data/reference/`, `data/geonames/` |
| AI infra: `.claude/` (agents, skills, session-context), `.aiad/`, `AGENTS.md`, `CLAUDE.md` | Submodules: `garden/`, `ai_drift_standalone/` |
| | Real `.env*`, `.env.*.template`, `.env.*.example`, `.envrc`, `*.pem`, `*.key`, `credentials.json`, ssh keys |
| Untracked files not matched by `.gitignore` (work in progress) | Files > 10 MB (`--max-file-mb` to change) |

Plus a derived **`_meta/` layer** and root **`AI_README.md`** (git history is included as
text, not as a git bundle — a model can read a log, not a packfile):

| `_meta/git/` | `_meta/repo/` |
|--------------|---------------|
| `HEAD.txt` — commit, branch, remotes, dirty state, submodules | `archive-file-list.txt`, `files-by-dir.tsv` |
| `commits-stat.log` — full history with per-file stats (cap 96 MB) | `loc-by-extension.tsv`, `loc-by-app.tsv` |
| `commits-oneline.txt`, `merges-oneline.txt` | `apps.tsv` — version, description, README title per umbrella app |
| `recent-patches.diff` — last 400 non-merge commits, full diffs, text paths, ≤2 MB/commit, 96 MB total; oversize in `recent-patches.skipped.tsv` | `deps.tsv` — locked Hex/git deps |
| `worktree-diff.{stat,patch}` — uncommitted changes | `mix-tasks.txt`, `just-recipes.txt` |
| `authors.txt`, `tags.tsv`, `branches.tsv` | `routers.txt`, `otp-applications.txt`, `migrations.txt` |
| `churn-files.tsv`, `churn-dirs.tsv` — hot spots | `claude-agents.txt`, `claude-skills.txt`, `aiad-commands.txt`, `adrs.txt`, `readmes.txt` |
| `activity-by-month.tsv`, `activity-by-month-author.tsv` | `modules.tsv` — Elixir module → file map |
| `merge-bodies.txt` — full MR/PR descriptions (project narrative) | `behaviours.tsv` — GenServer/LiveView/Oban/@behaviour surface |
| `file-last-touched.tsv` — staleness map (path → last commit) | `routes.tsv` — Phoenix routes (verb, path, plug); `umbrella-dep-graph.tsv`; `todo-inventory.tsv` |

Tunables: `LLM_META_LOG_COMMITS` (0 = all), `LLM_META_PATCH_COMMITS` (400),
`LLM_META_PATCH_CAP_MB` (96), `LLM_META_PATCH_PER_COMMIT_MB` (2), `LLM_META_LOG_CAP_MB` (96); `--no-llm-meta` skips the layer.

Profile `llm-max` = **sweep mode** (`git ls-files -co --exclude-standard`) + all content toggles ON
(tests, docs, AIAD, Claude context, session-context, infra, lockfiles, generated, static, reports),
git bundle OFF, format `zip`, 512 MB warning threshold (`MAX_ARCHIVE_MB`; script exits 0 if exceeded, manifest warns).

Measured values drift with the codebase. Run `./scripts/pack-sources.sh --profile llm-max --dry-run --json` to get current file count, size, and token estimates.

## Procedure

1. **Preview first** — never build blind:
   ```bash
   ./scripts/pack-sources.sh --profile llm-max --dry-run
   ```
   Check `Selected N files`, estimated compressed size, `Top 10 EXCLUDED large files` and the
   `top_largest_included` list. Anything surprising in the largest-included list (scratch JSON
   dumps, event logs) is a candidate for `--exclude`.
2. **Build**:
   ```bash
   just pack-llm-max                                    # clean tree
   ./scripts/pack-sources.sh --profile llm-max --allow-dirty   # include uncommitted work
   ./scripts/pack-sources.sh --profile llm-max --snapshot      # + AI_README / UPLOAD_INSTRUCTIONS / manifest
   ```
   The script refuses a dirty tree by default (see `docs/ops/archive-profiles.md` §Dirty-tree
   policy). Use `--allow-dirty` deliberately when the user wants in-progress changes included —
   that is usually the case for "pack what I have now".
3. **Verify** the archive before handing it over:
   ```bash
   ./scripts/pack-sources.sh --verify <archive.zip>
   unzip -l <archive.zip> | tail -1            # member count + uncompressed bytes
   unzip -l <archive.zip> | grep -E '\.env($|\.[^.]*$)' | grep -vE 'template|example'   # must be empty
   ```
4. **Spot-check `_meta/`**: `unzip -p <zip> AI_README.md | head -40`, and
   `unzip -l <zip> | grep _meta/` — `commits-stat.log` and `recent-patches.diff` should be
   present and non-trivial (tens of MB uncompressed).
5. **Report** to the user: absolute path, zip size, member count, uncompressed size, what was
   excluded and why, and the one-liner to rebuild.

## Options passed through to `pack-sources.sh`

| Flag | Effect |
|------|--------|
| `--dry-run [--json]` | Preview only (dirty tree OK) |
| `--allow-dirty` | Include uncommitted/untracked work |
| `--exclude REGEX` | Drop extra paths (repeatable) |
| `--include REGEX` | Force-add tracked paths (repeatable) |
| `--max-file-mb N` | Per-file cap (default 10) |
| `--max-archive-mb N` | Archive cap (default 512 for this profile) |
| `--llm-meta` / `--no-llm-meta` | Force/skip the `_meta/` layer (on for llm-max; usable with any profile) |
| `--sweep` | Sweep selection with any profile |
| `--snapshot` | Write snapshot folder with UPLOAD_INSTRUCTIONS, summary.json |
| `--name TAG` | Label the snapshot directory (not the archive filename; archive name is determined by profile + timestamp) |
| `--verify PATH` | Verify an existing archive |

## When NOT to use this profile

- Reviewer needs a compile-and-run snapshot → `--profile core` (smallest).
- Claude Code project hand-off → `--profile claude`.
- Lean ChatGPT upload without `.claude/`/`.aiad`/session history → `--profile chatgpt`.
- Incident forensics with git history and vendor code → `--profile forensic`.
- Only changes since a ref → `just pack-since <ref>`.

Full profile matrix: `docs/ops/archive-profiles.md`.

## Guarantees

The `llm-max` profile guarantees:
- Format is zip
- Reports/generated/lockfiles enabled
- File count strictly greater than `--profile full`
- No `.png/.mmdb/.pdf/.jpg` members
- Secrets are blocked by the `secret` category in `awk_categorize_function` regardless of profile

Test suite: `scripts/test-pack-sources.sh` (run manually; not automatic in CI, hooks, mix aliases or justfile).

## Relationship to other skills

- `/chatgpt-pack` — legacy spec for the ChatGPT-specific lean profile and incremental modes.
- `/intel-export` — curated intelligence packages (agents/reports/OSINT), not a source snapshot.
- `/chatgpt-sync` — generates PROJECT_STATUS.md and drives the upload workflow.

`/llm-bundle` is the answer to "give an external model the whole picture"; the others are answers
to narrower questions.
