# Explain Propagation Analysis

Propagation analysis is the mathematical study of how properties, constraints, and anomalies cascade through a network. Starting from an observation at one node (e.g., "Entity A is sanctioned"), propagation analysis computes forward: which other nodes are affected? Which paths transmit the property? Where does propagation terminate?

In graph terms, propagation analysis computes reachability: from a source node, follow edges of specified types (ownership, control, beneficial interest, related-party transaction) and tag all reachable nodes as implicated. More sophisticated propagation applies rules: "If X owns Y and Y owns Z, then X has effective control over Z" — rules that express business and regulatory logic as graph operations.

Prismatic implements propagation analysis across multiple domains:

**Sanctions Propagation**: A sanctioned entity is identified. Propagation analysis backward-traces all entities that have supplied, financed, or owned it. Forward-traces all entities that depend on it. The result is a zone of exposure risk extending 3-5 hops through the network.

**Beneficial Owner Propagation**: Starting from a target company, propagation analysis traces all ownership paths to their ultimate human beneficiaries, unwinding through shell companies, trusts, and opaque structures. Regulators require this for KYC compliance; topology intelligence makes it computable.

**Fraud Pattern Propagation**: When one entity in a network is identified as fraudulent, propagation analysis identifies which other entities in that network are likely compromised by association, which contracts are suspect, and which financial flows may be fabricated.

**Liability Propagation**: In corporate structures, liabilities can propagate upward through ownership chains or sideways through guarantees. Topology intelligence traces these, ensuring due diligence teams do not miss contingent liabilities hidden in subsidiary structures.

**Strength**: Propagation is deterministic and fully auditable — every claim connects back to an explicit graph path and documented rule.

**Further reading**: [Topology Intelligence](/docs/answers/02-topology-intelligence.md) | [Bifurcation Intelligence](/docs/answers/04-bifurcation-intelligence.md)