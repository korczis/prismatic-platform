# How Does Prismatic Integrate Fragmented Data?

Real-world investigations have data scattered across 10-50+ sources: company registries, court records, financial databases, OSINT feeds, internal data (files uploaded by users), third-party databases (sanctions, PEPs, industry directories). These sources rarely speak the same schema or use consistent identifiers.

Prismatic integrates fragmented data through three layers:

**Layer 1 — Source Adapters** (128+ implemented): Each source has a plug-in adapter that: (1) queries its native API or database, (2) normalizes results to Prismatic schema (entity types, relationship types, confidence metadata), (3) maps external identifiers to Prismatic's canonical entity IDs. A Czech Business Register adapter returns company records and normalizes them to Prismatic's "Company" entity type with standard fields (name, IČO, registration date, ownership relationships).

**Layer 2 — Entity Resolution**: When data from multiple sources describes the same real-world entity using different identifiers or names, Prismatic resolves them to a single canonical record. This uses fuzzy matching (Levenshtein distance on names), identifier linking (e.g., EU VAT ID maps to Czech IČO), and temporal alignment (founding dates must match). The result is a deduplicated graph.

**Layer 3 — Relationship Fusion**: When multiple sources claim the same relationship (e.g., "Company A owns Company B") with different details (percentage: 100% vs 51%), Prismatic: (1) assigns credibility scores to each source, (2) uses Bayesian inference to estimate the true relationship property (Posterior probability that ownership is 100% = 67%, given evidence from three sources), (3) flags discrepancies for human review.

**Practical example**: Investigating a target company uncovers 47 entities claiming various relationships. Sources include: Czech Business Register (authoritative), European Court of Justice rulings (authoritative for specific claims), LinkedIn (high confidence for people, lower for corporate relationships), online forums (low confidence). Prismatic internalizes all 47 entities, traces which sources claim each relationship, builds a merged graph weighted by source credibility, and produces findings like: "87% confident Entity A controls Company X, based on registry evidence + court filings; conflicting claim from Entity B (1 forum source) — flagged but low confidence."

**Further reading**: [OSINT at Scale](/docs/answers/12-osint-at-scale.md) | [Architecture](/architecture/)