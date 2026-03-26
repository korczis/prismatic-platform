# Platform Discrepancy Audit - 2026-03-26

## Authority: ARCHER SUPREME COSMIC CLEARANCE
## Method: Filesystem-verified counts, cross-file comparison

## Summary

**22 cross-file discrepancies** identified across 5 key documentation files.
Existing `mix prismatic.stats.validate` task has a bug counting README.md as a hook script.
Doctrine pillar count ranges from 15 to 18 across files (should be 18 everywhere).
core-platform.md and .aiad/README.md are severely outdated (500+ files behind on counts).

## Ground Truth (filesystem-verified 2026-03-26)

| Metric | Actual Value | Method |
|--------|-------------|--------|
| Umbrella Apps | 142 | `find apps -name "mix.exs" -path "apps/*/mix.exs"` |
| AIAD Agents | 1,091 | `find .aiad/agents -name "*.agent.md"` |
| AIAD Commands | 228 | `find .aiad/commands -name "*.cmd.md"` |
| Source Files (.ex/.exs) | 17,534 | `mix prismatic.stats.validate` (canonical, uses Path.wildcard) |
| Test Files (*_test.exs) | 6,313 | `mix prismatic.stats.validate` (canonical, apps/*/test/**/*_test.exs) |
| Pre-commit Hooks (scripts) | 21 | `.githooks/pre-commit.d/*` excluding README.md |
| Doctrine Pillars | 18 | 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE |

## Discrepancies Found

### HIGH Severity (blocking inconsistencies)

| # | Metric | File | Claimed | Actual | Root Cause | Fix |
|---|--------|------|---------|--------|------------|-----|
| 1 | Source files | core-platform.md | 17,106 | 17,622 | Not updated since 2026-03-13 | Update to 17,622 |
| 2 | Test files | core-platform.md | 5,861 | 6,342 | Not updated since 2026-03-13 | Update to 6,342 |
| 3 | Source files | .aiad/README.md | 17,106 | 17,622 | Not updated since 2026-03-24 | Update to 17,622 |
| 4 | Test files | .aiad/README.md | 5,861 | 6,342 | Not updated since 2026-03-24 | Update to 6,342 |
| 5 | Doctrine pillars | .aiad/README.md | 15 | 18 | Missing RDME+NLLB+HYGIENE | Update to 18 |
| 6 | Doctrine pillars | core-platform.md | 16 | 18 | Missing NLLB+HYGIENE | Update to 18 |
| 7 | Doctrine pillars | README.md | 16 | 18 | Missing NLLB+HYGIENE | Update to 18 |
| 8 | AIAD commands | AGENTS.md | 226 | 228 | Stale since 2026-03-25 | Update to 228 |
| 9 | AIAD commands | core-platform.md | 226 | 228 | Stale since 2026-03-25 | Update to 228 |
| 10 | AIAD commands | .aiad/README.md | 225 | 228 | Stale since 2026-03-24 | Update to 228 |

### MEDIUM Severity (drift within tolerance)

| # | Metric | File | Claimed | Actual | Root Cause | Fix |
|---|--------|------|---------|--------|------------|-----|
| 11 | Source files | README.md | 17,613 | 17,622 | Stale by 9 files | Update to 17,622 |
| 12 | Test files | README.md | 6,337 | 6,342 | Stale by 5 files | Update to 6,342 |
| 13 | Test files | CLAUDE.md | 6,341 | 6,342 | Stale by 1 file | Update to 6,342 |
| 14 | Agents | README.md (AI/ML) | 1,090 | 1,091 | Stale duplicate mention | Update to 1,091 |
| 15 | Agents | .aiad/README.md | 1,090 | 1,091 | Stale since 2026-03-24 | Update to 1,091 |
| 16 | Apps | .aiad/README.md | 141 | 142 | Stale since 2026-03-24 | Update to 142 |
| 17 | Apps | README.md (text) | 141 | 142 | Duplicate mention uses stale value | Update to 142 |
| 18 | Apps (README coverage) | core-platform.md | 141 | 142 | Stale claim | Update to 142 |

### LOW Severity (cosmetic or debatable)

| # | Metric | File | Claimed | Actual | Root Cause | Fix |
|---|--------|------|---------|--------|------------|-----|
| 19 | Health score | CLAUDE.md | 75.4/100 | unknown | No live validation | Mark as approximate or remove |
| 20 | Health score | README.md | 61.6/100 | unknown | Different time of measurement | Mark as approximate |
| 21 | Quality score | core-platform.md | 100/100 | unverifiable | No `mix quality.score` task | Mark as aspirational or remove |
| 22 | Hook count bug | stats.validate task | Counts 22 | 21 scripts | README.md counted as hook | Fix task to exclude README.md |

### Enforcement Overclaims

| Doctrine | Claimed Status | Actual Status | Gap |
|----------|---------------|---------------|-----|
| 3NL | "Architecture Enforcement" | Checks directory existence only | Overclaim: no actual 3NL validation |
| M5M | "Mandatory enforcement" | Bash keyword grep only | Overclaim: no timing validation |
| KNOW | "Enforcement" | Advisory only, not in CI | Overclaim: not blocking |
| RDME | "Enforcement" | Advisory only, not in CI | Overclaim: not blocking |
| NLLB | "Enforcement" | Advisory only, not in CI | Overclaim: not blocking |
| OTEL | "Enforcement" | CI only, not pre-commit | Partial: not in pre-commit |

## Source of Truth Design

**Canonical hierarchy:**
1. `mix prismatic.stats.validate` — filesystem counts (authoritative)
2. `Prismatic.NCLB.PlatformTruth` — runtime SSoT module
3. Documentation files — consumers, validated against (1) and (2)

**Rule:** Documentation MUST NOT own derived counts. All counts come from filesystem scanning.

## Files Changed (Pass 1 + Pass 2)

### Pass 1: Primary Documentation
1. `docs/audits/discrepancy-audit-2026-03-26.md` — this audit report (NEW)
2. `README.md` — updated source/test/app/agent/pillar/hook counts (8 edits)
3. `AGENTS.md` — updated command/agent/hook/pillar counts, version bump (6 edits)
4. `.aiad/README.md` — updated all stale metrics, pillar count 15->18, version bump (4 edits)
5. `.claude/modules/core/core-platform.md` — updated all stale metrics, downgraded unverifiable claims (6 edits)
6. `CLAUDE.md` — updated agent/command/app/source/test counts, pillar 17->18 (15+ edits)
7. `apps/prismatic/lib/mix/tasks/prismatic.stats.validate.ex` — fixed hook count bug (exclude .md files)

### Pass 2: Secondary Documentation + Infrastructure
8. `.claude/README.md` — updated command count 226->228, pillar 17->18, source/test counts
9. `apps/README.md` — updated app/source/test/pillar counts
10. `.githooks/pre-commit.d/README.md` — updated pillar count 16->18
11. `.claude/modules/domains/development/development.md` — updated pillar count 16->18
12. `docs/reports/platform_reality_alignment_report.md` — updated test/pillar counts
13. `.gitattributes` — added export-ignore for OS metadata (._*, .DS_Store, etc.)
14. `lib/mix/tasks/prismatic.archive.ex` — added Apple/Windows metadata to exclude list
15. `mix.exs` — wired `prismatic.stats.validate` into `check.ci` alias

## Validation Commands

```bash
mix prismatic.stats.validate          # Verify all doc claims match filesystem
mix prismatic.stats.validate --json   # Machine-readable output
mix prismatic.stats.validate --fix    # Show suggested fixes
```

## Remaining Known Limitations

1. Health score has no canonical computation — values in docs are snapshots
2. Some doctrine enforcement claims are aspirational (3NL, M5M timing, KNOW, RDME, NLLB)
3. Doc updates still require manual editing (no auto-fix mode yet)
4. ~50 secondary/archived docs still have stale 1,090 agent count (session-context, strategic reports)
5. GitLab CI skips pipeline for docs-only commits — drift vector for markdown-only changes
6. `.claude/metrics/PLATFORM_METRICS.yaml` has stale "100/100 ABSOLUTE PERFECTION" claim
7. Several roadmap/strategic docs have legacy stale counts (treated as historical snapshots)

## Recommended Next Steps

1. Add `--auto-fix` mode to `mix prismatic.stats.validate` that patches docs in-place
2. Add doctrine pillar count to `mix prismatic.stats.validate`
3. Remove or downgrade unverifiable quality/health scores
4. Add enforcement status metadata to doctrine registry
5. Run `mix prismatic.stats.validate` in CI to prevent recurrence
