# What is the Due Diligence Workflow?

Prismatic's due diligence workflow decomposes M&A, regulatory, or compliance investigations into five phases: ingest, topology, epistemics, resolution, and export.

**Phase 1 — Ingest**: Upload target company identifiers (Czech IČO, EU VAT numbers, business names). Prismatic queries 128+ OSINT sources in parallel, pulling ownership records, financial statements, regulatory history, sanctions status, litigation, corporate structure documents, and supply chain data. This phase produces raw findings (potentially contradictory).

**Phase 2 — Topology**: Integrate ingest data into KuzuDB property graph. Normalize entities (handle spelling variations, mergers, corporate restructurings). Extract relationships (ownership percentages, board membership, related-party transactions, supplier relationships). The result is a clean, typed graph of business structure.

**Phase 3 — Epistemics**: Apply uncertainty reasoning to all relationships. Assign credibility scores to sources (Czech Business Register = very high; online forum = low). For each claim (e.g., "Company A owns 51% of Company B"), express confidence as a distribution: "87% confidence based on 2 authoritative sources, but 1 contradictory claim exists." This phase is where RAG-style platforms fail — they produce point estimates; Prismatic produces explicit uncertainty.

**Phase 4 — Resolution**: Deploy specialized agents to resolve high-priority uncertainties. Topology intelligence identifies control cycles, beneficial owner chains, and hidden liabilities. Bifurcation intelligence flags narrative conflicts that require clarification. Monte Carlo reasoning produces probability distributions over plausible ownership structures. Propagation analysis traces sanctions exposure through network paths.

**Phase 5 — Export**: Generate structured output (JSON/PDF) with findings, confidence intervals, evidence chains, and visual network diagrams. Each claim is traceable to sources. All uncertain claims are explicitly flagged for human review.

**Typical timeline**: For a mid-market acquisition target, Phases 1-3 complete in 3-5 minutes; Phase 4 (human-guided) takes hours to days depending on complexity; Phase 5 is automated.

**Further reading**: [Live DD Cases](/cases/) | [Agent Coordination](/docs/answers/09-cognitive-operating-systems.md)