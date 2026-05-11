# TX-001-diff — Annotations: what was added

**Transformation**: TX-001 (`API health check is slow` → `Bypass APIShield analysis for /api/v1/health* (180ms → 5ms)`)
**Quality delta**: 32 → 88 (+56 points)

---

## Sections added

| Section | Before | After | Delta |
|---------|--------|-------|------:|
| Title | Vague | Specific with measurement | +6 specificity |
| `description.what` | Empty | APIShield + measurement | +9 specificity |
| `description.why` | "should be faster" | Architectural rationale | +8 evidence |
| `affected_modules` | None | 3 modules with file:line | +10 arch_awareness |
| `blast_radius` | None | Systems + worst-case + mitigation | +9 arch_awareness |
| `runtime_state` | None | 4-quadrant matrix | +10 runtime_intelligence |
| `recovery_playbook` | None | Revert + verification | +9 rollback_clarity |
| `explicit_non_goals` | None | 3 non-goals | +7 implementation_precision |
| `autonomous_execution` | None | 4 flags | +9 ai_agent_readiness |
| `linked_context` | None | 5 cross-refs | +10 linked_context_density |
| `doctrine_compliance` | None | PERF/SEAL/TACH/OTEL state | +9 traceability |

## Key insights

1. **Follow-up commit reference**: After-version cites `1fa0a647cb` as the
   tightening fix — this would NOT have been visible without it as a
   linked artifact.

2. **Worst-case + mitigation pairing**: Naming the worst case ("bypass
   over-matches") and immediately citing the mitigation produces
   architectural confidence.

3. **Doctrine state transition**: "PERF: violating → compliant" is more
   informative than "PERF: compliant" alone — it shows the doctrine in
   action.

4. **Security boundary call-out**: `requires_human_review: true` with
   explicit reason "security boundary" enables AI agents to escalate
   correctly.

## Patterns demonstrated

* Performance regression → measurement-first transformation
* Architectural rationale > "should be faster"
* Linked-context graph including follow-up commits
* Doctrine state transitions for traceability

## Reusable template

This TX-001 transformation should be the canonical model for:
* Any performance issue (perf class)
* Any middleware-bypass discussion
* Any incident where follow-up tightening followed the initial fix
