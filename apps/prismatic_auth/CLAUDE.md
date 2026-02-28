# CLAUDE.md - Prismatic Authorization Engine

## Overview

`prismatic_auth` is a native ACL/RBAC/ABAC authorization system for the Prismatic Platform, implementing sophisticated multi-model authorization patterns with pluggable storage adapters.

**Absorption Origin**: Core patterns absorbed from casbin-ex following the ABSORB > ADAPT > WRAP doctrine.

## Purpose

- **PERM Meta-Model** - Policy, Effect, Request, Matcher declarative syntax
- **Multiple Authorization Models** - ACL, RBAC, ABAC, RBAC with domains
- **Pluggable Storage** - ETS (in-memory), Ecto (database), extensible adapters
- **Custom Matcher Functions** - Regex, key matching, IP matching, custom logic
- **Role Grouping** - Transitive role hierarchy with inheritance
- **GenServer-Based Enforcement** - Stateful, fault-tolerant authorization server

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticAuth` | Main API - `can?/3`, `has_role?/2`, `add_policy/2` |
| `PrismaticAuth.Enforcer.Server` | GenServer authorization engine |
| `PrismaticAuth.Enforcer.Matcher` | Boolean expression evaluator |
| `PrismaticAuth.Policy.Model` | PERM model parser |
| `PrismaticAuth.Adapters.Ets` | In-memory ETS adapter |
| `PrismaticAuth.Adapters.Ecto` | Database persistence adapter |

## Usage

```elixir
# Basic authorization check
PrismaticAuth.can?("alice", :read, "document:123")

# RBAC with roles
PrismaticAuth.add_role("alice", :admin)
PrismaticAuth.has_role?("alice", :admin)

# Policy management
PrismaticAuth.add_policy(:p, ["admin", "data", "read"])
PrismaticAuth.list_policies(:p)

# Context-aware checks
PrismaticAuth.can?("alice", :read, "doc:456", %{ip: "203.0.113.1"})
```

## Authorization Models

| Model | Use Case |
|-------|----------|
| **ACL** | Simple subject-object-action |
| **RBAC** | Role hierarchy with inheritance |
| **ABAC** | Attribute-based with custom rules |
| **RBAC+D** | Multi-tenant with domain isolation |

## Dependencies

- `prismatic_core` - Core trait system
- `jason` - JSON encoding
- `nimble_parsec` - Parser combinators

## Testing

```bash
cd apps/prismatic_auth
mix test
```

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

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
