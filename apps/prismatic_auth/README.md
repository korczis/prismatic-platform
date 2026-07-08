# Aplikace prismatic_auth — Autentizace a autorizace (Prismatic Auth)

## 🇨🇿 Manažerské shrnutí

`prismatic_auth` je **nativní autorizační engine** Prismatic Platformy implementující všechny tři dominantní modely řízení přístupu: **ACL** (přímé povolení subjektu na objekt), **RBAC** (role s hierarchickou dědičností) a **ABAC** (atributová pravidla zohledňující kontext — IP, čas, oddělení). Modul absorboval ověřené vzory z `casbin-ex` a přepracoval je pro idiomatický Elixir (doktrína ABSORB > ADAPT > WRAP) — výsledkem je **PERM meta-model** (Policy, Effect, Request, Matcher), který odděluje deklaraci bezpečnostních pravidel od aplikační logiky.

Rozhodovací jádro běží jako fault-tolerantní GenServer s **vyměnitelnými úložišti** zásad: ETS pro vývoj a malé instalace (O(1) lookup, volatilní), Ecto pro produkci (perzistentní, dotazovatelné). Vlastní matcher funkce zahrnují regulární výrazy, klíčové vzory, IP rozsahy a libovolnou doménově specifickou logiku — můžete tedy zapsat zásadu typu „uživatelé z oddělení Finance smí číst Finanční výkazy v pracovní době z firemní sítě" a engine ji vyhodnotí v jednom volání `PrismaticAuth.can?/4`.

Pro platformu plní `prismatic_auth` roli **centrálního Policy Decision Point (PDP)**: každý API endpoint, LiveView akce i akce agenta prochází jeho rozhodnutím, každé rozhodnutí teče do `prismatic_audit` (nezpochybnitelná auditní stopa pro NIS2/GDPR) a UI vrstva jej využívá ke skrývání nedostupných prvků. Tranzitivní role hierarchie (admin → manager → user) odstraňují kombinatorickou explozi pravidel; podpora domén umožňuje multi-tenant izolaci v rámci jednoho enforceru.

---

## Original English content

# Prismatic Auth (`prismatic_auth`)

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-infrastructure-blue.svg)]()

## Abstract

`prismatic_auth` serves as the native, multi-model authorization system for the Prismatic Platform, implementing sophisticated Access Control Lists (ACL), Role-Based Access Control (RBAC), and Attribute-Based Access Control (ABAC) patterns. With pluggable storage adapters and a declarative policy syntax, it provides granular, context-aware access enforcement across the entire ecosystem, ensuring robust security and adherence to defined security policies.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

In complex, enterprise-grade platforms like Prismatic, managing user permissions and access to resources is a critical and intricate task. Different scenarios require varying levels of granularity and flexibility in authorization. `prismatic_auth` addresses these challenges by drawing upon established access control models and policy management principles:

-   **Access Control Models:**
    -   **Access Control Lists (ACL):** Provides direct, explicit permissions for subjects on objects (e.g., "Alice can read Document X"). Simple for fine-grained control but can become unwieldy with many users and resources.
    -   **Role-Based Access Control (RBAC):** Assigns permissions to roles, and users are assigned roles (e.g., "Admins can manage all documents"). Simplifies management in larger systems by abstracting permissions through roles. `prismatic_auth` extends this with role hierarchies.
    -   **Attribute-Based Access Control (ABAC):** Evaluates access requests based on attributes of the user, resource, action, and environment (e.g., "Users in department 'Finance' can access 'Financial Reports' during business hours"). Offers the highest flexibility and context-awareness.
-   **Policy-Based Access Management (PBAC):** The core of `prismatic_auth` utilizes a declarative Policy, Effect, Request, Matcher (PERM) meta-model, aligning with PBAC principles. This allows security policies to be defined separately from application logic, enhancing flexibility, auditability, and ease of management.
-   **Distributed Authorization Challenges:** In a distributed environment, ensuring consistent policy enforcement, high-performance authorization checks, and dynamic context evaluation poses significant challenges. `prismatic_auth` uses a GenServer-based enforcement mechanism and pluggable storage to optimize for these concerns.
-   **Absorption Doctrine (ABSORB > ADAPT > WRAP):** The module's origin from `casbin-ex` exemplifies a principled approach to leveraging proven external components. It involves *absorbing* the core patterns, *adapting* them to the Prismatic Platform's specific needs, and *wrapping* them within a native, idiomatic Elixir interface, thereby maintaining architectural integrity and control.

---

## 2. Architecture & Design

`prismatic_auth` acts as a central authorization service, providing a unified enforcement point for all access control decisions across the Prismatic Platform.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Client Applications
        A[Prismatic API] --> B{PrismaticAuth.Enforcer};
        C[Prismatic Web] --> B;
        D[Prismatic Agents] --> B;
    end

    subgraph "Prismatic Auth"
        B -- Requests Authorization --> E[Policy Decision Point (PDP)];
        E -- Fetches Policies --> F[Policy Information Point (PIP)];
        F -- Stores Policies In --> G[Pluggable Storage (ETS/Ecto)];
        E -- Logs Decision To --> H[Prismatic Audit];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **PERM Meta-Model** - Policy, Effect, Request, Matcher declarative syntax.
-   **Multiple Authorization Models** - ACL, RBAC, ABAC, RBAC with domains.
-   **Pluggable Storage** - ETS (in-memory), Ecto (database), extensible adapters.
-   **Custom Matcher Functions** - Regex, key matching, IP matching, custom logic.
-   **Role Grouping** - Transitive role hierarchy with inheritance.
-   **GenServer-Based Enforcement** - Stateful, fault-tolerant authorization server.

---

## 3. Platform Integration & Usage

`prismatic_auth` is a critical security component that integrates across the entire Prismatic Platform to enforce access control and manage user permissions.

-   **[Prismatic API (`/api`)]**: All API requests handled by `prismatic_api` are subjected to authorization checks by `prismatic_auth` to ensure that only authenticated and authorized users/agents can access resources or perform actions.
-   **[Prismatic Academy (`/academy`)]**: The Academy provides training on security best practices, authorization models, and how to define and manage policies within the Prismatic Platform using `prismatic_auth`.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to define and test new authorization policies, implement custom matcher functions, and configure storage adapters for `prismatic_auth`.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized to rigorously test the performance and effectiveness of authorization policies under various load conditions and to validate complex ABAC rules.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_auth` leverages core utilities from `prismatic_core` for logging, configuration management, and event emission, ensuring seamless integration with the platform's foundational infrastructure.
-   **[Prismatic Audit (`prismatic_audit`)]**: All authorization decisions made by `prismatic_auth` are logged and sent to `prismatic_audit`, providing a comprehensive audit trail for compliance and security monitoring.
-   **[Prismatic Web (`prismatic_web`)]**: The web interface consumes `prismatic_auth` to control UI element visibility (e.g., hiding buttons for unauthorized actions) and to enforce authorization for user actions performed through the GUI.

### 3.1 Quick Start

#### Basic Authorization

```elixir
# Check if user can perform action
PrismaticAuth.can?("alice", :read, "document:123")
# => true
```text

#### Role-Based Access Control (RBAC)

```elixir
# Add role to user
PrismaticAuth.add_role("alice", :admin)

# Check role
PrismaticAuth.has_role?("alice", :admin)
# => true

# Check permission through role
PrismaticAuth.can?("alice", :delete, "document:456")
# => true (admin role has delete permission)
```text

#### Policy Management

```elixir
# Add policy
PrismaticAuth.add_policy(:p, ["admin", "data", "read"])

# List policies
PrismaticAuth.list_policies(:p)
# => [["admin", "data", "read"], ...]

# Remove policy
PrismaticAuth.remove_policy(:p, ["admin", "data", "read"])
```text

#### Context-Aware Authorization

```elixir
# Check with additional context
PrismaticAuth.can?("alice", :read, "doc:456", %{
  ip: "192.168.1.1",
  time: DateTime.utc_now()
})
```text

---

## 4. Authorization Models

| Model | Use Case | Description |
|-------|----------|-------------|
| **ACL** | Simple permissions | Subject-object-action rules |
| **RBAC** | Role hierarchies | Role-based with inheritance |
| **ABAC** | Attribute policies | Context and attribute-based rules |
| **RBAC+D** | Multi-tenant | Domain-scoped role permissions |

---

## 5. Storage Adapters

| Adapter | Use Case | Performance |
|---------|----------|-------------|
| **ETS** | Development, small deployments | O(1) lookup, volatile |
| **Ecto** | Production, persistence | Durable, queryable |

---

## 6. Testing

```bash
cd apps/prismatic_auth
mix test
```text

---

## 7. Configuration

```elixir
config :prismatic_auth,
  default_enforcer: :default,
  policies: [
    p: [["alice", "data1", "read"]],
    g: [["alice", "admin"]]
  ]
```

---

## 8. Dependencies

- `prismatic_core` - Core trait system
- `jason` - JSON encoding
- `nimble_parsec` - Parser combinators for policy syntax

---

## 9. References

-   [Access Control List - Wikipedia](https://en.wikipedia.org/wiki/Access_control_list)
-   [Role-Based Access Control - Wikipedia](https://en.wikipedia.org/wiki/Role-based_access_control)
-   [Attribute-Based Access Control - Wikipedia](https://en.wikipedia.org/wiki/Attribute-based_access_control)
-   [Policy-Based Access Management - NIST](https://csrc.nist.gov/publications/detail/sp/800-162/final)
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

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticAuth`
- `PrismaticAuth.Adapters.Behaviour`
- `PrismaticAuth.Adapters.Ecto`
- `PrismaticAuth.Adapters.Ets`
- `PrismaticAuth.Application`
- `PrismaticAuth.Enforcer.Matcher`
- `PrismaticAuth.Enforcer.Server`
- `PrismaticAuth.Enforcer.Supervisor`
- `PrismaticAuth.Policy.Model`
<!-- /RDME:MODULE-INDEX -->
