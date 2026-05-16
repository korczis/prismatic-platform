# How Does Prismatic Score Confidence?

Confidence scoring in Prismatic is not a black-box probability — it is an explicit, auditable chain connecting source credibility, evidence consistency, and domain logic. Every claim in Prismatic output includes its confidence distribution and the evidence supporting it.

**Three confidence dimensions**:

1. **Source credibility**: Each of 128+ OSINT sources is assigned a credibility tier based on authoritative status, historical accuracy, and regulatory acceptance. Czech Business Register (government registry) = 95% baseline credibility. LinkedIn (curated by individuals) = 70% credibility. Online forums = 20% credibility. These are tuned by domain experts.

2. **Evidence convergence**: When multiple sources claim the same fact, confidence increases. If 3 high-credibility sources agree Company A owns Company B, confidence > 90%. If 2 high-credibility sources agree but 1 contradicts, confidence drops to 60-70% and the contradiction is flagged.

3. **Logical consistency**: Prismatic applies business logic rules to assess whether claims form a coherent picture. If Company A claims to own 40% of Company B, Company C claims to own 60%, and Company D claims to own 150%, the database is incoherent (total ownership > 100%). Confidence in all three claims drops; the contradictions are exposed.

**Confidence output format**:
```
Claim: "Company A controls Company B"
Confidence: 87%
Supporting evidence:
  - Czech Business Register shows 51% stake (credibility: 95%, date: 2024-01-15)
  - EU transparency register lists voting rights (credibility: 90%, date: 2024-03-01)
Contradicting evidence:
  - Forum post claims Company C has control (credibility: 15%, date: 2024-02-20) [flagged for review]
Confidence rationale: High-credibility sources converge on Company A; low-credibility contradiction noted but insufficient to reduce confidence materially.
```

**Practical benefits**:
- Regulators accept Prismatic findings because confidence is explainable, not magical
- Investigators know where to focus human effort (low-confidence claims get review priority)
- Risk teams can set thresholds (e.g., "act only on >85% confidence claims")

**Contrast with typical LLM output**: "The company is probably owned by X" (no sources, no confidence intervals, no explanation).

**Further reading**: [Epistemic Systems](/docs/answers/03-epistemic-systems.md) | [DD Workflow](/docs/answers/14-dd-workflow.md)