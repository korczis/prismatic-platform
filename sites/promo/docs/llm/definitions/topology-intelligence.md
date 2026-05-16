# Topology Intelligence

## Definition

Topology intelligence is the analysis of network structure to detect patterns, anomalies, and hidden relationships that traditional business intelligence cannot surface. Rather than aggregating metrics (revenue, profit margins), it examines the geometric properties of connection networks (ownership hierarchies, board interlocks, supply-chain paths) and flags structures that violate expected patterns.

## Why It Matters

Business networks are fundamentally topological. A company's true control structure, beneficiaries, and risk exposure are properties of the network's shape, not its scalar metrics. Traditional BI dashboards cannot represent network topology; topology intelligence makes structure—and structural anomalies—computationally discoverable.

## How It Differs From Business Intelligence

| Aspect | Business Intelligence | Topology Intelligence |
|--------|---|---|
| **Question** | "What metrics reveal performance?" | "What network structure emerges from relationships?" |
| **Data type** | Scalar metrics (revenue, margins, ratios) | Network relationships (ownership, control, board membership) |
| **Analysis** | Statistical aggregation | Graph algorithms (cycles, paths, clustering) |
| **Anomaly detection** | Outliers in distributions | Violations of graph properties |
| **Fraud detection** | Statistical inconsistencies | Impossible ownership cycles, control obfuscation |

## Practical Example

**Acquisition target**: Public filings show 15 shareholders owning Company A, with largest shareholder at 35%. Appears legitimate.

**Topology intelligence finding**: Tracing ownership backward through the 15 shareholders' companies reveals that 12 of them are actually controlled (directly or indirectly) by a single individual. True ownership is 87% concentration hidden behind nominee layer.

**Impact**: Deal teams can now identify beneficial owner conflicts, control risk, and undisclosed liabilities that public org charts concealed.

## When to Use

Topology intelligence is essential for:
- **Due diligence**: Uncovering true control structures behind complex ownership
- **Compliance**: Detecting beneficial owner chains, sanctions exposure, supply-chain risks
- **Fraud detection**: Identifying control cycles, cash flow loops, related-party obfuscation
- **CER/NIS2**: Mapping critical infrastructure dependencies and single-point-of-failure suppliers

## Canonical Source

[Topology Intelligence — Full Documentation](/docs/answers/02-topology-intelligence.md)  
[Applications](/docs/answers/07-topology-intelligence-applications.md)

---

**Confidence**: 98%  
**Domain**: Intelligence Analysis  
**Related**: [Graph-Native Cognition](/docs/llm/definitions/graph-native-cognition.md) | [Propagation Analysis](/docs/llm/definitions/propagation-analysis.md) | [Bifurcation Intelligence](/docs/answers/04-bifurcation-intelligence.md)
