# How Does Prismatic Scale OSINT?

Traditional OSINT requires humans to know which sources to search, how to construct queries, and how to reconcile contradictory results. Prismatic scales OSINT by treating 128+ sources as pluggable "adapters" coordinated by a central orchestration layer that automatically: (1) distributes queries to relevant sources in parallel, (2) normalizes results to consistent schema, (3) assigns credibility scores to each source and claim, (4) identifies contradictions, (5) triggers specialized agents to resolve conflicts.

**Source categories in Prismatic**:
- Corporate registries (Czech Business Register, German HRB, EU EURES)
- Sanctions/regulatory (EU Sanctions List, US OFAC, ČNB Financial Registry)
- Court records (Czech insolvency records, EU trademark databases)
- Financial data (Bloomberg, Refinitiv feeds, balance sheet repositories)
- Social networks (LinkedIn, Twitter, corporate websites)
- Real estate/property (Czech Cadastre, property valuation databases)
- Supply chain (Customs declarations, trade data)

**Automation advantage**: A human researcher might query 5-8 sources manually for a target company, spending 2-4 hours. Prismatic queries all 128 sources in parallel, normalizes results, applies credibility weighting, and produces a consolidated profile in 3-5 minutes with 10x more coverage and explainable confidence intervals on each claim.

**Quality control**: Prismatic does not average sources or suppress disagreement. Instead, it labels disagreements as high-value intelligence signals — "3 sources claim CEO is X, but 2 claim Y; requires follow-up" — and triggers specialized agents to investigate the discrepancy.

**Compliance advantage**: For CER (Czech critical enterprise resilience) and NIS2 (network and information systems security), this automated OSINT approach satisfies due diligence documentation requirements: every claim is sourced, every source is credibility-scored, and all contradictions are flagged for human decision.

**Further reading**: [OSINT Adapters](/lab/) | [DD Workflow](/cases/)