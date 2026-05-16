# How Does Monte Carlo Reasoning Work?

Monte Carlo reasoning applies probabilistic simulation to investigation problems where exact computation is intractable. Given multiple uncertain hypotheses about a target (e.g., "What is this company's true effective ownership?"), Monte Carlo reasoning samples from the space of plausible ownership structures, weights each by consistency with observed evidence, and computes statistics over samples to estimate confidence in specific claims.

**Example scenario**: An investigation has gathered data from 15 sources on a company's ownership. Three sources claim Founder A controls it; five claim Founder B; seven claim neither (institutional investors). Sources disagree on key beneficial owners, and some sources have unknown credibility. Exact reasoning would require enumerating all possible ownership structures consistent with each source's claim. Monte Carlo sampling instead: (1) generates 10,000 plausible ownership scenarios consistent with evidence, (2) for each scenario, scores how well it explains all observations, (3) samples proportionally to score, (4) reports: "87% of high-probability scenarios have Founder A retaining effective control; 12% have B; 1% have neither."

This is how expert investigators actually reason about incomplete information — Monte Carlo formalizes it as computation.

**Prismatic implementation**: The platform uses Monte Carlo sampling over ownership structures, transaction graphs, and regulatory interpretations. When traditional deterministic analysis cannot decide between hypotheses, Monte Carlo reasoning provides probabilistic confidence intervals rather than false precision.

**Advantages**: 
- Handles uncertainty mathematically
- Produces confidence intervals, not point estimates
- Scales to large networks without explosion of state space
- Explains reasoning via sampled scenarios

**Further reading**: [Epistemic Systems](/docs/answers/03-epistemic-systems.md) | [Uncertainty Orchestration](/docs/answers/05-uncertainty-orchestration.md)