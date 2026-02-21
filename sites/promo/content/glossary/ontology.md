+++
title = "Ontology"
weight = 47
[extra]
category = "intelligence"
description = "Formal specification of entity types, properties, and relationships within a domain"
related_terms = ["knowledge-graph", "entity-resolution", "domain-driven-design", "3nl", "belief-graph", "confidence-scoring", "bounded-context", "vector-database"]
+++

## Definition

An ontology is a formal, explicit specification of a shared conceptualization -- it defines the types of entities that exist in a domain, their properties, the relationships between them, and the constraints that govern valid combinations. In philosophy, ontology is the study of what exists; in computer science, an ontology is an engineered artifact that makes a domain's conceptual structure machine-readable and machine-enforceable. Unlike database schemas, which define storage layout, ontologies capture rich semantic relationships including hierarchies (an IP address is a type of network entity), constraints (a certificate must have an issuer), inference rules (if A resolves to B and B hosts C, then A indirectly exposes C), and cardinality (a domain may resolve to multiple IP addresses, but an SSL certificate has exactly one serial number).

The formal ontology tradition in computer science traces to Tom Gruber's 1993 definition: "an explicit specification of a conceptualization." The Web Ontology Language (OWL), built on RDF (Resource Description Framework) and standardized by the W3C, provides the most widely used formalism for ontologies on the semantic web. However, practical ontologies in intelligence and security platforms often use lighter-weight representations -- property graph schemas, Elixir struct hierarchies, or protocol definitions -- that capture the essential type structure without the full complexity of OWL's description logic.

The Prismatic Platform maintains domain ontologies for its intelligence and security assessment functions. These ontologies serve as the schema for the platform's [knowledge graphs](@/glossary/knowledge-graph.md), the classification framework for [entity resolution](@/glossary/entity-resolution.md), and the vocabulary for cross-component communication. They are implemented as Elixir struct hierarchies with protocol implementations in KuzuDB, providing compile-time type checking and runtime semantic validation.

## Ontological Layers

The platform's ontologies are organized in layers, from the most abstract to the most domain-specific:

### Upper Ontology (Foundation Layer)

The upper ontology defines the most general entity types that span all domains:

| Type | Description | Subtypes |
|------|-------------|----------|
| `Entity` | Any identifiable thing | All domain-specific types |
| `TemporalEntity` | Entity with time bounds | Events, observations, assessments |
| `SpatialEntity` | Entity with location | IP addresses, servers, datacenters |
| `Agent` | Entity capable of action | Organizations, users, software agents |
| `Observation` | Recorded fact about an entity | Scan results, DNS records, certificate data |

### Domain Ontologies

Each [bounded context](@/glossary/bounded-context.md) maintains its own domain ontology, defining entity types specific to its problem domain.

#### EASM Ontology (Prismatic Perimeter)

```elixir
# Type hierarchy for External Attack Surface Management
defmodule PrismaticPerimeter.Ontology do
  @moduledoc "EASM domain ontology defining entity types and relationships."

  @entity_types %{
    network: [:domain, :ip_address, :ip_range, :asn],
    cryptographic: [:certificate, :key, :cipher_suite],
    service: [:web_service, :mail_service, :dns_service, :ssh_service],
    organizational: [:organization, :subsidiary, :contact],
    vulnerability: [:cve, :misconfiguration, :exposure]
  }

  @relationship_types %{
    network: [
      {:domain, :resolves_to, :ip_address},
      {:domain, :has_subdomain, :domain},
      {:ip_address, :belongs_to, :ip_range},
      {:ip_range, :announced_by, :asn}
    ],
    hosting: [
      {:ip_address, :hosts, :web_service},
      {:ip_address, :exposes, :service},
      {:service, :uses, :certificate}
    ],
    organizational: [
      {:organization, :operates, :domain},
      {:organization, :owns, :ip_range},
      {:organization, :subsidiary_of, :organization}
    ],
    security: [
      {:service, :vulnerable_to, :cve},
      {:certificate, :issued_for, :domain},
      {:certificate, :signed_by, :certificate}
    ]
  }
end
```

#### OSINT Ontology

The OSINT ontology classifies intelligence sources, their reliability, and the types of information they provide:

| Source Type | Entity Types Produced | Reliability | Refresh Rate |
|-------------|----------------------|-------------|--------------|
| **Active Scanner** | IP, Service, Banner | High (direct observation) | Hours-Days |
| **Passive DNS** | Domain, IP, Resolution | Medium (historical) | Real-time |
| **Certificate Transparency** | Certificate, Domain | High (cryptographic proof) | Real-time |
| **WHOIS** | Organization, Contact, Domain | Medium (self-reported) | Days |
| **BGP** | ASN, IP Range | High (routing fabric) | Minutes |

#### Epistemic Ontology

The epistemic ontology defines the types used in the platform's [belief graph](@/glossary/belief-graph.md) and [epistemic pipeline](@/glossary/epistemic-pipeline.md):

| Type | Description | Properties |
|------|-------------|-----------|
| `Belief` | An assessed proposition | confidence, provenance, timestamp |
| `Evidence` | Supporting or contradicting signal | source, strength, reliability |
| `InferenceRule` | Rule connecting evidence to belief | antecedents, consequent, confidence_transfer |
| `Contradiction` | Two incompatible beliefs | belief_a, belief_b, resolution_status |
| `TrinityVerification` | Verification result from [Trinity Gate](@/glossary/trinity-gate.md) | structural, logical, formal, verdict |

## Ontology-Driven Entity Classification

The ontology serves as the classification framework for incoming data. When an OSINT source returns raw data, the ontology determines how to classify it:

```elixir
defmodule PrismaticPerimeter.Ontology.Classifier do
  @moduledoc "Classify raw observations into ontology entity types."

  def classify(%{type: "host", ip: ip, ports: ports}) do
    {:ok, [
      {:ip_address, %{address: ip}},
      Enum.map(ports, fn port ->
        {:service, %{port: port.port, protocol: port.transport, product: port.product}}
      end)
    ]}
  end

  def classify(%{type: "dns", query: domain, answer: records}) do
    {:ok, [
      {:domain, %{name: domain}},
      Enum.map(records, fn
        %{type: "A", data: ip} -> {:resolves_to, %{domain: domain, ip: ip}}
        %{type: "CNAME", data: target} -> {:has_alias, %{source: domain, target: target}}
        %{type: "MX", data: mx} -> {:mail_handled_by, %{domain: domain, mx: mx}}
      end)
    ]}
  end
end
```

## Three Normal Levels (3NL) Mapping

The platform's [3NL](@/glossary/3nl.md) framework maps directly to ontological layers. Each 3NL level corresponds to a different level of ontological abstraction:

| 3NL Level | Ontological Layer | Content |
|-----------|------------------|---------|
| **Level 1: Data** | Instance level | Raw observations, individual entity instances |
| **Level 2: Information** | Type level | Classified entities, typed relationships |
| **Level 3: Knowledge** | Schema level | Ontological rules, inference patterns, constraints |

This mapping ensures that the platform's intelligence processing pipeline (data collection -> information extraction -> knowledge synthesis) is grounded in a formal ontological framework.

## Ontology Evolution

Ontologies are not static -- they evolve as understanding of the domain deepens and new entity types emerge. The platform manages ontology evolution through versioned schema migrations:

| Evolution Type | Description | Example |
|---------------|-------------|---------|
| **Extension** | Adding new entity or relationship types | Adding `CloudResource` type for cloud asset discovery |
| **Specialization** | Adding subtypes to existing types | Splitting `Service` into `WebService`, `MailService` |
| **Constraint addition** | Adding new validation rules | Requiring all certificates to have an expiry date |
| **Deprecation** | Marking types as superseded | Replacing `Host` with more specific `IPAddress` + `Service` |

```elixir
# Ontology migration: add CloudResource type
defmodule PrismaticPerimeter.Ontology.Migrations.V2 do
  def up do
    add_entity_type(:cloud_resource, %{
      parent: :entity,
      properties: [:provider, :region, :type, :identifier],
      relationships: [
        {:cloud_resource, :belongs_to, :organization},
        {:cloud_resource, :exposes, :service},
        {:domain, :points_to, :cloud_resource}
      ]
    })
  end
end
```

## Inference and Reasoning

Ontologies enable automated inference -- deriving new knowledge from existing facts and ontological rules:

### Transitive Relationships

If Organization A is a subsidiary of Organization B, and Organization B operates Domain X, the ontology can infer that Domain X is indirectly associated with Organization A. This transitive inference reveals attack surface elements that direct queries would miss.

### Type Inheritance

Properties and constraints defined at a parent type automatically apply to subtypes. A rule stating "all Services must have a port number" automatically applies to WebService, MailService, and any future service subtypes.

### Constraint Validation

The ontology defines constraints that can be checked at data ingestion time:

| Constraint | Description | Enforcement |
|-----------|-------------|-------------|
| **Cardinality** | A Certificate has exactly one serial number | Reject duplicates |
| **Type restriction** | RESOLVES_TO only connects Domain to IPAddress | Reject invalid edges |
| **Temporal** | Certificate not_after must be after not_before | Reject invalid dates |
| **Referential** | Every Service must be hosted on an IPAddress | Warn on dangling references |

## Comparison with Database Schemas

| Dimension | Database Schema | Ontology |
|-----------|----------------|----------|
| **Purpose** | Storage layout | Conceptual model |
| **Expressiveness** | Tables, columns, foreign keys | Types, relationships, constraints, inference rules |
| **Hierarchy** | Limited (single table inheritance) | Rich type hierarchies with multiple inheritance |
| **Inference** | None (queries must be explicit) | Automated reasoning from rules |
| **Cross-system** | Tied to specific database | Portable across storage backends |
| **Evolution** | Schema migrations | Ontology versioning with backward compatibility |

The Prismatic Platform bridges both: ontologies define the conceptual model, and database schemas (KuzuDB graph schema, [PostgreSQL](@/glossary/postgresql.md) tables, [Ecto](@/glossary/ecto.md) schemas) implement the storage layout.

## Related Terms

- [Knowledge Graph](@/glossary/knowledge-graph.md) -- Graph database structured according to the ontology
- [Entity Resolution](@/glossary/entity-resolution.md) -- Deduplication guided by ontology entity definitions and matching rules
- [Domain-Driven Design](@/glossary/domain-driven-design.md) -- Design methodology informing ontology boundary decisions
- [Bounded Context](@/glossary/bounded-context.md) -- Scope within which a domain ontology is internally consistent
- [3NL](@/glossary/3nl.md) -- Three Normal Levels framework mapped to ontological layers
- [Belief Graph](@/glossary/belief-graph.md) -- Epistemic graph structured by the epistemic ontology
- [Confidence Scoring](@/glossary/confidence-scoring.md) -- Numeric confidence attached to ontology instances
- [Vector Database](@/glossary/vector-database.md) -- Complementary storage for embedding-based entity similarity
- [Epistemic Pipeline](@/glossary/epistemic-pipeline.md) -- Processing pipeline operating on ontology-typed entities
- [Trinity Gate](@/glossary/trinity-gate.md) -- Verification gate operating on ontologically typed beliefs
- [Attack Surface](@/glossary/attack-surface.md) -- Security domain modeled by the EASM ontology

## See Also

- [Architecture](@/architecture/_index.md) -- Knowledge representation architecture and ontological foundations
- [Technologies](@/technologies/_index.md) -- Ontology implementation technology (KuzuDB, Elixir structs)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)