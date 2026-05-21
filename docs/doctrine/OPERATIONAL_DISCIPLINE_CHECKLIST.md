# Operational Discipline Checklist

## Purpose

This checklist ensures every feature, fix, analysis, or system change meets strict operational discipline standards before deployment. Use it at:

- **Pre-feature design** — validate architectural fit
- **Before code review** — ensure implementer accountability
- **Pre-merge to main** — gate on doctrine compliance
- **Post-incident** — prevent recurrence patterns
- **Quarterly roadmap** — architectural coherence validation

All items must be satisfiable; if any cannot be answered affirmatively, the work is **not ready for main**.

---

## Core Operational Discipline Checklist

### Business & Strategy Alignment

- [ ] **Does this support the current wedge?** — Verify the change aligns with active strategic focus (e.g., M&A due diligence, OSINT tooling, academy scaling). If not, document why it's a supporting/foundational task.

- [ ] **Does this improve a real decision workflow?** — Every change must reduce decision latency, improve decision quality, or eliminate a manual bottleneck. Articulate the workflow improvement explicitly.

### Evidence & Epistemic Rigor

- [ ] **Is evidence/provenance explicit?** — All data sources, computation steps, and transformations are traceable. For OSINT outputs: source URLs or APIs documented. For analysis: data assumptions stated. For dashboards: refresh frequency and data freshness stated.

- [ ] **Are uncertainty/confidence semantics defined?** — For any claim/metric/prediction, define confidence levels (HIGH/MEDIUM/LOW) or uncertainty ranges. Avoid binary true/false without qualification.

- [ ] **Is the output measurable?** — Results must be quantifiable or have clear pass/fail criteria. "Improved security" is not measurable; "reduced SSH brute-force attempts by 94%" is.

### Operational Workflow

- [ ] **Is there a user/operator workflow?** — Describe how an end-user (analyst, operator, manager) will actually use this. Include: typical interaction path, time to value, error recovery, and failure modes.

- [ ] **Is legal/compliance risk considered?** — For any analysis touching regulated domains (sanctions, export control, privacy): document applicable legal frameworks, data retention policy, and audit trail. For open-source: document license compliance and third-party dependencies.

### Quality & Trustworthiness

- [ ] **Does this avoid mythological/weaponized framing?** — No loaded language, no claims without support, no appeal to authority without context. Avoid: "obviously," "clearly," "everyone knows," "the only way," "weapons-grade," "military-derived." Use: "evidence suggests," "preliminary findings," "requires validation," "confidence: MEDIUM."

- [ ] **Does this reduce or increase system complexity?** — Complexity audit: Does it add new failure modes, new dependencies, new attack surface, new cognitive load for operators? If it increases complexity, document the trade-off explicitly (why the benefit justifies it).

- [ ] **Can this be tested?** — Every feature has at least one automated test (unit, integration, or E2E). For analytics: test data pipeline with synthetic inputs. For fixes: regression test proving the bug doesn't resurface.

- [ ] **Can this be demoed?** — Prepare a 2-5 minute reproducible demo: live walkthrough, screenshots, or recorded interaction. This proves the feature works and communicates value clearly.

### Revenue & Sustainability

- [ ] **Can this generate or support revenue?** — Identify the revenue lever: direct (this feature sells), indirect (enables upsell), defensive (prevents churn), or foundational (platform stability). If purely foundational, justify allocation of engineering effort.

### Trust & Governance

- [ ] **Does this preserve operational trust?** — Does the change increase transparency, reduce operator burden, or strengthen audit trails? Does it avoid dark patterns, surveillance, or hidden complexity? Does it maintain user/customer trust or require disclosure?

---

## Checklist Completion Ceremony

When all items are checked:

1. **Record the evidence** — Collect responses in a concise summary (≤300 words) and attach to the PR/MR body or issue.
2. **Escalate exceptions** — If 1-2 items cannot be satisfied, document the exception and escalate to the responsible architect or tech lead.
3. **Archive for audit** — Keep checklists tied to commits; they form the audit trail for future incident retrospectives.

---

## Anti-Patterns (What This Checklist Prevents)

| Anti-Pattern | Prevented By | Remedy |
|--------------|--------------|--------|
| "Move fast, break things" | Tests, measurability, workflow validation | Define clear success criteria upfront |
| Unmeasurable improvements | Measurability gate | Add metrics or delay feature |
| Orphaned code | Revenue/wedge alignment | Justify or archive |
| Silent failures | Evidence/confidence semantics | Add observability and thresholds |
| Feature bloat | Complexity audit | Remove low-confidence items |
| Trust erosion | Mythological language ban | Rewrite with evidence-based framing |
| Operational surprise | Workflow validation | Pilot with operators first |

---

## Examples

### ✅ Good: "OSINT sanctions screening pipeline"

- ✅ Wedge: M&A due diligence decision acceleration
- ✅ Workflow: Analyst uploads target entity list → system screens → dashboard shows HIGH/MEDIUM/LOW flags → analyst reviews evidence by source
- ✅ Evidence: Each flag linked to source URL (UN, EU, OFAC, etc.)
- ✅ Confidence: HIGH if ≥2 independent sources; MEDIUM if 1 source or semantic variant match
- ✅ Measurable: "Reduced manual screening time by 6 hours/transaction"
- ✅ Test: Unit tests for regex matching, integration test with 47-entity sandbox corpus
- ✅ Demo: 3-minute walkthrough: upload CSV → live flag rendering
- ✅ Revenue: Direct — enables upsell of "rapid screening" service tier
- ✅ Trust: Evidence trails audit-logged; confidence levels transparent; no hidden algorithms

### ❌ Bad: "AI-powered insights dashboard"

- ❌ Wedge: Unclear ("wouldn't it be nice to see insights?")
- ❌ Workflow: None defined ("dashboard will show ... something")
- ❌ Evidence: None ("AI will figure it out")
- ❌ Confidence: Not defined
- ❌ Measurable: "Insights are insightful" (unmeasurable)
- ❌ Test: "Will test in prod"
- ❌ Demo: "Coming soon"
- ❌ Revenue: Vague ("could enable future upsells")
- ❌ Trust: Black box ("proprietary algorithm")

---

## Version & Maintenance

- **Version**: 1.0.0
- **Last Updated**: 2026-05-20
- **Owner**: Quality & Governance
- **Review Cycle**: Quarterly (next: 2026-08-20)

See [Core Enforcement Protocols](./../.claude/modules/reference/protocols/core-enforcement-protocols.md) for doctrine integration and [AGENTS.md](./../../AGENTS.md) for quality agent routing.
