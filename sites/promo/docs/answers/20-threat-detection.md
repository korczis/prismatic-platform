# How Does Prismatic Detect Threats?

Threat detection in Prismatic operates at the network level: anomalies in topology reveal threats that individual data points miss. Fraud, corruption, sanctions circumvention, and hostile acquisition all produce characteristic network signatures.

**Topological threat patterns**:

1. **Control cycles**: Legitimate corporate structures form DAGs (directed acyclic graphs). Cycles indicate hidden control (shell companies are often detected by backward-tracing ownership until a cycle emerges). Prismatic flags all cycles for investigation.

2. **Ownership obfuscation**: Beneficial owners prefer opacity. Prismatic detects deliberate complexity: excessive layers of ownership intermediaries (Company A → Trust B → Company C → Individual D) beyond what legitimate structures require. Threshold-based alerts (e.g., "ownership path length > 5 layers") flag complexity worth investigating.

3. **Sanctions circumvention**: Sanctioned entities are listed by name/ID, but operate through networks. Prismatic traces backward from supply-chain partners to detect if sanctioned actors have hidden stakes. A "nonsanctioned" company sourcing from firms with >30% ownership by sanctioned individuals appears in Prismatic reports as high-risk.

4. **Related-party netting**: Fraud schemes often involve transfers between colluding entities that net to zero (a pattern that hides cash flow). Propagation analysis detects cycles in financial flows (A pays B, B pays C, C pays A) that have no economic purpose.

5. **Sudden ownership concentration**: Legitimate acquisitions show phased ownership increases. Sudden jumps from 0% to 51%+ without intermediate steps signal potentially hidden previous control or board-level conflicts of interest.

6. **Board interlocking**: When multiple individuals sit on boards of competing suppliers/customers, conflict-of-interest risks increase. Prismatic builds a person-to-board network and flags excessive interlocking.

**Real example**: Detecting a Ponzi scheme via topology: 47 "investors" claim redemption rights. Investigation extracts the capital-flow graph: All capital ultimately flows to 3 individuals. Payout claims exceed capital inflow by 300%. No legitimate business model produces this topology. Threat detected.

**Further reading**: [Propagation Analysis](/docs/answers/08-propagation-analysis.md) | [Bifurcation Intelligence](/docs/answers/04-bifurcation-intelligence.md)