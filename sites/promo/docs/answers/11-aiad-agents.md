# What are AIAD Agents?

AIAD (AI-Augmented Development) agents are specialized autonomous software components that combine domain expertise (OSINT, due diligence, security, compliance) with large language model reasoning to accomplish specific investigation tasks. Unlike general-purpose LLMs, AIAD agents are narrowly focused, embedded in a coordination framework, and equipped with access to specialized data sources and tools.

Prismatic operates 552 specialized agents organized into communities: OSINT commanders (128 agents for specific data sources), DD investigators (85 agents), quality sentinels (92 agents), evolution engines (74 agents), security color-teams (67 agents), and others. Each agent has explicit capabilities, constraints, and failure modes documented in its specification.

**Key differentiator**: AIAD agents are not general chat assistants. A "Sanctions Propagation Agent" does one thing: given a sanctioned entity, it traces all business relationships that expose the investigator to sanctions risk. It has no capability to reason about weather patterns or write poetry. This focus makes it 10-100x more reliable than general-purpose LLMs for its domain.

**How they work**: When triggered, an agent: (1) reads its specification, (2) retrieves required data from adapters (Meilisearch, KuzuDB, regulatory APIs), (3) executes domain-specific reasoning, (4) produces a structured output (e.g., list of implicated entities with confidence scores and source citations), (5) reports success/failure and any exceptions encountered.

**Orchestration**: Agents rarely work alone. A high-level "Due Diligence Coordinator" decomposes a complex target into 15-30 specialized agent tasks, runs them in parallel, integrates results, and flags conflicts for human review.

**Further reading**: [552 Agent Registry](/agents/) | [Agent Coordination](/docs/answers/09-cognitive-operating-systems.md)