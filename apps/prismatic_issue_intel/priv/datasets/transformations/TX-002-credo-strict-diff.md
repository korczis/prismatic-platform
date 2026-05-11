# TX-002-diff — Annotations: what was added

**Transformation**: TX-002 (`credo issues` → `Archer Supreme overnight credo strict PHASE 28a-30a`)
**Quality delta**: 28 → 87 (+59 points)

---

## Sections added

| Section | Before | After | Delta |
|---------|--------|-------|------:|
| Title | "credo issues" | "PHASE 28a-30a" with phase numbering | +8 specificity |
| Baseline → target | "about 21k" | "21 050 → 8 001 (−62.0 %)" | +8 evidence |
| Phase enumeration | None | 30 phases over 9 hours | +9 implementation_precision |
| Per-phase commits | None | 3 commits with hashes | +9 traceability |
| Track-A optimization | None | 25min → 90s mechanism explained | +7 architecture |
| Rollback per-phase | None | Reverse-revert sequence | +8 rollback_clarity |
| Tooling reference | None | Quokka 2.12.1 + Styler fork | +6 traceability |
| Worst-case + mitigation | None | Auto-fix semantic regression + per-phase test | +8 runtime |
| ADR linkage | None | ADR-0151 | +7 linked_context |

## Key insights

1. **Multi-phase commit chain**: Listing all 3 commits in the after-version
   captures the full mission scope. Single-commit issues hide multi-phase work.

2. **Time + scale signals**: "30 phases over ~9 hours of agent time" tells
   AI consumers this is a sustained mission, not a single change.

3. **Track-A optimization callout**: The 25min→90s log-diff trick is a
   reusable pattern; promoting it from comment to explicit section
   propagates the insight.

4. **Per-phase rollback**: Multi-commit transformations need
   ordered-reverse rollback. The after-version makes this explicit.

## Patterns demonstrated

* Multi-phase refactor mission documentation
* Quantitative baseline + target
* Tooling cross-reference (Quokka + Styler)
* No-production-regression guarantee with evidence

## Reusable template

Use TX-002 transformation as the model for:
* Any multi-phase mission (RC1, archer-supreme, mega-evolve)
* Style/lint cleanup at scale
* Refactors touching > 100 files
