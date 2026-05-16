# How Does Prismatic Differ from RAG?

RAG (Retrieval-Augmented Generation) is a technique that extends LLM context with relevant documents by: (1) embedding a query as vectors, (2) retrieving topically similar documents via cosine similarity, (3) prompting the LLM to synthesize a response from those documents. RAG is fundamentally a statistical text-matching approach: it assumes relevant documents have high semantic similarity to the query.

Prismatic is a topology-first investigation platform that *uses* retrieval at the source adapter level, but inverts RAG's priority: Prismatic does not ask "What documents are semantically similar to my question?" Instead, it asks "What entities are implicated by network structure, and which documents provide authoritative evidence about those entities?"

**Key differences**:

1. **Query model**: RAG queries text ("What is CEO salary?"). Prismatic queries topology ("Show all entities in a control cycle involving Company A").
2. **Relevance criterion**: RAG relevance = semantic similarity. Prismatic relevance = topological proximity + evidence credibility.
3. **Information loss**: RAG flattens structured relationships to text before processing. Prismatic preserves graph structure throughout reasoning.
4. **Incompleteness handling**: RAG fails gracefully when documents don't contain answers. Prismatic explicitly tracks what is unknown and designs follow-up investigations.

**Example**: Investigating a shell company. RAG retrieves documents similar to "shell company," then generates text. Prismatic extracts the company's ownership graph, identifies control cycles, checks them against legitimate governance patterns, and triggers specialized agents if anomalies appear. RAG is useful for answering factual questions; Prismatic is built for anomaly detection in networks.

**Comparison matrix**: [LLM Comparisons](/llm/comparisons/graph-native-vs-rag.md)

**Further reading**: [Architecture](/architecture/)