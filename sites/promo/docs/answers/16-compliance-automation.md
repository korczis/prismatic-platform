# How Does Prismatic Automate Compliance?

Compliance (CER, NIS2, AML/KYC) is automatable when reasoning requirements are explicit and verifiable. Prismatic codifies compliance logic as topology intelligence rules and epistemic frameworks, then enforces them at agent invocation.

**CER (Czech Critical Enterprise Resilience)** requires proof that critical infrastructure operators do not depend on hostile-state suppliers. Prismatic automates this by: (1) extracting supplier networks via OSINT, (2) checking each supplier against sanctions lists, (3) propagating exposure backward through ownership chains (if supplier is 40% owned by Russian entity, Czech critical infrastructure faces indirect state-tied risk), (4) alerting operators to remediation paths (diversify suppliers, require de-risking conditions).

**NIS2 (Network & Information Systems Security)** requires supply chain risk documentation. Prismatic automates it by: (1) mapping the IT/OT supply chain, (2) identifying single-point-of-failure components, (3) assigning risk ratings based on supplier financial health and geopolitical exposure, (4) producing compliance artifacts (vendor risk matrices, mitigation plans, audit trails).

**AML/KYC (Anti-Money Laundering / Know Your Customer)** requires beneficial owner identification. Prismatic automates it by: (1) extracting corporate ownership structures from company registries, (2) unwinding opaque trust/nominee arrangements via Monte Carlo reasoning, (3) comparing findings against sanctions lists and PEP (politically exposed persons) databases, (4) producing compliance reports with explicit confidence intervals (e.g., "87% confident beneficial owner is X, but alternative interpretation Y cannot be ruled out").

**Advantage over manual compliance**:
- **Coverage**: Manual review covers 10-20 suppliers. Prismatic covers 500+.
- **Auditability**: Every claim is sourced, every risk is quantified, every decision is logged.
- **Speed**: What takes analysts weeks takes Prismatic days.
- **Consistency**: All suppliers judged by same criteria; no human inconsistency.

**Regulatory acceptance**: EU regulators accept Prismatic-generated risk assessments because findings are explicitly sourced and confidence intervals are transparent — no black-box claims.

**Further reading**: [CER/NIS2 Case Study](/cases/) | [OSINT Architecture](/architecture/)