# Archive Packaging Profiles — Operational Guide

**Version**: 1.0.0
**Last Updated**: 2026-05-03
**Generator**: `scripts/pack-sources-v3.sh` (semantic version 4.0.0)
**Wrapper**: `scripts/pack-sources-v5.sh` (DX/CI snapshot wrapper)

---

## Purpose

`scripts/pack-sources-v3.sh` produces deterministic source-tree archives for hand-off to AI assistants (Claude, ChatGPT, Gemini), external auditors, and incident reviewers. Each archive carries a manifest recording exactly what was packed and why.

Profiles are pre-set flag combinations. They make the manifest auditable — instead of "I packed everything and added 4 flags," the archive records "I packed the `forensic` profile" and the profile definition is in version control next to the script.

---

## Profile catalog

11 profiles defined in `scripts/pack-sources-v3.sh:255-401`. The 4 marked NEW were added 2026-05-03 to address the Mission spec's core/full/forensic gap.

| Profile | Source | Tests | Docs | AIAD | Claude ctx | Session | Infra | Git | Use case |
|---------|--------|-------|------|------|-----------|---------|-------|-----|----------|
| `core` *(NEW)* | ✓ | ✓ | ✓ | — | — | — | — | — | Smallest reviewable snapshot — compile + test from scratch |
| `full` *(NEW)* | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — | Everything except git history (today's default behavior) |
| `forensic` *(NEW)* | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ depth=1000 | Offline incident review / external auditor |
| `claude` | ✓ | — | ✓ | ✓ | inherit | — | — | — | Claude Code context (no tests) |
| `chatgpt` | ✓ | — | — | — | — | — | — | — | ChatGPT upload (zip, minimal) |
| `infra` | — | — | — | — | — | — | ✓ | — | CI/Docker/scripts only (no Elixir source) |
| `bugfix` | ✓ | ✓ | — | — | — | — | — | ✓ depth=50 | Bug repro context (recent git) |
| `analyst` | ✓ | ✓ | ✓ | ✓ | inherit | ✓ | ✓ | — | Same as `full` semantically (legacy alias) |
| `product` | ✓ | — | ✓ | — | — | — | — | — | Source + docs + README (external review) |
| `dd` | ✓ | ✓ | ✓ | ✓ | inherit | — | ✓ | ✓ depth=500 | Due diligence (max transparency) |
| `promo` | ✓ web only | — | — | — | — | — | ✓ | — | Zola site iteration (sites/promo + priv/content + templates + deploy scripts) |

---

## Quick start

```bash
# Default behavior (no profile = same as `full` semantically)
./scripts/pack-sources-v3.sh

# Smallest reviewable snapshot
./scripts/pack-sources-v3.sh --profile core

# Audit-ready archive with deep git history
./scripts/pack-sources-v3.sh --profile forensic

# Iteration on Zola promo site
./scripts/pack-sources-v3.sh --profile promo

# Hand-off to Claude (source + AIAD + docs, no tests)
./scripts/pack-sources-v3.sh --profile claude

# Verify an existing archive
./scripts/pack-sources-v3.sh --verify path/to/archive.tar.gz

# Dry-run with JSON summary (no archive created)
./scripts/pack-sources-v3.sh --profile core --dry-run --json
```

---

## Choosing a profile

### "I just need to send this to someone for review"

→ `core` if the reviewer will compile/test, or `product` if they only read docs.

### "I'm sharing context with Claude Code"

→ `claude` (~50 MB). The wrapper `scripts/pack-sources-v5.sh` defaults to a Claude-optimized snapshot.

### "I'm sharing context with ChatGPT (zip required)"

→ `chatgpt`. Smaller, lossy on AIAD policy detail but fits free-tier upload limits.

### "Auditor wants everything + git log"

→ `forensic`. Expect 2-3× of `full` size. Includes 1000-commit deep git history.

### "I'm fixing a bug, need recent context"

→ `bugfix`. Source + tests + last 50 commits.

### "I'm iterating on the promo site"

→ `promo`. Skips Elixir tests + general docs; includes only what affects the deployed Zola site.

### "I just want a snapshot for my own backup"

→ `full` (no profile) or `dd` if you also want git history.

---

## Manifest fields

Each archive ships with a manifest (`<archive>.manifest.json` for v4 format; inline `.pack-manifest.txt` for v3). Key fields:

```json
{
  "archive": {
    "name": "prismatic-platform-20260503-070741.tar.gz",
    "format": "tar.gz",
    "size_bytes": 66887680,
    "size_human": "63.8 MB",
    "uncompressed_bytes": 310148800,
    "uncompressed_human": "295.7 MB",
    "compression_ratio": "4.6:1",
    "file_count": 26582,
    "checksum_sha256": "abc123..."
  },
  "git": {
    "branch": "main",
    "commit_short": "7500171288",
    "commit_full": "7500171288f8a74dc840c9dc482813accd04a8cc",
    "commit_time": "2026-05-03T07:00:41Z",
    "bundle_included": false
  },
  "options": {
    "profile": "full",
    "include_tests": true,
    "include_docs": true,
    "include_aiad": true,
    "include_claude_context": true,
    "include_session": true,
    "include_infra": true
  },
  "breakdown": {
    "by_extension": [...top 20...],
    "by_directory": [...top 20...],
    "by_app": [...top 30...],
    "top_largest_files": [
      {"path": "...", "size_bytes": 12345678}
    ]
  },
  "analysis": {
    "estimated_tokens": 1234567,
    "pack_duration_seconds": 45
  },
  "reproducibility": {
    "deterministic_tar": true,
    "normalized_ownership": true,
    "normalized_timestamps": true,
    "sorted_file_list": true
  }
}
```

The manifest is the **canonical record of what was packed**. When debugging "why is this archive 63 MB instead of 30," read the manifest's `breakdown.top_largest_files` first.

---

## Backward compatibility

The default behavior (`./scripts/pack-sources-v3.sh` with no flags) is **unchanged** from prior versions — equivalent to the new `full` profile. The 4 new profiles (`core`, `full`, `forensic`, `promo` — promo was added in commit `0c913ea4ea` 2026-05-03 05:09) are additive. Existing scripts and CI invocations that don't pass `--profile` continue to work identically.

If you want the new behavior **explicitly** for documentation/auditability, switch to `--profile full`. The output is the same; the manifest just records `"profile": "full"` instead of leaving it blank.

---

## Failure scenarios

### Archive too large

```
$ ls -lh prismatic-platform-*.tar.gz
-rw-r--r--  1 user  staff  295M  May 3 07:00 prismatic-platform-20260503-070741.tar.gz
```

**Cause:** profile pulled in static assets (sites/promo/static/), generated content (apps/*/priv/content/), or vendor tree (deps/, node_modules/).

**Diagnosis:** `./scripts/pack-sources-v3.sh --profile <X> --dry-run --json | jq '.breakdown.top_largest_files'`

**Resolution:** switch to a tighter profile (`core` instead of `full`), or add per-app exclusion (`--exclude apps/<heavy-app>`).

### Archive too small / missing files

**Cause:** profile excluded something you needed (e.g. used `core` for an audit that needs git history).

**Resolution:** re-run with the right profile (`forensic` for audit, `full` for general snapshot).

### Manifest says `"profile": null` but I passed `--profile`

**Cause:** profile applied successfully but `apply_profile()` runs BEFORE manifest generation; profile name is stored in `OPTIONS_PROFILE` env var. If null, the profile flag may have been a typo.

**Diagnosis:** check stderr for `Applied profile: <name>` log line. Absent → profile dispatch was skipped.

### Different size between two `--profile core` runs

**Cause:** content tree changed (new content, deleted content) between runs. The packer is deterministic given the same input — manifest commit fields will differ.

**Diagnosis:** compare `git.commit_short` between manifests; diff the breakdowns.

---

## CI integration points

```
.github/workflows/                  → no archive job today (manual hand-off)
scripts/pack-sources-v5.sh          → DX wrapper for snapshot creation (creates .pack/snapshot-* dir)
scripts/pack-sources.sh             → v3.0 default packer (still in tree, simpler)
scripts/pack-sources-v3.sh          → v4.0 with profiles (this doc)
```

Archive generation today is **operator-driven** (no automated nightly snapshot). For CI-integration, a future GitHub Actions workflow could:
1. Run on weekly schedule + `workflow_dispatch`.
2. Invoke `pack-sources-v3.sh --profile forensic --dry-run --json` to size-budget.
3. Skip if delta from last run < 5%; otherwise produce + upload artifact.

---

## Avoiding hidden regressions

1. **Always run `--dry-run --json` before the real pack** when changing the profile definition — confirms file count + size budget.
2. **Diff manifests** between two consecutive runs (`jq '.breakdown.by_app' < manifest1.json > /tmp/a; jq '.breakdown.by_app' < manifest2.json > /tmp/b; diff /tmp/a /tmp/b`).
3. **Don't grow `forensic` with new flags** — it's already "everything"; if you find yourself needing more, add a new profile.
4. **Profile definitions are version-controlled** — changes need PR review. The fact that `forensic` includes git depth=1000 is a documented decision.

---

## Updating profiles safely

If you need to change a profile (e.g., `claude` no longer needs AIAD):

1. Open PR with the profile change in `scripts/pack-sources-v3.sh:255-401`.
2. Update this doc's profile catalog table.
3. Note in PR description: "BREAKING for downstream consumers expecting old `claude` shape" or "Additive — old shape preserved".
4. **Tag the change** in commit message: `feat(pack): claude profile drop AIAD (X% size reduction)`.

---

## See also

- [`scripts/pack-sources-v3.sh`](../../scripts/pack-sources-v3.sh) — Generator, profile dispatch at lines 255-401
- [`scripts/pack-sources-v5.sh`](../../scripts/pack-sources-v5.sh) — DX wrapper for snapshot directories
- [`docs/ops/promo-validation.md`](./promo-validation.md) — Promo content validation runbook
- [`docs/quality/ratchets.md`](../quality/ratchets.md) — Quality enforcement runbook
