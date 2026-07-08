# Prismatic Nexus — Sjednocená resoluce entit (`prismatic_nexus`)

## 🇨🇿 Manažerské shrnutí

Tato aplikace je Unified Entity Resolution engine pro Prismatic Platform. Poskytuje kanonický entitní model s plným provenance trackingem, deterministickou identity generation, a evidence chain managementem. Slouží jako single source of truth pro všechny entity objevené napříč 127+ OSINT adaptéry.

V praxi: každá entita (osoba, společnost, doména, IP adresa, email, telefon, dokument, asset, event) má kanonickou reprezentaci s SHA-256 deterministickou ID generací. Stejné inputs vždy produkují stejnou ID bez ohledu na pořadí klíčů. Evidence chain sleduje provenance — kdo kdy kde to data získal, s confidence tier (official_registry 0.95-1.0, commercial_database 0.80-0.94, web_scraping 0.60-0.79, derived 0.40-0.59, unverified 0.00-0.39).

Klíčové komponenty: Entity.Canonical (10 entity types), Entity.Evidence (provenance chain), Entity.Identity (deterministic SHA-256 ID), Entity.Store (ETS-backed concurrent storage). Cross-pillar s prismatic_osint_core (zdroj entit), prismatic_dd (entity in cases), prismatic_meta_registry (cross-system patterns). Status: Phase 1 Foundation Ready, 113 tests / 0 failures.

## Original English content

## Abstract

Prismatic Nexus is the unified entity resolution engine for the Prismatic Platform. It provides a canonical entity model with 10 entity types, full provenance tracking through evidence chains with confidence tiers, deterministic SHA-256 identity generation, and ETS-backed high-performance entity storage. The system serves as the single source of truth for all entities discovered across 127+ OSINT adapters.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Intelligence systems ingest entity records from dozens of sources that may refer to the same real-world entity with different identifiers, spellings, and attributes. Entity resolution determines which records refer to the same entity and merges them into a canonical representation with full provenance.

### 1.2 Algorithmic Approach

- **Deterministic Identity**: SHA-256 hashing of `type + sorted_key_pairs` producing reproducible IDs (`nexus:{type}:sha256:{hex_digest_first_16}`)
- **Evidence Chain Management**: Complete provenance trail with 5 confidence tiers (official_registry: 0.95-1.0, commercial: 0.80-0.94, web_scraping: 0.60-0.79, derived: 0.40-0.59, unverified: 0.00-0.39)
- **Canonical Entity Merging**: Evidence-weighted attribute merging for authoritative records

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Prismatic Nexus] --> B[Entity Store - ETS]
    A --> C[Canonical Entity Model]
    C --> D[Identity - SHA-256]
    C --> E[Evidence Chain]
    A --> F[Resolution Rules]
```

### 2.2 Supervision Tree

```
PrismaticNexus.Supervisor
  PrismaticNexus.Supervision.EntitySupervisor
    PrismaticNexus.Entity.Store (GenServer + ETS)
```

### 2.3 Entity Types

| Type | Description | Example |
|------|-------------|---------|
| `:person` | Natural person | Jan Novak |
| `:company` | Business entity | Navigara AI s.r.o. |
| `:organization` | NGO, government body | Czech Statistical Office |
| `:domain` | Internet domain | example.com |
| `:ip_address` | IP address | 203.0.113.1 |
| `:email` | Email address | info@example.com |
| `:phone` | Phone number | +420123456789 |
| `:document` | Legal document | Court filing #12345 |
| `:asset` | Financial asset | Property registration |
| `:event` | Proceeding/transaction | Court case 2025/001 |

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticNexus`: Main facade module
- `PrismaticNexus.Entity.Canonical`: Unified entity struct with 10 entity types (~340 lines)
- `PrismaticNexus.Entity.Evidence`: Provenance chain with confidence tiers (~230 lines)
- `PrismaticNexus.Entity.Identity`: Deterministic SHA-256 ID generation (~130 lines)
- `PrismaticNexus.Entity.Store`: ETS-backed entity storage with stats (~150 lines)
- `PrismaticNexus.Resolution.Rules`: Configurable resolution rule engine

### 3.2 State Management

- **Entity Store**: ETS-backed with concurrent read access
- **Evidence Chains**: Append-only evidence list per entity with source tracking

---

## 4. API Specification

### 4.1 Public Interface

```elixir
# Entity operations
@spec resolve(source_records :: [map()]) :: {:ok, [canonical_entity()]} | {:error, reason()}

# Evidence operations
PrismaticNexus.Entity.Evidence.new(
  source_adapter: "czech_ares",
  source_category: :czech,
  confidence: 0.98,
  raw_data: %{nazev: "Navigara AI s.r.o."}
)

# Store operations
PrismaticNexus.Entity.Store.put(entity)
PrismaticNexus.Entity.Store.get(entity_id)
```

---

## 5. Platform Integration

- **[Prismatic Hydra](../prismatic_hydra/README.md)**: Primary source of entity records (127+ adapters)
- **[Prismatic DD](../prismatic_dd/README.md)**: Due Diligence entity pipeline
- **[Prismatic Intelligence Fusion](../prismatic_intelligence_fusion/README.md)**: Cross-system correlation
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/nexus/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_nexus, in_umbrella: true}
```

### 6.2 Examples

```elixir
# Create entity with evidence
{:ok, entity} = PrismaticNexus.Entity.Canonical.new(:company, "Navigara AI", %{ico: "21893641"})
evidence = PrismaticNexus.Entity.Evidence.new(source_adapter: "czech_ares", source_category: :czech, confidence: 0.98, raw_data: %{})
{:ok, entity} = PrismaticNexus.Entity.Canonical.add_evidence(entity, evidence)
PrismaticNexus.Entity.Store.put(entity)
```

### 6.3 Testing

```bash
cd apps/prismatic_nexus && mix test
# 113 tests, 0 failures
```

---

## 7. References

- [Entity Resolution](https://en.wikipedia.org/wiki/Record_linkage)
- [Master Data Management](https://en.wikipedia.org/wiki/Master_data_management)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Used By

Apps that depend on this one:

- [`prismatic_hydra`](../prismatic_hydra/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticNexus`
- `PrismaticNexus.Application`
- `PrismaticNexus.Entity.Canonical`
- `PrismaticNexus.Entity.Evidence`
- `PrismaticNexus.Entity.Identity`
- `PrismaticNexus.Entity.Store`
- `PrismaticNexus.Resolution.CanonicalStore`
- `PrismaticNexus.Resolution.Confidence`
- `PrismaticNexus.Resolution.Conflict`
- `PrismaticNexus.Resolution.Engine`
- `PrismaticNexus.Resolution.Rules`
- `PrismaticNexus.Resolution.Temporal`
- `PrismaticNexus.Supervision.EntitySupervisor`
- `PrismaticNexus.Supervision.ResolutionSupervisor`
<!-- /RDME:MODULE-INDEX -->
