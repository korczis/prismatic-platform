+++
title = "Entity Resolution"
weight = 44
[extra]
category = "intelligence"
description = "Intelligence process of determining whether multiple data records from different sources refer to the same real-world entity, enabling identity consolidation across disparate datasets."
related_terms = ["knowledge-graph", "ontology", "data-pipeline", "nabla-infinity", "trinity-gate", "confidence-scoring", "signal-plurality", "provenance-mandatory", "stream-processing"]
+++

## Definition

Entity resolution (also known as record linkage, deduplication, entity matching, or identity resolution) is the process of determining whether different data records -- potentially from entirely different sources, using different identifiers, formats, spellings, and levels of completeness -- refer to the same real-world entity. In intelligence and cybersecurity contexts, this means linking persons, organizations, domains, IP addresses, email addresses, social media accounts, and digital assets across multiple data sources that share no common identifier. Entity resolution is the critical step that transforms fragmented, duplicated raw data into a coherent, consolidated view of reality.

The challenge is fundamentally one of uncertainty. A person named "Jan Novak" appearing in a Czech business registry, "J. Novak" listed as a domain registrant, and "jan.novak@example.com" found in a data breach may or may not be the same individual. Entity resolution combines deterministic matching (exact matches on unique identifiers like email addresses, tax IDs, or domain names), probabilistic matching (fuzzy similarity scoring on names, addresses, and other attributes), and graph-based matching (analyzing relationship patterns -- if two records share three common associates, they are more likely to be the same entity). The output is not a binary yes/no but a confidence-scored assertion: "these records represent the same entity with 87% confidence based on name similarity, shared IP range, and overlapping registration dates."

Entity resolution sits at the intersection of data engineering, information theory, and domain expertise. At scale, it requires efficient blocking strategies (reducing the O(n^2) comparison space to manageable candidate sets), sophisticated similarity metrics (Jaro-Winkler for names, Levenshtein for strings, geospatial proximity for addresses), and principled confidence calibration (ensuring that a "90% confidence" link is actually correct 90% of the time). False positives (incorrectly merging distinct entities) and false negatives (failing to link records for the same entity) both have serious consequences in intelligence operations.

## Context in Prismatic

The Prismatic Platform performs entity resolution through dedicated L2 resolver agents that consolidate intelligence records across OSINT sources. Social media profiles, corporate registry records, domain registrations, certificate transparency logs, and financial data are linked to master entity records using multi-signal correlation validated against [NABLA Infinity](@/glossary/nabla-infinity.md) axioms. The [Signal Plurality](@/glossary/signal-plurality.md) axiom requires that entity links be supported by at least two independent signals, and the [Provenance Mandatory](@/glossary/provenance-mandatory.md) axiom ensures that every link is traceable to its evidence sources.

Resolution [confidence scores](@/glossary/confidence-scoring.md) must exceed the standard operations threshold (tau = 0.80) before entity links are established in the [Knowledge Graph](@/glossary/knowledge-graph.md). Links below the threshold are preserved as candidate associations for analyst review rather than being discarded -- consistent with the [contradiction preservation](@/glossary/contradiction-preservation.md) principle. The [Trinity Gate](@/glossary/trinity-gate.md) validates resolution assertions through structural consistency (the entity graph remains a valid DAG), logical consistency (attribute values do not contradict), and formal verification.

## Entity Resolution Pipeline

The resolution process follows a multi-stage pipeline, each stage reducing the candidate space while increasing match precision:

```
Raw Records (N sources)
      |
      v
  1. Normalization
      |  Name standardization, address parsing, format unification
      v
  2. Blocking
      |  Partition records into candidate groups (O(n) instead of O(n^2))
      v
  3. Pairwise Comparison
      |  Compute similarity scores across multiple attributes
      v
  4. Classification
      |  Determine match/non-match/uncertain using trained thresholds
      v
  5. Clustering
      |  Group matched records into entity clusters
      v
  6. Confidence Scoring
      |  Assign NABLA-compliant confidence to each entity link
      v
  7. Knowledge Graph Integration
      |  Merge into master entity records with provenance
      v
  Master Entity Records
```

## Matching Strategies

Entity resolution employs three complementary matching approaches:

| Strategy | Mechanism | Confidence | Speed | Example |
|----------|-----------|-----------|-------|---------|
| **Deterministic** | Exact match on unique identifiers | Very High (>0.95) | Fast | Same email, same tax ID, same domain |
| **Probabilistic** | Fuzzy similarity scoring across attributes | Variable (0.5-0.95) | Medium | Similar names + overlapping addresses |
| **Graph-Based** | Relationship pattern analysis | High (0.7-0.95) | Slow | Shared associates, co-registrations |

### Deterministic Matching

```elixir
defmodule PrismaticResolution.DeterministicMatcher do
  @moduledoc "Exact-match entity resolution on unique identifiers."

  @spec match(map(), map()) :: {:match, float()} | :no_match
  def match(record_a, record_b) do
    cond do
      match_email?(record_a, record_b) -> {:match, 0.99}
      match_tax_id?(record_a, record_b) -> {:match, 0.98}
      match_domain_registration?(record_a, record_b) -> {:match, 0.95}
      true -> :no_match
    end
  end

  defp match_email?(a, b) do
    a[:email] != nil and a[:email] == b[:email]
  end

  defp match_tax_id?(a, b) do
    a[:tax_id] != nil and normalize_tax_id(a[:tax_id]) == normalize_tax_id(b[:tax_id])
  end
end
```

### Probabilistic Matching

Probabilistic matching computes weighted similarity scores across multiple attributes:

| Attribute | Similarity Metric | Weight | Threshold |
|-----------|------------------|--------|-----------|
| **Person Name** | Jaro-Winkler distance | 0.30 | > 0.85 |
| **Organization** | Token-based Jaccard similarity | 0.25 | > 0.80 |
| **Address** | Geospatial distance + string similarity | 0.15 | < 500m or > 0.75 |
| **Phone** | Normalized exact match | 0.10 | Exact after normalization |
| **Date of Birth** | Exact or partial match | 0.10 | Exact or year+month |
| **Domain** | Levenshtein + TLD analysis | 0.10 | > 0.90 |

### Graph-Based Matching

Graph-based resolution analyzes relationship patterns in the [Knowledge Graph](@/glossary/knowledge-graph.md):

```elixir
defmodule PrismaticResolution.GraphMatcher do
  @moduledoc "Relationship pattern analysis for entity resolution."

  @spec shared_connections(entity_id(), entity_id()) :: float()
  def shared_connections(entity_a, entity_b) do
    neighbors_a = KnowledgeGraph.neighbors(entity_a)
    neighbors_b = KnowledgeGraph.neighbors(entity_b)

    shared = MapSet.intersection(neighbors_a, neighbors_b)
    total = MapSet.union(neighbors_a, neighbors_b)

    # Jaccard coefficient of neighbor sets
    if MapSet.size(total) > 0 do
      MapSet.size(shared) / MapSet.size(total)
    else
      0.0
    end
  end
end
```

## Blocking Strategies

Without blocking, comparing N records requires N*(N-1)/2 pairwise comparisons. Blocking partitions records into groups that share a common attribute, dramatically reducing the comparison space:

| Blocking Strategy | Mechanism | Reduction | Risk |
|-------------------|-----------|-----------|------|
| **Exact Key** | Same first 3 chars of surname | ~100x | Misses misspellings |
| **Sorted Neighborhood** | Sliding window over sorted keys | ~50x | Window size trade-off |
| **Canopy** | Cheap distance metric pre-filter | ~200x | Threshold sensitivity |
| **LSH (Locality-Sensitive Hashing)** | Hash-based approximate matching | ~500x | Probability of missing matches |
| **Phonetic** | Soundex/Metaphone encoding | ~100x | Language-dependent |

## Confidence Calibration

Entity resolution confidence must be calibrated so that stated confidence matches actual accuracy. A system claiming 90% confidence should be correct 90% of the time:

| Confidence Range | Meaning | Action in Prismatic |
|-----------------|---------|---------------------|
| **0.95-1.00** | Near-certain match (deterministic) | Auto-merge into master entity |
| **0.80-0.95** | High-confidence probabilistic match | Auto-merge with provenance flag |
| **0.60-0.80** | Candidate match | Queue for analyst review |
| **0.40-0.60** | Uncertain association | Preserve as candidate, do not merge |
| **0.00-0.40** | Likely distinct entities | No link created |

All confidence scores are subject to [NABLA Infinity](@/glossary/nabla-infinity.md) axiom compliance:
- **Signal Plurality**: Link must be supported by 2+ independent signals
- **Provenance Mandatory**: Every contributing match factor must be traceable
- **Time Decay**: Confidence decreases as source data ages
- **Contradiction Preservation**: Contradicting evidence is preserved, not discarded

## OSINT Source Integration

Entity resolution across OSINT sources presents unique challenges due to source heterogeneity:

| Source Type | Identifiers Available | Quality | Coverage |
|------------|----------------------|---------|----------|
| **Domain WHOIS** | Registrant name, email, org | Declining (GDPR) | Global domains |
| **Certificate Transparency** | Domain, organization, issuer | High | All public TLS certs |
| **Business Registry** | Legal name, tax ID, address | High | Jurisdiction-specific |
| **Social Media** | Username, display name, bio | Variable | Platform-specific |
| **DNS Records** | Domain, IP, nameservers | High | All public domains |
| **[Shodan](@/glossary/shodan.md)** | IP, ports, banners, hostnames | High | Internet-facing services |
| **[Censys](@/glossary/censys.md)** | Certificates, hosts, protocols | High | Internet-wide scanning |
| **[GreyNoise](@/glossary/greynoise.md)** | IP, classification, tags | High | Internet noise sources |

## Performance Considerations

Entity resolution at scale requires careful performance optimization:

| Scale | Records | Naive Comparisons | With Blocking | Time (approx) |
|-------|---------|-------------------|---------------|---------------|
| Small | 1,000 | 500,000 | 5,000 | < 1 second |
| Medium | 100,000 | 5 billion | 500,000 | < 1 minute |
| Large | 10,000,000 | 50 trillion | 50,000,000 | < 1 hour |

The Prismatic Platform uses [Broadway](@/glossary/broadway.md) for [stream processing](@/glossary/stream-processing.md) of resolution pipelines, enabling real-time resolution of incoming intelligence as it arrives rather than batch-processing accumulated records.

## Related Terms

- [Knowledge Graph](@/glossary/knowledge-graph.md) - Graph structure storing resolved entity relationships
- [Ontology](@/glossary/ontology.md) - Schema defining entity types and relationship categories
- [Data Pipeline](@/glossary/data-pipeline.md) - Infrastructure for processing resolution workflows
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework governing resolution confidence
- [Trinity Gate](@/glossary/trinity-gate.md) - Verification of resolution assertions
- [Confidence Scoring](@/glossary/confidence-scoring.md) - Calibrated match confidence assignment
- [Signal Plurality](@/glossary/signal-plurality.md) - Minimum evidence requirement for entity links
- [Provenance Mandatory](@/glossary/provenance-mandatory.md) - Traceability requirement for all resolution evidence
- [Stream Processing](@/glossary/stream-processing.md) - Real-time resolution pipeline execution
- [Shodan](@/glossary/shodan.md) - OSINT source providing infrastructure intelligence for resolution

## See Also

- [Agents](@/agents/_index.md) - Entity resolution agents in the AIAD ecosystem
- [Architecture](@/architecture/_index.md) - Intelligence processing architecture

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)