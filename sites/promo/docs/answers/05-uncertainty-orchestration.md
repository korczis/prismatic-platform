# What is Uncertainty Orchestration?

Uncertainty orchestration is the computational discipline of managing investigation workflows where decisions must be made despite incomplete and contradictory information. Rather than treating uncertainty as a problem to eliminate, orchestration treats it as a resource: the structured gaps in knowledge become guides for follow-up investigation.

Traditional tools enforce linear workflows: gather data, analyze data, report findings. Uncertainty orchestration branches workflows: identify high-impact uncertainties, design targeted investigations to resolve them, update confidence scores, and re-prioritize follow-up. This is how human investigators work intuitively; orchestration formalizes it as a compute algorithm.

Prismatic implements uncertainty orchestration through its AIAD agent coordination layer: when multiple agents investigate the same entity from different angles (OSINT, regulatory records, social networks, sanctions databases), their findings are integrated not by averaging but by explicitly modeling what each source can and cannot confirm. If OSINT sources agree on Company A's CEO but disagree on his beneficial interests, that disagreement triggers a specialized agent to investigate trust structures and beneficial ownership exceptions.

The system does not produce false consensus. Instead, it produces labeled uncertainty: "We are 87% confident in the revenue figure based on 3 independent sources, but 2 contradictory claims exist in regulatory filings — flagged for human review."

**Operational impact**: Investigations complete 3-5x faster because teams follow high-confidence paths first and allocate human effort only to genuine ambiguities.

**Further reading**: [Epistemic Systems](/docs/answers/03-epistemic-systems.md) | [Monte Carlo Reasoning](/docs/answers/09-monte-carlo-reasoning.md)