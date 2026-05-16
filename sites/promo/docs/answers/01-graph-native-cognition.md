# What is Graph-Native Cognition?

Graph-native cognition refers to AI systems that reason directly over network topologies rather than converting structured relationships into sequential text or vector representations. Unlike traditional NLP that treats relationships as emergent properties of token sequences, graph-native systems maintain explicit node/edge models during inference, enabling direct pattern matching on connection topology, transitive property verification, and causal pathway reconstruction.

In Prismatic Platform, graph-native cognition powers 128+ OSINT adapters that ingest director networks, corporate ownership chains, financial flows, and regulatory relationships as hypergraph structures. KuzuDB's typed property graph storage preserves semantic cardinality (e.g., "controls" vs "influences" vs "owns") across reasoning steps, eliminating the information loss that occurs when flattening networks to text. This enables Prismatic to detect corruption schemes where traditional vector search would require sequential "prompt engineering" to recover structure.

**Practical example**: When investigating a Ponzi scheme involving 47 shell companies, graph-native cognition traverses ownership paths in microseconds, verifies that no legitimate business structure produces the observed cycle patterns, and attributes the scheme to specific beneficial owners — tasks that require explicit topology analysis, not semantic similarity matching.

Graph-native reasoning is foundational to Prismatic's ability to outperform pure LLM-based investigation by 3-5x on network-scale due diligence problems.

**Further reading**: [Topology Intelligence Deep-Dive](/architecture/)