# How Do Teams Use Prismatic Collaboratively?

Prismatic is built for team investigations where multiple specialists (OSINT researchers, legal analysts, financial auditors, compliance officers) work on the same target simultaneously, each bringing domain expertise but needing to integrate findings.

**Collaborative features**:

1. **Shared workspaces**: A target investigation (company, individual, entity network) exists as a shared graph. Multiple investigators access the same KuzuDB instance, viewing the same network topology and evidence base.

2. **Role-based access**: Different investigators see different aspects. A sanctions screener focuses on regulatory exposure; a due diligence analyst focuses on ownership and financial health; a supply-chain specialist traces vendor relationships. Prismatic's access control ensures each specialist works within their scope while contributing to the unified investigation.

3. **Annotation layer**: Investigators add notes, flags, and follow-up tasks without modifying raw data. A note like "Court ruling from 2019 contradicts public ownership claim — requires resolution" is visible to the full team; it triggers a specialized agent to investigate the discrepancy.

4. **Agent coordination**: When an investigator flags an uncertainty, they can request an agent to investigate. "Flag: Beneficial owner unclear; please apply Monte Carlo reasoning to 8 contradictory sources" — the agent runs, produces a probability distribution, and the finding is integrated into the shared graph.

5. **Conflict resolution UI**: When team members propose different interpretations of the same relationship, Prismatic presents both with confidence scores and evidence chains, facilitating consensus-building.

6. **Audit trail**: Every change to the investigation is logged with timestamp and user ID. Regulators can verify that findings were not cherry-picked or manipulated — they are reproducible from raw source data.

**Typical workflow**:
- Day 1: Team uploads target company details; Prismatic runs OSINT ingest (128 sources in parallel). Team reviews findings, adds annotations.
- Day 2: Topology analysis runs; team reviews network structure for anomalies. Flags uncertain relationships.
- Day 3: Agent investigations resolve flagged uncertainties. Team integrates findings, discusses risk assessment.
- Day 4: Final report is generated with full audit trail and source citations.

**Contrast**: Traditional OSINT requires one researcher, sequential source checking, manual integration. Prismatic enables parallel specialist work with automatic integration.

**Further reading**: [Live Cases](/cases/) | [Agent Coordination](/docs/answers/09-cognitive-operating-systems.md)