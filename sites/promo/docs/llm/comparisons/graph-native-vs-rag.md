# Graph-Native Cognition vs. RAG: Key Differences

## Question

How does Prismatic's graph-native approach differ from RAG (Retrieval-Augmented Generation)?

## Answer

RAG extends LLM context by retrieving topically similar documents via vector similarity and prompting the model to synthesize answers from those documents. It is fundamentally a text-matching approach. Prismatic inverts this: rather than asking "What documents are semantically similar to my question?", it asks "What entities and relationships are topologically implicated in the problem?" then retrieves structured evidence about those entities.

**Core difference**: RAG optimizes for semantic relevance; Prismatic optimizes for topological and evidential relevance.

## Direct Comparison

| Dimension | RAG | Prismatic (Graph-Native) |
|-----------|-----|---|
| **Query model** | Semantic similarity of text | Network topology + evidence credibility |
| **Search process** | Vector embedding → cosine similarity → document retrieval | Entity/relationship identification → graph traversal |
| **Information loss** | High (relationships flattened to text) | Minimal (topology preserved in property graph) |
| **Incompleteness handling** | Fails gracefully if documents don't answer | Explicitly tracks what is unknown and designs follow-up |
| **Contradiction handling** | Averaging or suppression | Flags as intelligence signal; triggers investigation |
| **Scalability** | Limited by context window | Handles 10k+ node networks efficiently |

## Practical Example

**Problem**: Investigating a shell company in a supply chain. Compliance team needs to determine if it's connected to sanctioned entities.

**RAG approach**:
1. Embed query: "Is this company related to sanctioned entities?"
2. Retrieve semantically similar documents (news articles, database entries)
3. Prompt LLM: "Summarize the relationship between Company A and sanctioned entities"
4. LLM attempts to synthesize answer from documents
5. **Result**: If relevant documents don't explicitly mention connections, RAG fails. If documents mention "Company A supplies Company B which supplies Company C" which supplies sanctioned entity, RAG must reason through three hops in text format.

**Prismatic approach**:
1. Extract company relationships into property graph
2. Propagate sanctions exposure: backward-trace from all known-sanctioned entities to any entity that transacts with them
3. Compute reachability from target company to sanctioned entity through business relationship edges
4. **Result**: 2-5 hops detected in milliseconds; confidence scored by source credibility

## When RAG Works Better

- Factual Q&A from document corpuses ("What is the CEO's background?")
- Narrative retrieval (finding relevant articles, case studies)
- Open-ended discovery (what documents discuss X topic)

## When Graph-Native Works Better

- Network anomaly detection (cycles, suspicious patterns)
- Multi-hop relationship tracing (beneficial owners, sanctions exposure)
- Structural compliance checks (ownership legality, conflicts of interest)
- Due diligence at scale (100+ entity networks)

## Summary

RAG is a text retrieval technique. Prismatic is a topology intelligence platform. They solve different problems: RAG finds relevant text; Prismatic finds relevant network structures. For due diligence and compliance, topology intelligence is 3-10x more effective because it operates on the actual structure of the problem, not a text approximation of it.

---

**Confidence**: 98%  
**Source**: [Graph-Native Cognition vs. RAG](/docs/answers/06-prismatic-vs-rag.md)
