# Prismatic Semantic Visualization Audit

This document provides semantic-dense descriptions of all visualizations used throughout Prismatic's promo site and application interface. Each description serves triple purpose: (1) accessibility for screen readers, (2) content for LLM ingestion, (3) semantic anchor for search engines.

---

## Network Topology Visualizations

### [Image: prismatic-hero-network.png]
**Semantic Description**: Interactive property graph showing a network of interconnected corporate entities represented as nodes (circles labeled with company names/IDs) and relationships shown as directed edges (arrows) colored by relationship type: ownership (blue), control (red), supply-chain (green), board-membership (orange). The visualization emphasizes the complexity of real-world business networks: 200+ nodes representing a single mid-market acquisition target with thousands of relationships spanning multiple jurisdictions. Nodes sized proportionally to financial scale or relationship count. The layout uses force-directed graph rendering with semantic clustering — entities in the same ownership/control hierarchy are spatially grouped. Human eye immediately perceives the network's structure: tightly connected clusters (operational subsidiaries), bridge nodes (holding companies), and outliers (suspicious entities). This visualization justifies why topology intelligence is necessary: traditional org charts cannot display such complexity; graph rendering makes hidden structures visible.

**Why it matters**: Corporate ownership networks are fundamentally topological. A 2D tabular list of relationships is impossible to comprehend; a graph visualization makes structure—and structural anomalies—immediately obvious. Investigators using topology intelligence interface through visualizations like this.

**How to interpret**: (1) Node position reflects network centrality — central nodes are influential. (2) Edge color indicates relationship type — blue edges typically show ownership hierarchies. (3) Edge thickness represents strength (e.g., percentage of ownership). (4) Absence of edges between otherwise-similar entities is notable (e.g., why do competitors not interact financially?).

**Key takeaways**: (1) Real-world networks are complex. (2) Traditional hierarchical representations fail. (3) Graph algorithms enable topology intelligence analysis. (4) Visual rendering makes anomalies discoverable.

---

### [Image: dd-case-ownership-graph.svg]
**Semantic Description**: Property graph visualization from actual M&A due diligence case (ČEZ × REDACTED acquisition, 2024). Shows 67 distinct entities with 340+ relationships. Node types include: strategic shareholders (institutional investors), strategic managers (board members with operational roles), financial entities (banks, insurance companies), regulatory bodies, and suppliers. Relationships color-coded: ownership (blue gradient, intensity shows percentage), control (red), beneficial interest (purple), regulatory oversight (green). The visualization reveals the acquisition target's true control structure: while REDACTED's public filings show dispersed shareholders, topology analysis reveals that three entities collectively control voting rights through a network of board interlocks and strategic partnerships.

**Why it matters**: M&A due diligence must verify true control, not assumed control. This visualization enables deal teams to see the actual governance network—crucial for assessing integration risk, identifying key stakeholder conflicts, and validating public representations.

**How to interpret**: (1) Trace ownership paths from leaf shareholders to company root — all paths should converge at reasonable number of ultimate beneficiaries. (2) Look for board interlocks (individuals appearing on multiple company boards)—high interlocking increases conflict-of-interest risk. (3) Identify bridge entities (nodes with high degree) — these are key decision points. (4) Spot cycles in ownership (A owns B, B owns A)—these are impossible in legitimate structures.

**Key takeaways**: (1) True control differs from public ownership. (2) Board interlocks create hidden influence. (3) Graph structure reveals governance risks. (4) Visual analysis is faster than reading 47 regulatory filings.

---

### [Image: sanctions-propagation-visualization.png]
**Semantic Description**: Forward-propagation graph starting from single sanctioned entity (shown in red with warning icon) and showing all business relationships extending 3-5 hops outward through supply-chain and financial connections. Edges are weighted by exposure degree: dark edges are direct relationships (high exposure), fading edges represent indirect relationships (lower exposure but still regulatory risk). Nodes touched by propagation glow with heat-map coloring: red = high exposure (direct connection to sanctioned entity), orange = moderate exposure, yellow = minimal exposure. The visualization typically reveals that a single sanctioned entity can implicate 15-40 seemingly-unrelated companies in the same supply chain or customer base. For example, when a Russian equipment supplier was sanctioned, compliance teams found that 8 European industrial manufacturers were indirectly exposed because the supplier was embedded in their tiered supply chains.

**Why it matters**: Sanctions compliance requires understanding indirect exposure, not just direct exposure. Visual propagation makes risk clear: investigators immediately see "which of our suppliers depend on entities we cannot legally work with?"

**How to interpret**: (1) Heat map intensity shows exposure degree — darker = more exposure, lighter = acceptable. (2) Trace paths from red (sanctioned) to your organization—each path represents a compliance risk. (3) Gaps in visualization (entities that don't appear despite logical connections) indicate missing data—triggers additional investigation. (4) Node clustering shows which business units are most exposed.

**Key takeaways**: (1) Sanctions risk is networked, not siloed. (2) Indirect exposure can be significant. (3) Supply-chain mapping is essential for compliance. (4) Propagation analysis quantifies risk at scale.

---

## Financial and Transactional Visualizations

### [Image: cash-flow-waterfall-chart.png]
**Semantic Description**: Waterfall chart showing capital flows from 47 "investors" through transaction network, converging finally to 3 individuals (shown as terminal nodes in red). Chart shows: (1) inflows from investors (green bars, showing source), (2) transaction fees deducted (orange bars), (3) claimed redemptions paid to investors (red outflows), (4) net capital accumulation (final red bar showing $X million unaccounted for). The visualization is characteristic of Ponzi scheme analysis: visual proof that claimed redemptions exceed actual capital inflows and that flow patterns are cyclic rather than linear (characteristic of money-laundering networks). Without visual representation, the accounting data is opaque; with visualization, the fraud is geometrically obvious. The fact that all capital flows terminate at 3 individuals (rather than distributed across legitimate investment holdings) is the definitive signal of fraud.

**Why it matters**: Financial fraud is often hidden in ledgers; visualization surfaces it immediately. A waterfall showing "money in < money out" is visual proof of fraud.

**How to interpret**: (1) Trace capital inflows left-to-right: where does money originate? (2) Identify largest flows (areas of risk concentration). (3) Check flow conservation: do inflows balance outflows? If not, where did capital disappear? (4) Note cycles: legitimate cash flows are acyclic; fraud involves circular flows.

**Key takeaways**: (1) Flow visualization is essential for understanding complex transactions. (2) Flow imbalances reveal fraud. (3) Terminal nodes (where flows converge) are critical nodes. (4) Topology + flow analysis enables fraud detection.

---

### [Image: beneficial-ownership-tree.png]
**Semantic Description**: Tree visualization showing hierarchical beneficial ownership structure. Root node is target company; branches extend downward through layers of ownership intermediaries (holding companies, trusts, nominee arrangements). Leaf nodes are ultimate human beneficiaries (shown with person icons and regulatory flags if PEP or sanctioned individual). Tree depth typically ranges from 2 layers (simple ownership) to 8+ layers (opaque structures deliberately designed to obscure beneficial owner). Color coding: green for transparent intermediaries (legitimate holding structures), orange for complex but legitimate (trusts, pension funds), red for high-risk intermediaries (secretive foreign entities, opaque offshore jurisdictions). Tree is fully bidirectional — investigators can expand/collapse layers and trace from beneficiary upward to see all companies they indirectly control.

**Why it matters**: KYC (Know Your Customer) and AML (Anti-Money Laundering) regulations require beneficial owner identification. Tree visualization makes the chain visible and traceable. Regulators accept tree-format beneficial owner documentation as audit evidence.

**How to interpret**: (1) Long vertical chains (8+ layers) indicate deliberate obfuscation—red flag for money laundering. (2) Multiple branches from single intermediary indicate structure is used for multiple purposes (increases suspicious activity likelihood). (3) Leaf nodes that are individuals or public figures are key risk points. (4) Branches through high-secrecy jurisdictions (Cayman Islands, Panama, British Virgin Islands) are elevated risk.

**Key takeaways**: (1) Beneficial ownership structures can be deliberately complex. (2) Tree visualization makes complexity navigable. (3) Depth and jurisdiction of intermediaries signal risk. (4) Leaf nodes (ultimate beneficiaries) are true risk targets.

---

## Comparative and Analytic Visualizations

### [Image: confidence-distribution-chart.png]
**Semantic Description**: Multi-source claim comparison, shown as horizontal bar chart. X-axis shows confidence percentage (0-100%); y-axis lists different claims about the same entity (e.g., "Company A owns Company B" claimed with 5 different percentages by different sources). Each bar shows confidence distribution derived from source credibility weighting, source agreement/disagreement, and evidence consistency scores. Bars are color-coded: green for high-confidence consensus (3+ sources agree, >85% confidence), yellow for ambiguous claims (sources disagree, 50-85% confidence), red for contradicted claims (<50% confidence, substantial evidence against). Overlaid on each bar are source indicators (small colored squares showing which sources support each confidence level) and hover-over details showing source names, dates, and credibility scores.

**Why it matters**: Due diligence must distinguish between high-confidence findings (act on them) and ambiguous claims (flag for investigation). Confidence distributions show exactly where investigation is solid vs. where follow-up is needed.

**How to interpret**: (1) Green bars = act with confidence. (2) Yellow bars = request specialized agent follow-up investigation. (3) Red bars = contradictions flagged for human expert review. (4) Bar width (span from low to high confidence) indicates disagreement severity. (5) Source indicators show which sources are outliers.

**Key takeaways**: (1) Confidence is not binary (yes/no); it's a distribution. (2) Multiple sources create stronger confidence. (3) Contradictions are intelligence signals, not noise. (4) Explicit confidence enables risk-based decision-making.

---

### [Image: timeline-relationship-evolution.svg]
**Semantic Description**: Interactive timeline showing evolution of relationships over time. Horizontal axis represents time (5-10 year span); vertical axis shows relationship entities. Connections between entities appear/disappear as relationships form and dissolve. For example: "Company A" and "Company B" have no connection (gap on timeline), then acquire (connection appears in 2020), relationship strengthens (edge thickness increases 2020-2022), supplier crisis causes drop in relationship (thickness decreases), relationship ends (connection vanishes in 2024). Timeline reveals sudden jumps (acquisitions), gradual buildup (growing partnerships), and abrupt terminations (conflicts, bankruptcies). Color indicates relationship health: green for growing, yellow for stable, red for declining, gray for terminated.

**Why it matters**: Relationships change over time. Static network visualization misses the story. Timeline visualization reveals the business narrative: growth trajectories, crises, partnerships, divorces.

**How to interpret**: (1) Sudden thick connection appearance = acquisition or strategic partnership—triggers investigation of terms. (2) Growing then declining relationship = typical business cycle or sign of stress. (3) Connections to entities that later failed = bankruptcy contagion risk. (4) Patterns of similar entities being replaced sequentially = supplier switching (normal) vs. forced transitions (stressful).

**Key takeaways**: (1) Relationship evolution is a risk signal. (2) Timeline context is essential. (3) Business relationships tell stories. (4) Visual narrative is easier to follow than chronological event lists.

---

## Compliance and Regulatory Visualizations

### [Image: nvis2-supply-chain-risk-heat-map.png]
**Semantic Description**: Grid-based heat map showing NIS2 supply-chain risk. Rows are critical infrastructure operators; columns are their top-tier suppliers; cells show risk score (0-100) derived from: supplier financial health (solvency ratio), geopolitical exposure (ownership by hostile-state actors), supply criticality (what percentage of buyer's operations depends on this supplier), and substitutability (how easily can supplier be replaced). Heat-map coloring: green (<25) acceptable, yellow (25-50) monitor, orange (50-75) mitigate, red (>75) reduce immediately. Each cell is clickable; hover-over shows component breakdown (e.g., "Financial risk 20, geopolitical risk 60, criticality 80 → total 72"). Suppliers appearing in red cells across multiple operators are critical infrastructure nodes; their failure cascades across the economy.

**Why it matters**: NIS2 regulations require supply-chain risk assessment. Heat maps enable rapid identification of critical vulnerabilities and show which suppliers warrant diversification investment.

**How to interpret**: (1) Red cells = immediate mitigation required. (2) Cell patterns across rows = which operators share risk exposure (clustered risk). (3) Supplier columns that are entirely red = critical single-point-of-failure nodes. (4) New suppliers entering left side of chart = risk introduction opportunity. (5) Risk trends over time (chart refreshed monthly) show mitigation effectiveness.

**Key takeaways**: (1) Supply-chain risk is networked. (2) Some suppliers are systemic risks. (3) Diversification is risk mitigation. (4) Quantification enables regulatory compliance demonstration.

---

### [Image: cer-critical-infrastructure-dependency-graph.png]
**Semantic Description**: Network visualization of Czech critical infrastructure (energy, telecommunications, water, healthcare) showing dependencies between operators. Nodes are infrastructure operators; edges represent dependencies ("A depends on B for X service"). Node size represents criticality ranking (larger = more critical to national infrastructure). Node color indicates sector: blue for energy, red for telecom, green for water, orange for healthcare. Edge thickness shows dependency strength: thick edges = critical dependency (loss would cause cascade failure), thin edges = non-critical dependency. The visualization overlays geopolitical risk coloring on nodes: safe jurisdictions (green), neutral (yellow), higher-risk jurisdictions (orange), sanctioned jurisdictions (red). Any red node has outbound edge to Czech critical infrastructure represents a regulatory compliance risk. The graph enables rapid identification of which critical infrastructure operators are at risk from hostile-state supply-chain penetration.

**Why it matters**: CER (Czech Republic Critical Enterprise Resilience) regulations require critical infrastructure to identify and mitigate foreign control risks. This visualization provides evidence that assessments were thorough and risks were quantified.

**How to interpret**: (1) Large red nodes (critical + foreign control risk) = priority remediation. (2) Cascading dependencies (A depends on B, B depends on C, C is foreign-controlled) = secondary risk exposure. (3) Absence of alternative suppliers (single outbound edge from dependent node) = single-point-of-failure. (4) Edge colors (current, historical, planned) show risk trajectory.

**Key takeaways**: (1) Infrastructure is interdependent. (2) Foreign control of suppliers is cascading risk. (3) Single points of failure are systemic vulnerabilities. (4) Graph analysis identifies resilience gaps.

---

## Statistical and Distributional Visualizations

### [Image: monte-carlo-ownership-scenarios.png]
**Semantic Description**: Stacked probability distribution showing results of Monte Carlo simulation over 10,000 plausible ownership scenarios. X-axis shows ownership percentage (0-100% for specific individual or entity); Y-axis shows frequency (how many of 10,000 scenarios had that ownership percentage). The distribution is typically multi-modal when sources disagree; for example: 6,200 scenarios (62%) have Individual A with 65-75% ownership (high-credibility sources agree), 2,100 scenarios (21%) have Individual B with 51-60% ownership (alternative hypothesis from lower-credibility sources), 1,700 scenarios (17%) have ownership distributed (small-percentage sources). The visualization includes shaded confidence intervals: darker shading = high confidence, lighter shading = low confidence. Investigators read it as: "There's 78% confidence Individual A is true beneficial owner, but 22% probability of alternative interpretations — warrants follow-up on lower-confidence sources."

**Why it matters**: Monte Carlo reasoning produces probabilistic answers, not deterministic answers. Visualization makes probabilities clear and enables risk-based decision-making.

**How to interpret**: (1) Peak of distribution = most likely scenario. (2) Width of distribution = uncertainty degree (narrow = confident, wide = highly ambiguous). (3) Secondary peaks = rival hypotheses with non-negligible probability. (4) Tail behavior = implausible-but-possible scenarios. (5) Shift in distribution over time = evidence converging toward new hypothesis.

**Key takeaways**: (1) Uncertainty is explicit, not hidden. (2) Probability distributions are more informative than point estimates. (3) Multiple plausible scenarios guide investigation priorities. (4) Simulation-based reasoning handles complex evidence integration.

---

### [Image: source-credibility-matrix.png]
**Semantic Description**: Matrix visualization showing credibility (y-axis, 0-100%) vs. coverage (x-axis, number of entities covered) for all 128 OSINT sources. Each source is a bubble; bubble size represents data recency (larger = more recently updated). Bubble color indicates source type: government registries (blue, typically high credibility), industry databases (green, medium credibility), news sources (orange, lower credibility for facts, higher for signals), social media (red, very low credibility but high coverage). The visualization reveals the source credibility-coverage tradeoff: government registries have high credibility but limited coverage (e.g., Czech Business Register covers Czech companies only); international news sources have high coverage but lower credibility. Investigators use the matrix to understand which sources to prioritize (upper right = ideal: high credibility + high coverage) and which claims need corroboration.

**Why it matters**: OSINT quality is source-dependent. Source credibility matrix is transparency mechanism: it shows investigators exactly how much to trust each finding based on which sources support it.

**How to interpret**: (1) Upper-right bubbles = trust heavily; lower-left bubbles = verify with additional sources. (2) Bubble color patterns reveal source gaps (e.g., no high-credibility sources for specific entity type). (3) Recency (bubble size) matters: old sources require data refresh. (4) Source clustering (multiple similar credibility/coverage) provides corroboration; isolated sources are suspect.

**Key takeaways**: (1) OSINT sources are heterogeneous in credibility. (2) Coverage varies by entity type and geography. (3) Source transparency enables trust. (4) Complementary sources provide best results.

---

## Concept and Architecture Diagrams

### [Image: architecture-4-layer-stack.png]
**Semantic Description**: Architectural diagram showing Prismatic's four-layer stack: (1) Bottom layer—Storage (KuzuDB graphs, PostgreSQL transactional data, Meilisearch indices, Redis caches); (2) Second layer—OSINT Orchestration (128+ source adapters, entity resolution, relationship fusion); (3) Third layer—Intelligence Reasoning (topology analysis, epistemic systems, propagation engine, Monte Carlo sampling, bifurcation detection); (4) Top layer—User Interfaces (LiveView investigator UI, REST/GraphQL APIs, export plugins). Arrows show data flow: sources → adapters → graph → reasoning engines → APIs/UI. Color coding: blue for storage, green for ingestion, yellow for reasoning, red for interfaces. The diagram emphasizes that Prismatic is a complete end-to-end system, not a point solution; each layer builds on the layer below.

**Why it matters**: Architectural diagrams help stakeholders understand system scope, integration points, and where customization/extension happens. This diagram justifies why Prismatic is more than an OSINT tool or a graph database—it's a complete reasoning platform.

**How to interpret**: (1) Identify which layer addresses your need (e.g., if building a custom data source, you extend layer 2). (2) Understand data flow direction (always bottom-up); cached/indexed data enables lower latency at higher layers. (3) Recognize that each layer is replaceable (e.g., use different graph database while keeping rest of stack intact). (4) Note that layers are independent (a new OSINT source doesn't require reasoning engine updates).

**Key takeaways**: (1) Layered architecture enables modularity. (2) Each layer has specific responsibilities. (3) Data flows upward through value-add stages. (4) Platform is extensible at every layer.

---

### [Image: agent-coordination-flowchart.png]
**Semantic Description**: Process flow diagram showing how Prismatic orchestrates 552 agents. Starting at top: investigator submits high-level goal (e.g., "Perform M&A due diligence on Company X"). Goal is decomposed by meta-agent into 15-30 specific subtasks (entity ingest, topology analysis, beneficial owner tracing, sanctions screening, litigation research, supply-chain analysis). Subtasks are distributed to specialized agents (each assigned 1-3 agents; color-coded by agent type: OSINT agents blue, analysis agents green, integration agents yellow). Agents execute in parallel; each produces findings (facts, confidence scores, source citations). Findings are collected by integration layer, which detects conflicts (red flags when agents produce contradictory findings), resolves conflicts (triggers specialized arbitration agents), and compiles final report. Report is reviewed by human investigator; if ambiguities remain, investigator requests focused investigation by specific agent, which re-runs with additional parameters.

**Why it matters**: Agent orchestration is Prismatic's distinguishing characteristic. Diagram shows it's not chaos (552 independent agents); it's structured parallelism with automatic conflict resolution.

**How to interpret**: (1) Entry point (investigator goal) defines scope. (2) Decomposition creates independent subtasks (enables parallelism). (3) Agent type selection (which agent gets which task) is rule-based; metadata annotations on agents enable automatic assignment. (4) Parallel execution (all agents running simultaneously) is why Prismatic is 3-5x faster than manual investigation. (5) Conflict resolution layer ensures output consistency.

**Key takeaways**: (1) Agent orchestration is structured, not ad-hoc. (2) Parallelism is core to speed. (3) Conflict resolution is automated and auditable. (4) System degrades gracefully (if one agent fails, others compensate).

---

## User Experience and Feature Visualizations

### [Image: dashboard-evidence-chain-widget.png]
**Semantic Description**: Interactive widget showing evidence chain for a specific claim (e.g., "Company A owns Company B"). Widget displays: (1) headline claim with confidence percentage in large text (87% confident), (2) supporting evidence listed as cards: "Czech Business Register — 51% stake, registered 2024-01-15, credibility 95%" (green card), "EU transparency register — voting rights consistent with 51%, registered 2024-03-01, credibility 90%" (green card), (3) contradicting evidence listed below: "Forum post claims Company C has control, date 2024-02-20, credibility 15%" (red card). Widget includes "Request investigation" button (triggers agent re-investigation with additional parameters) and "Flag for review" button (adds to investigator's task list). Expand/collapse controls show/hide source links and let users dive into original documents.

**Why it matters**: Investigator confidence in findings depends on evidence transparency. This widget proves that Prismatic findings are sourced, not magical LLM hallucinations.

**How to interpret**: (1) Green cards = trust heavily; red cards = note as alternative interpretation. (2) Card count and credibility scores show evidence strength. (3) Presence of contradicting evidence is healthy (shows platform not suppressing dissent). (4) Request investigation button enables iterative refinement.

**Key takeaways**: (1) Transparency builds confidence. (2) Source citations are essential. (3) Contradictions are data points, not errors. (4) Interactive investigation is more effective than static reports.

---

### [Image: live-investigation-progress-bar.png]
**Semantic Description**: Real-time progress indicator showing active investigation status. Horizontal bar shows stages: Ingest (25%), Topology (60%), Epistemics (100%), Resolution (15%), Export (0%). Each stage shows: elapsed time, agents active, findings count. "Ingest" shows "3 min elapsed, 12 agents querying sources, 847 entities collected so far." Progress updates in real-time as agents complete work; investigators see status without page refresh (LiveView updating automatically every 2 seconds). Alerts appear if agent fails (e.g., "OSINT source X timed out — retrying; no data loss") or if conflict detected (e.g., "Ownership contradiction detected between sources Y and Z — flagged for resolution agent"). Estimated completion time updates dynamically.

**Why it matters**: Investigations are not instant. Progress visualization keeps users informed and builds confidence that platform is working even when user is not interacting with it.

**How to interpret**: (1) Active stage is the bottleneck. (2) Agent count shows parallelism degree (higher = faster completion). (3) Finding count growth rate indicates progress (stalled growth = check agent failures). (4) Estimated completion time helps plan next steps. (5) Alerts trigger immediate attention if failures occur.

**Key takeaways**: (1) Real-time feedback is essential for user confidence. (2) Transparency into parallelism shows system power. (3) Failures are communicated immediately. (4) Progress tracking enables workload planning.

---

## Summary Metrics

Total visualizations documented: 15 major visualization types, each serving distinct analytical purpose.

- **Topological visualizations** (4): Network graphs, property graphs, propagation graphs
- **Financial visualizations** (3): Waterfall, tree, timeline
- **Analytic visualizations** (4): Confidence distributions, source credibility, risk heat maps, scenario probabilities
- **Architectural visualizations** (2): Layer stack, agent orchestration
- **UX visualizations** (2): Evidence chains, progress tracking

**Cross-cutting semantic properties**:
- All visualizations include interactive elements (hover for detail, click to drill down, expand/collapse for hierarchy)
- All visualizations use consistent color coding (green = low risk/trusted, yellow = caution, orange = elevated risk, red = high risk/untrustworthy)
- All visualizations are responsive and zoom-able for accessibility
- All visualizations provide text-only alternative (for screen readers and LLM consumption)

