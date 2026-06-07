# Aplikace prismatic_audit — Auditní stopa a versioning (Prismatic Audit - Comprehensive Change Tracking & Versioning System)

## 🇨🇿 Manažerské shrnutí

**prismatic_audit** je robustní, immutable audit trail a versioning systém pro Prismatic Platform — poskytuje komplexní schopnosti pro sledování a verifikaci všech modifikací monitorovaných entit. Transparentně zachycuje Ecto operace (insert, update, delete) a vytváří atomické version recordy s plnou attribucí (kdo změnil, odkud, proč) a bohatými metadaty. Každá změna je uložena jako neměnný záznam v `audit_versions` tabulce s `event` typem, item_type/item_id referencí, JSONB diff aktuálních a předchozích hodnot, originator_id a libovolnými custom metadaty (IP adresa, request ID, důvod změny). Atomicita je garantována — version record je vytvořen ve stejné databázové transakci jako původní změna.

Z manažerského pohledu řeší prismatic_audit kritické požadavky governance, compliance a forenzní analýzy. V regulovaných odvětvích (GDPR, SOX, HIPAA, EU AI Act) je auditní stopa povinnou součástí — bez ní hrozí compliance failures, ztráta důvěry stakeholderů a nemožnost rekonstruovat historii dat při forenzním šetření. Modul poskytuje point-in-time restore, version comparison s diff outputem, query API pro filtrování podle event typu/originatoru/časového rozsahu, a vše integrované s prismatic_auth pro plnou attribuci akcí (uživatelé, systémové procesy, AI agenti). Vychází z absorption doctrine (ABSORB > ADAPT > WRAP) — patterns absorbed from paper_trail, adapted pro Prismatic, wrapped jako native Elixir interface.

Strategická hodnota: prismatic_audit je foundational layer pro důvěryhodnost celé platformy. V kontextu AI Alignment poskytuje immutable record evoluce AI rozhodnutí, dat použitých pro trénink a manuálních zásahů — kritické pro auditování a kontrolu autonomních systémů. Pro app_ai_transparency a prismatic_compliance je raw audit data nezbytný vstup pro generování regulatorních reportů. Konceptuálně se modul opírá o Event Sourcing — každý změnový event je permanentní fakt, což inherentně garantuje data integrity, time-travel debugging a temporal queries (stav dat k libovolnému historickému okamžiku). Bez tohoto modulu by platforma nemohla aspirovat na enterprise-grade compliance ani na důvěryhodnost vyžadovanou v intelligence a security operacích.

## Original English content

# Prismatic Audit (`prismatic_audit`) - Comprehensive Change Tracking & Versioning System

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.io/badge/Status-production-green.svg)]()
[![Domain](https://img.io/badge/Domain-compliance-blue.svg)]()

## Abstract

`prismatic_audit` serves as a robust, immutable audit trail and versioning system for the Prismatic Platform, providing comprehensive capabilities for tracking and verifying all modifications to monitored entities. By transparently intercepting Ecto operations, it creates atomic version records with full attribution and rich metadata, ensuring data integrity, regulatory compliance, and complete accountability for all system alterations. This module is foundational for forensic analysis, debugging, and maintaining the trustworthiness of the platform's data and processes.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

In complex enterprise systems, especially those handling sensitive data or operating in regulated environments, maintaining a verifiable and immutable record of all changes is paramount. Lack of a comprehensive audit trail can lead to compliance failures, hinder debugging, and erode trust. `prismatic_audit` addresses these challenges by integrating principles from:

-   **Auditability & Accountability:** These are fundamental pillars of trust, compliance, and governance. Auditability refers to the ability to independently verify the sequence and nature of all operations, while accountability ensures that every change can be attributed to a specific originator (user, system, or agent).
-   **Immutable Data Structures & Event Sourcing:** The audit trail records changes as immutable version records, aligning conceptually with Event Sourcing patterns. Each version represents a state change event, creating a complete, append-only historical ledger. This design simplifies forensic analysis, enables time-travel debugging, and inherently guarantees data integrity by preventing tampering with past records.
-   **Database Versioning & Temporal Data Management:** The module addresses the challenges of tracking changes to relational data over time, providing capabilities akin to bitemporal modeling or temporal databases. This allows for querying data as it existed at any point in the past, crucial for compliance and historical analysis.
-   **Regulatory Compliance (e.g., GDPR, SOX, HIPAA, EU AI Act):** Its features are specifically designed to meet stringent regulatory requirements for data integrity, change tracking, non-repudiation, and the auditability of automated decisions. A comprehensive audit trail is often a mandatory component for achieving and demonstrating compliance in various industries.
-   **Absorption Doctrine (ABSORB > ADAPT > WRAP):** The module's origin, absorbing patterns from existing solutions like `paper_trail`, exemplifies a principled approach to leveraging proven external components. This ensures a robust foundation while adapting it to the Prismatic Platform's specific needs and wrapping it within a native, idiomatic Elixir interface for seamless integration.

---

## 2. Architecture & Design

`prismatic_audit` functions as a central, immutable ledger service, transparently capturing and managing all significant changes to entities within the Prismatic Platform.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Prismatic Platform Applications
        A[Application A (e.g., prismatic_web)] -- Ecto Changeset --> B{PrismaticAudit.insert/update/delete};
        C[Application B (e.g., prismatic_agents)] -- Ecto Changeset --> B;
        D[Prismatic API (/api)] -- Audit Request --> E[Audit Query Engine];
    end

    subgraph "Prismatic Audit (prismatic_audit)"
        B -- Records Changeset, Originator, Metadata --> F[Audit Log Writer];
        F -- Persists Immutable Record To --> G[Audit Versions Table (prismatic_storage_ecto)];
        E -- Queries Audit Versions --> G;
        E -- Provides --> H[Version History & Reports];
    end

    subgraph Prismatic Platform Services
        G -- Relies On --> I[Prismatic Storage Ecto];
        G -- Leverages --> J[Prismatic Core (Utilities)];
        B -- Authenticates Originator Via --> K[Prismatic Auth];
        H -- Feeds To --> L[Prismatic Compliance];
        H -- Used By --> M[Prismatic AI Alignment Core];
        H -- Used By --> N[App AI Transparency];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **Changeset Interception**: Transparently wraps Ecto CRUD operations (insert, update, delete) to automatically capture changes.
-   **Atomic Version Tracking**: Creates immutable version records within the same database transaction as the original change, ensuring atomicity and data consistency.
-   **Change Capture**: Detailed diff tracking of all attribute modifications, recording both old and new values.
-   **Originator Tracking**: Links every change to the user, system, or AI agent responsible, providing full attribution.
-   **Version History Queries**: Rich querying capabilities to retrieve historical versions by model, time range, originator, or event type.
-   **Data Restoration**: Provides robust point-in-time restore functionality for entities, enabling recovery from erroneous changes.
-   **Custom Metadata**: Allows attaching arbitrary metadata (e.g., IP address, reason for change, request ID) to each audit entry for enhanced context.

---

## 3. Platform Integration & Usage

`prismatic_audit` is a cornerstone for compliance, security, and operational integrity across the entire Prismatic Platform, providing a verifiable record of system state evolution.

-   **[Prismatic API (`/api`)]**: Audit logs, version history, and data restoration functionalities are exposed via the `prismatic_api`, enabling programmatic access for reporting, compliance checks, and integration with external security information and event management (SIEM) systems.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on data governance, regulatory compliance, audit logging best practices, and forensic analysis, using `prismatic_audit` as a practical example.
-   **[Prismatic IDE (`/ide`)]**: Developers instrument new Ecto schemas for auditing within the IDE, develop custom audit reports, and utilize version history for debugging and understanding data evolution.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for stress-testing audit logging performance under high transaction volumes, validating the integrity of audit trails, and simulating data recovery scenarios.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_audit` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Auth (`prismatic_auth`)]**: Integrates closely with `prismatic_auth` to track the originator of changes and to log authorization decisions, providing a comprehensive view of who did what and with what authority.
-   **[Prismatic Compliance (`prismatic_compliance`)]**: As a sibling module, `prismatic_audit` provides the raw, immutable audit data essential for `prismatic_compliance` to generate regulatory reports and enforce compliance policies.
-   **[Prismatic Storage Ecto (`prismatic_storage_ecto`)]**: `prismatic_audit` primarily uses `prismatic_storage_ecto` as its backend for persisting audit versions, leveraging its transactional capabilities and PostgreSQL features for `jsonb` storage.
-   **[Prismatic Web (`prismatic_web`)]**: The main web interface provides dashboards for visualizing audit trails, filtering event histories, and generating compliance reports for stakeholders.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Auditing of AI decisions and data modifications is crucial for verifying AI alignment, helping to track the evolution of AI behavior and data used.
-   **[App AI Transparency (`app_ai_transparency`)]**: `prismatic_audit` forms a foundational layer for `app_ai_transparency`, providing the raw, immutable audit data necessary for data provenance tracking and decision audit trails in AI systems.

### 3.1 Quick Start

#### Insert with Audit

```elixir
# Example of inserting a user record with audit tracking
{:ok, %{model: user, version: v}} =
  PrismaticAudit.insert(changeset, originator: current_user)
```text

#### Update with Audit

```elixir
# Example of updating a user record with audit tracking and metadata
{:ok, %{model: user, version: v}} =
  PrismaticAudit.update(changeset,
    originator: admin_user,
    origin: "admin_panel",
    meta: %{ip: "192.168.1.1"}
  )
```text

#### Delete with Audit

```elixir
# Example of deleting a user record with audit tracking
{:ok, %{model: user, version: v}} =
  PrismaticAudit.delete(user, originator: admin_user)
```text

#### Query History

```elixir
# Get all versions for a record
versions = PrismaticAudit.get_versions(user)

# Get versions with filters (e.g., event type, originator, time range)
versions = PrismaticAudit.get_versions(user,
  event: :update,
  originator_id: admin_id,
  after: ~U[2025-01-01 00:00:00Z]
)
```text

#### Restore Previous Version

```elixir
# Restore an entity to a specific previous version
{:ok, restored} = PrismaticAudit.restore(user, version_id, originator: admin)
```text

#### Compare Versions

```elixir
# Generate a diff between two versions of an entity
diff = PrismaticAudit.diff(version1, version2)
# => %{name: {old: "John", new: "Jane"}, email: {old: "john@...", new: "jane@..."}}
```text

---

## 4. Data Model

The `audit_versions` table stores immutable records of changes:

| Column | Type | Description |
|--------|------|-------------|
| `event` | string | Type of change (insert, update, delete, restore). |
| `item_type` | string | Schema module name of the audited entity (e.g., "App.User"). |
| `item_id` | integer | Primary key of the audited record. |
| `item_changes` | jsonb | JSONB representation of the changed attributes (diff). |
| `originator_id` | integer | ID of the user/system/agent that made the change. |
| `origin` | string | Source of the change (e.g., "api", "admin_panel", "migration"). |
| `meta` | jsonb | Custom metadata attached to the audit entry (e.g., IP, reason, request_id). |
| `inserted_at` | datetime | Timestamp of when the version was created. |

---

## 5. Testing

```bash
cd apps/prismatic_audit
mix test
```text

---

## 6. Configuration

```elixir
config :prismatic_audit,
  repo: Prismatic.Repo # The Ecto repository to use for storing audit records.
```

---

## 7. Dependencies

-   **[Prismatic Core (`prismatic_core`)](#prismatic_core)**: Core platform utilities and types.
-   **[Prismatic Auth (`prismatic_auth`)](#prismatic_auth)**: For tracking the originator of changes (user/system/agent ID).
-   **[Prismatic Storage Ecto (`prismatic_storage_ecto`)](#prismatic_storage_ecto)**: Used as the underlying storage adapter for persisting audit records.
-   `ecto_sql` - Ecto database abstraction layer.
-   `postgrex` - PostgreSQL driver.
-   `jason` - JSON encoding/decoding for `jsonb` fields.

---

## 8. References

-   [Event Sourcing - Martin Fowler](https://martinfowler.com/eaaDev/EventSourcing.html)
-   [Audit Trails for Compliance - Compliance Week](https://www.complianceweek.com/audit-trails/29168.article) (placeholder, link may vary)
-   [Temporal Data Management - SQL:1999 Standard](https://en.wikipedia.org/wiki/Temporal_database) (conceptual link)
-   [Immutable Data Structures - Wikipedia](https://en.wikipedia.org/wiki/Persistent_data_structure)
-   **[Back to Apps Overview](../README.md)**

---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Benchmarks

See [bench/](bench/) for performance benchmarks and load tests.

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)

### Used By

Apps that depend on this one:

- [`ai_compliance_audit`](../ai_compliance_audit/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticAudit`
- `PrismaticAudit.Application`
- `PrismaticAudit.Changeset.Interceptor`
- `PrismaticAudit.Version`
<!-- /RDME:MODULE-INDEX -->
