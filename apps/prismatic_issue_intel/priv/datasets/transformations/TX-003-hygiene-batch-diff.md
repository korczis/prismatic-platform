# TX-003-diff — Annotations: what was added

**Transformation**: TX-003 (`Clean up junk` → `BATCH 5/8: untrack 162 files in 13 generated zones`)
**Quality delta**: 30 → 84 (+54 points)

---

## Sections added

| Section | Before | After | Delta |
|---------|--------|-------|------:|
| Title | "Clean up junk" | Batch number + count + zones | +8 specificity |
| Inventory | None | 162 files / 13 zones | +9 evidence |
| Cumulative metric | None | 2.0 GB across batches 4-8 | +7 evidence |
| Allowlist policy | None | `.garbage-audit-allowlist.yml` | +8 operational |
| Audit script | None | `scripts/audit_garbage.sh` | +8 implementation |
| Batch-chain refs | None | 11 related commit hashes | +10 linked_context |
| Garden exclusion | None | Explicit submodule non-goal | +7 implementation_precision |
| Worst-case + mitigation | None | Allowlist guards essential files | +8 runtime |

## Key insights

1. **Batch chains need cross-references**: Listing all 11 related commits
   in `linked_context.related_commits` lets AI agents understand the
   full mission scope.

2. **Submodule exclusion as non-goal**: Explicitly stating `garden/` is
   untouched prevents agents from accidentally including it in cleanup.

3. **Allowlist as safety mechanism**: The `.garbage-audit-allowlist.yml`
   is the load-bearing protection — promoting it to a top-level link
   makes its role visible.

4. **Cumulative cross-batch metric**: "2.0 GB reclaimed across 4-8"
   tells the story this batch is part of, not just batch 5 alone.

## Patterns demonstrated

* Batched mission documentation (N of M)
* Allowlist + audit-script pattern
* Submodule exclusion as explicit non-goal
* Reproducible-from-source rationale for HYGIENE pillar

## Reusable template

Use TX-003 for:
* Any batched cleanup mission
* Any HYGIENE-pillar work
* Any change touching > 100 files where audit traceability matters
