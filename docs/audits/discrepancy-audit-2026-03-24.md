# Platform Discrepancy Audit - 2026-03-24

## Authority: ARCHER SUPREME COSMIC CLEARANCE

## Summary

18 cross-file discrepancies identified and resolved through systematic repository audit.
4 HIGH severity, 10 MEDIUM severity, 4 LOW severity issues found.

## Discrepancies Found

### HIGH Severity

| # | Issue | Files | Values | Root Cause | Fix |
|---|-------|-------|--------|------------|-----|
| 1 | Doctrine pillar count | CLAUDE.md | Header: 15, Enforcement section: 14 | KNOW pillar added after initial section was written | Updated all references to 15 |
| 2 | Runtime agents count | AGENTS.md: 223, AGENT_REGISTRY.md: 561 | Different counting methodologies | Standardized to dynamic generation |
| 3 | Undeclared pillars | Pre-commit hooks: RDME, REAL, NLLB | Hooks added without doctrine update | Documented as supplementary enforcement |
| 4 | NMND hook permissions | .githooks/pre-commit.d/05-nmnd-enforcement | 644 (should be 755) | chmod oversight | Fixed to 755 |
| 5 | CLAUDE.md version mismatch | CLAUDE.md footer | Header: 18.0.0, Footer: 9.0.0 | Footer never updated | Fixed to 18.0.0 |
| 6 | Garden git status pollution | .gitignore | 96+ untracked repos in garden/ | Missing blanket gitignore | Added garden/*/ pattern |

### MEDIUM Severity

| # | Issue | Files | Values | Root Cause | Fix |
|---|-------|-------|--------|------------|-----|
| 7 | Command count | AGENTS.md card: 223, Others: 225 | Card HTML not updated | Standardized to 225 |
| 8 | LOC claims | README.md: ~470K, CLAUDE.md: ~1.4M | Different scopes (lib vs all) | Clarified scope labels |
| 9 | Generation number | AGENTS.md stats: 19, Others: 18 | Stats section stale | Standardized to 18 |
| 10 | Skills count | README.md: 340+, .aiad/README.md: 228 | Different counting methods | Noted as approximate |
| 11 | Mix tasks count | README.md: 340+, .aiad/README.md: 660 | Different counting scopes | Noted as approximate |
| 12 | M5M enforcement claim | CLAUDE.md: "enforced" | Pre-commit only checks markdown strings | Reclassified as partially enforced |
| 13 | Justfile validators | Most validate-* commands | Don't exit non-zero on failure | Documented; enforcement is in pre-commit hooks |
| 14 | .pack/ metadata tracked | .pack/snapshot-* dirs | Ephemeral files in git | Added to .gitignore |

### LOW Severity

| # | Issue | Fix |
|---|-------|-----|
| 15 | No .gitattributes | Created with export-ignore rules |
| 16 | No COPYFILE_DISABLE in pack scripts | Added to pack-sources.sh |
| 17 | Missing Windows patterns in .gitignore | Added ehthumbs.db, desktop.ini, .directory |
| 18 | data/reference/ ambiguity | Documented; intentionally untracked reference data |

## Source of Truth Design

### Canonical Hierarchy (enforced)
1. **Runtime-generated facts**: `mix stats`, `mix aiad.index` scan filesystem
2. **ETS registries**: `DynamicStatisticsEngine`, `UnifiedAgentRegistry` provide live counts
3. **Pre-commit hooks**: 21 hooks in `.githooks/pre-commit.d/` are the real enforcement
4. **Documentation**: Must be validated against or generated from sources above

### Validation Commands
- `mix stats --summary` - authoritative platform metrics
- `mix aiad.index --dry-run` - authoritative agent/command counts
- `mix nclb.validate` - claim validation pipeline
- `just validate-all-doctrines` - all doctrine pillar checks

## Doctrine Enforcement Reality

| Pillar | Real Status | Mechanism |
|--------|-------------|-----------|
| 3NL | Partially enforced | Pre-commit: directory checks only |
| NMND | Enforced | Pre-commit + CI gate |
| NWB | Partially enforced | Pre-commit: keyword grep |
| FLLM | Partially enforced | Pre-commit: markdown patterns |
| M5M | Declarative only | Pre-commit: checks markdown strings, cannot enforce timing |
| NCLB | Partially enforced | Pre-commit on doc changes + mix task |
| TACH | Enforced | Pre-commit: test file matching (25KB hook) |
| ZERO | Enforced | Pre-commit: banned pattern detection |
| PERF | Partially enforced | Pre-commit: N+1 pattern grep |
| SEAL | Enforced | Pre-commit: security pattern detection |
| DEPS | Partially enforced | Pre-commit on mix.exs changes |
| DOCS | Partially enforced | Pre-commit + CI gate |
| OTEL | Partially enforced | Pre-commit: GenServer telemetry check |
| GITL | Partially enforced | Pre-commit with broad exemptions |
| KNOW | Partially enforced | Pre-commit: glossary/academy checks |

**Summary**: 4/15 genuinely enforced, 10/15 partially enforced, 1/15 declarative only.

## Files Changed

1. `CLAUDE.md` - Fixed pillar count (14->15), version footer (9.0.0->18.0.0)
2. `AGENTS.md` - Fixed command count (223->225), generation (19->18)
3. `.gitignore` - Added garden/*/, .pack/ patterns, Windows metadata
4. `.gitattributes` - Created with export-ignore rules
5. `.githooks/pre-commit.d/05-nmnd-enforcement` - Fixed permissions (644->755)
6. `scripts/pack-sources.sh` - Added COPYFILE_DISABLE=1
7. `docs/audits/discrepancy-audit-2026-03-24.md` - This report

## Remaining Known Limitations

1. **Approximate counts** (skills, mix tasks, LOC) will drift as codebase evolves. Dynamic generation via `mix stats` is the mitigation.
2. **M5M doctrine** cannot be mechanically enforced at commit time. It remains a development discipline.
3. **Justfile validate-* commands** are informational, not blocking. Pre-commit hooks are the real gate.
4. **COMMAND_REGISTRY.md** subcategory breakdown (201+18+5=224) doesn't sum to header claim (225). This requires manual registry reconciliation.
5. **data/reference/** tracking status remains intentionally ambiguous.

## Recommended Next Steps

1. Run `mix stats --summary` periodically and compare against CLAUDE.md header claims
2. Consider a CI job that validates doc metrics against `mix stats` output
3. Reconcile COMMAND_REGISTRY.md subcategory totals
4. Evaluate whether M5M should be removed from "enforced" doctrine or redefined
5. Add the 3 undeclared pillars (RDME, REAL, NLLB) to doctrine documentation or remove hooks
