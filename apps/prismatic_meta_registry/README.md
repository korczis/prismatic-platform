# Prismatic Meta Registry — Registr registrů (`prismatic_meta_registry`)

## 🇨🇿 Manažerské shrnutí

Tato aplikace je unified cross-system entity a pattern registry, která propojuje OSINT, Academy a Due Diligence subsystémy v Prismatic Platform. Poskytuje meta-vrstvu pro objevování entit, vzorů a vztahů napříč všemi platform registries, umožňuje federated queries a cross-domain pattern matching přes dedikované bridge moduly. Slouží jako platform's „registr registrů".

V praxi: každý subsystém má svou vlastní entity registry (OSINT tool registry, Academy topic registry, DD source registry). Meta Registry nabízí jednotné rozhraní pro discovery napříč všemi — uživatel hledá „signal analysis" a dostane výsledky z OSINT tools, Academy topics i DD sources, all unified into common entity schema. Bridge moduly zajišťují source-specific schema translation; entity store (ETS-backed) udržuje normalizovaný cache; pattern engine objevuje cross-system relationships.

Klíčové schopnosti: universal entity access (single search interface pro all platform entities), cross-system pattern discovery (workflow, complementary, alternative, hierarchical, temporal patterns), bridge module architecture (Academy/OSINT/DD bridges), real-time registry synchronization přes Phoenix PubSub, federated query engine s parallel bridge queries, semantic relationship engine (automatic discovery cross-domain entity connections). Performance: <500ms universal search, <50ms entity retrieval, <30s pattern discovery, 150+ concurrent queries. Cross-pillar s prismatic_osint_core, prismatic_academy, prismatic_dd, prismatic_api (auto-discovery).

## Original English content

## Abstract

Prismatic Meta Registry is a unified cross-system entity and pattern registry that bridges OSINT, Academy, and Due Diligence subsystems within the Prismatic Platform. It provides a meta-layer for discovering entities, patterns, and relationships across all platform registries, enabling cross-domain queries and pattern matching through dedicated bridge modules. The system serves as the platform's "registry of registries."

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Large platforms with multiple subsystems (OSINT, DD, Academy) each maintain their own registries. Cross-system queries require a meta-registry that understands the schema and access patterns of each subsystem's registry and can federate queries across them.

### 1.2 Algorithmic Approach

- **Bridge Pattern**: Dedicated bridge modules translate between subsystem-specific schemas
- **Meta-Pattern Matching**: Cross-registry pattern discovery through unified entity representation
- **Federated Queries**: Single query interface that dispatches to appropriate subsystem registries

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Meta Registry Facade] --> B[Meta Registry Core]
    B --> C[Academy Bridge]
    B --> D[OSINT Bridge]
    B --> E[DD Bridge]
    B --> F[Meta Pattern Engine]
    B --> G[Entity Store]
    C --> H[Prismatic Academy]
    D --> I[Prismatic OSINT Core]
    E --> J[Prismatic DD]
```

### 2.2 Supervision Tree

The Meta Registry runs as a supervised GenServer with bridge modules initialized on startup. The Entity store provides local caching for cross-system entity resolution.

### 2.3 Data Flow

1. Cross-system queries arrive at the Meta Registry facade
2. Meta Registry Core dispatches to appropriate bridge modules
3. Bridge modules translate queries to subsystem-specific formats
4. Results are normalized into the unified entity schema
5. Meta Pattern Engine identifies cross-system patterns
6. Federated results returned with provenance tracking

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticMetaRegistry`: Main facade module
- `PrismaticMetaRegistry.Application`: OTP application supervisor
- `PrismaticMetaRegistry.MetaRegistry`: Core registry GenServer
- `PrismaticMetaRegistry.Entity`: Unified entity schema
- `PrismaticMetaRegistry.MetaPattern`: Cross-system pattern definition
- `PrismaticMetaRegistry.Bridges.AcademyBridge`: Academy topic registry bridge
- `PrismaticMetaRegistry.Bridges.OsintBridge`: OSINT tool registry bridge
- `PrismaticMetaRegistry.Bridges.DdBridge`: DD source registry bridge

### 3.2 State Management

- **Registry Cache**: ETS-backed unified entity cache
- **Bridge State**: Per-bridge GenServer state tracking subsystem availability
- **Pattern Index**: Compiled patterns for efficient cross-system matching

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec search(query :: String.t(), opts :: keyword()) :: {:ok, [entity()]} | {:error, reason()}
@spec get_entity(id :: String.t(), source :: atom()) :: {:ok, entity()} | {:error, reason()}
@spec find_patterns(criteria :: map()) :: {:ok, [meta_pattern()]} | {:error, reason()}
```

---

## 5. Platform Integration

- **[Prismatic OSINT Core](../prismatic_osint_core/README.md)**: OSINT tool registry bridge
- **[Prismatic Academy](../prismatic_academy/README.md)**: Topic registry bridge
- **[Prismatic DD](../prismatic_dd/README.md)**: Source registry bridge
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/meta_registry/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_meta_registry, in_umbrella: true}
```

### 6.2 Configuration

```elixir
config :prismatic_meta_registry,
  cache_ttl: :timer.minutes(5),
  bridges: [:academy, :osint, :dd]
```

---

## 7. References

- [Federated Information Systems](https://en.wikipedia.org/wiki/Federated_database_system)
- [Service Registry Pattern](https://microservices.io/patterns/service-registry.html)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)
