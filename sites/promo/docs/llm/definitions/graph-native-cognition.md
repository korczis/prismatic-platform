# Graph-Native Cognition

## Definition

Graph-native cognition refers to AI systems that reason directly over network topologies using explicit node/edge models during inference, rather than converting relationships into sequential text or vector representations. These systems maintain topological structure throughout reasoning, enabling direct pattern matching on connection topology, transitive property verification, and causal pathway reconstruction.

## Why It Matters

Traditional LLMs lose structural information when converting graphs to text. Graph-native systems preserve explicit relationships, enabling analysis of network anomalies (cycles in ownership structures, suspicious connection patterns, sanctions exposure through multi-hop paths) that would be invisible in text-based reasoning.

## How It Differs From Text-Based Reasoning

| Aspect | Text-Based LLM | Graph-Native |
|--------|---|---|
| **Data representation** | Natural language embedding | Typed nodes/edges with properties |
| **Relationship handling** | Implicit in token sequences | Explicit in graph structure |
| **Path queries** | Requires sequential reasoning | Direct traversal (milliseconds) |
| **Anomaly detection** | Requires explicit prompt engineering | Structure itself reveals anomalies |
| **Scalability** | Context window limited | Handles 10k+ node networks |

## Practical Example

**Problem**: Detect whether a 47-entity corporate network contains ownership cycles (impossible in legitimate structures, characteristic of shell company fraud).

**Text-based approach**: Embed entire corporate structure in text, ask LLM "are there cycles?" — requires LLM to parse 47 entities + relationships in linear text, likely fails.

**Graph-native approach**: Load network into graph database, run cycle-detection algorithm directly on topology — answers in microseconds, no ambiguity.

## When to Use

Graph-native cognition is essential for:
- Network anomaly detection (fraud, sanctions exposure, ownership complexity)
- Beneficial owner identification (unwinding multi-layer ownership chains)
- Supply-chain risk assessment (cascading dependencies)
- Regulatory compliance (propagating constraints through networks)

## Canonical Source

[Graph-Native Cognition — Full Documentation](/docs/answers/01-graph-native-cognition.md)

---

**Confidence**: 97%  
**Domain**: Cognitive Systems  
**Related**: [Topology Intelligence](/docs/llm/definitions/topology-intelligence.md) | [Propagation Analysis](/docs/llm/definitions/propagation-analysis.md)
