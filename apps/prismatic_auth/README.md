# Prismatic Auth

> Native ACL/RBAC/ABAC authorization system with pluggable storage adapters.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-infrastructure-blue.svg)]()

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Complete platform documentation |
| **Repository** | [README.md](../../README.md) | Development setup and quick start |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview (this file) |
| [CLAUDE.md](./CLAUDE.md) | Development and architecture guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

### Related Applications

| App | Relationship | Description |
|-----|--------------|-------------|
| [prismatic_core](../prismatic_core/) | Dependency | Core platform utilities |
| [prismatic_audit](../prismatic_audit/) | Sibling | Audit trail system |
| [prismatic_web](../prismatic_web/) | Consumer | Web interface |

---

## Overview

`prismatic_auth` is a native authorization system implementing sophisticated multi-model authorization patterns including ACL, RBAC, ABAC, and RBAC with domains.

**Absorption Origin**: Core patterns absorbed from casbin-ex following the ABSORB > ADAPT > WRAP doctrine.

### Key Features

- **PERM Meta-Model** - Policy, Effect, Request, Matcher declarative syntax
- **Multiple Authorization Models** - ACL, RBAC, ABAC, RBAC with domains
- **Pluggable Storage** - ETS (in-memory), Ecto (database), extensible adapters
- **Custom Matcher Functions** - Regex, key matching, IP matching, custom logic
- **Role Grouping** - Transitive role hierarchy with inheritance
- **GenServer-Based Enforcement** - Stateful, fault-tolerant authorization server

---

## Quick Start

### Basic Authorization

```elixir
# Check if user can perform action
PrismaticAuth.can?("alice", :read, "document:123")
# => true
```

### Role-Based Access Control (RBAC)

```elixir
# Add role to user
PrismaticAuth.add_role("alice", :admin)

# Check role
PrismaticAuth.has_role?("alice", :admin)
# => true

# Check permission through role
PrismaticAuth.can?("alice", :delete, "document:456")
# => true (admin role has delete permission)
```

### Policy Management

```elixir
# Add policy
PrismaticAuth.add_policy(:p, ["admin", "data", "read"])

# List policies
PrismaticAuth.list_policies(:p)
# => [["admin", "data", "read"], ...]

# Remove policy
PrismaticAuth.remove_policy(:p, ["admin", "data", "read"])
```

### Context-Aware Authorization

```elixir
# Check with additional context
PrismaticAuth.can?("alice", :read, "doc:456", %{
  ip: "192.168.1.1",
  time: DateTime.utc_now()
})
```

---

## Authorization Models

| Model | Use Case | Description |
|-------|----------|-------------|
| **ACL** | Simple permissions | Subject-object-action rules |
| **RBAC** | Role hierarchies | Role-based with inheritance |
| **ABAC** | Attribute policies | Context and attribute-based rules |
| **RBAC+D** | Multi-tenant | Domain-scoped role permissions |

---

## Storage Adapters

| Adapter | Use Case | Performance |
|---------|----------|-------------|
| **ETS** | Development, small deployments | O(1) lookup, volatile |
| **Ecto** | Production, persistence | Durable, queryable |

---

## Testing

```bash
cd apps/prismatic_auth
mix test
```

---

## Configuration

```elixir
config :prismatic_auth,
  default_enforcer: :default,
  policies: [
    p: [["alice", "data1", "read"]],
    g: [["alice", "admin"]]
  ]
```

---

## Dependencies

- `prismatic_core` - Core trait system
- `jason` - JSON encoding
- `nimble_parsec` - Parser combinators for policy syntax

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.
