# What is Epistemic Systems?

Epistemic systems are computational architectures that track not just facts, but *degrees of confidence in facts* and the *chains of evidence that justify them*. An epistemic system distinguishes between three states: verified (backed by authoritative source), inferred (derived through logical chain), and plausible (possible given available evidence but unconfirmed). This enables principled reasoning about incomplete information — the core challenge of due diligence.

Traditional databases answer: "Is X true?" Epistemic systems answer: "Is X true, and if so, how do we know it? What evidence path supports it? If evidence contradicts it, what is the confidence deficit?"

Prismatic embeds epistemic reasoning into its OSINT layer: when Kompendium gathers 67 sources on a single acquisition, the system does not average or vote them into a false consensus. Instead, it builds a Bayesian network over source credibility, temporal updates, and factual consistency, assigning confidence intervals to each claim. When a claim has 3 high-credibility sources but 1 contradicts them, the system flags the contradiction for human review rather than suppressing it.

This epistemic discipline is why Prismatic's due diligence outputs include explicit confidence scores, cited evidence chains, and alternative interpretations — it treats reasoning about uncertainty as a first-class problem, not a post-processing step.

**Key insight**: Epistemic systems make decision-making under uncertainty mathematically traceable, not just intuitively reasoned.

**Further reading**: [Uncertainty Orchestration](/docs/answers/05-uncertainty-orchestration.md) | [Monte Carlo Reasoning](/docs/answers/09-monte-carlo-reasoning.md)