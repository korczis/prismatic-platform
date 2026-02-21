+++
title = "RBAC"
weight = 36
[extra]
category = "security"
description = "Role-Based Access Control - authorization model that assigns permissions to roles rather than individual users, simplifying access management and enforcing least-privilege principles."
acronym = "RBAC"
related_terms = ["jwt", "oauth2", "plug", "api-gateway", "encryption-at-rest", "color-teams", "agent-tier"]
+++

## Definition

Role-Based Access Control (RBAC) is an authorization model that restricts system access based on roles assigned to users rather than granting permissions directly to individual accounts. First formalized by David Ferraiolo and Richard Kuhn at NIST in 1992, RBAC introduces a layer of indirection between users and permissions: users are assigned one or more roles, and each role carries a defined set of permissions. This indirection dramatically simplifies access management in systems with many users and fine-grained permissions, because administrators manage a relatively small number of role definitions rather than per-user permission matrices.

RBAC follows the principle of least privilege by default -- users receive only the permissions their assigned roles require and nothing more. The model supports role hierarchies, where senior roles inherit permissions from junior roles; separation of duties, which prevents a single user from accumulating conflicting privileges; and permission inheritance, which enables DRY role composition. These properties make RBAC suitable for both simple applications with a handful of roles and complex enterprise systems requiring hundreds of permission combinations.

In the context of modern web applications built with frameworks like [Phoenix](@/glossary/phoenix.md), RBAC is typically enforced at the request-handling layer through middleware or plugs that inspect the authenticated user's role before granting access to protected resources. When combined with token-based authentication such as [JWT](@/glossary/jwt.md), RBAC claims can be embedded directly in the authentication token, enabling stateless authorization decisions without database lookups on every request.

## Core RBAC Model

The NIST RBAC standard (ANSI/INCITS 359-2004) defines four progressive models that build upon each other:

| Model | Name | Description |
|-------|------|-------------|
| **RBAC0** | Core RBAC | Users, roles, permissions, sessions. Minimum viable RBAC. |
| **RBAC1** | Hierarchical RBAC | Adds role hierarchies (general and limited). Senior roles inherit junior permissions. |
| **RBAC2** | Constrained RBAC | Adds separation of duty constraints (static and dynamic). |
| **RBAC3** | Symmetric RBAC | Combines RBAC1 + RBAC2. Full hierarchies with full constraints. |

The fundamental relationships in RBAC form a directed graph:

```
Users ---[assignment]---> Roles ---[grant]---> Permissions ---[target]---> Resources
  |                         |
  |                    [hierarchy]
  |                         |
  v                         v
Sessions              Parent Roles
```

A user activates a subset of their assigned roles within a session. Permissions are never assigned directly to users; they flow exclusively through role membership. This constraint is what distinguishes RBAC from discretionary access control (DAC) and provides its administrative scalability.

## Role Hierarchy and Inheritance

Role hierarchies model organizational structures where senior positions inherit the capabilities of junior positions. In a security platform like Prismatic, the hierarchy might look like:

| Role | Inherits From | Unique Permissions |
|------|---------------|-------------------|
| **Admin** | Operator, Analyst, Viewer | System configuration, user management, role assignment |
| **Operator** | Analyst, Viewer | OSINT scan execution, asset modification, compliance actions |
| **Analyst** | Viewer | Report generation, risk assessment, alert triage |
| **Viewer** | (none) | Read-only access to dashboards, assets, reports |

Hierarchical inheritance is transitive: if Admin inherits from Operator and Operator inherits from Analyst, then Admin automatically holds all Analyst permissions without explicit assignment. This transitivity reduces administrative burden but requires careful design to prevent unintended privilege accumulation.

Two forms of hierarchy exist:

- **General hierarchy**: Supports multiple inheritance. A role can inherit from many parent roles, forming a directed acyclic graph (DAG).
- **Limited hierarchy**: Restricts inheritance to a single parent, forming a tree. Simpler to reason about but less flexible.

## Permission Model

Permissions in RBAC are defined as operations on resources. A permission typically consists of three components:

| Component | Description | Example |
|-----------|-------------|---------|
| **Resource** | The protected entity | `assets`, `reports`, `scans`, `users` |
| **Operation** | The action being performed | `read`, `create`, `update`, `delete`, `execute` |
| **Scope** | Optional constraint on which instances | `own`, `team`, `organization`, `all` |

A complete permission might be expressed as `assets:read:all` (read any asset) or `scans:execute:team` (execute scans within the user's team scope). This three-part structure enables fine-grained access control without combinatorial explosion.

```elixir
# Permission definition in Elixir
defmodule PrismaticWeb.Permissions do
  @type resource :: :assets | :reports | :scans | :users | :compliance
  @type operation :: :read | :create | :update | :delete | :execute
  @type scope :: :own | :team | :organization | :all

  @type permission :: {resource(), operation(), scope()}

  @spec has_permission?(User.t(), permission()) :: boolean()
  def has_permission?(%User{roles: roles}, permission) do
    roles
    |> Enum.flat_map(&resolve_permissions/1)
    |> Enum.any?(&(&1 == permission))
  end

  defp resolve_permissions(role) do
    role
    |> expand_hierarchy()
    |> Enum.flat_map(& &1.permissions)
    |> Enum.uniq()
  end
end
```

## Separation of Duties

Separation of duties (SoD) is a critical RBAC constraint that prevents conflicts of interest by ensuring that no single user can complete a sensitive workflow alone. RBAC2 and RBAC3 support two forms:

**Static Separation of Duties (SSoD)**: Enforced at role assignment time. A user cannot be assigned to mutually exclusive roles. For example, a user cannot simultaneously hold both "Auditor" and "Operator" roles, because an operator should not audit their own actions.

**Dynamic Separation of Duties (DSoD)**: Enforced at session activation time. A user may hold conflicting roles but cannot activate them in the same session. This is more flexible than SSoD, allowing users to switch contexts.

| SoD Type | Enforcement Point | Example | Prismatic Application |
|----------|-------------------|---------|----------------------|
| **Static** | Role assignment | Auditor and Operator mutually exclusive | Red Team and Blue Team role separation |
| **Dynamic** | Session activation | Cannot activate Admin and Viewer simultaneously | Cannot run OSINT scan and approve compliance in same session |

## Context in Prismatic

The Prismatic Platform implements RBAC across its web interfaces, API layer, and agent authority system. At the HTTP request level, the `PrismaticWeb.Plugs.APIAuth` module enforces role-based authorization on all API requests by extracting role claims from [JWT](@/glossary/jwt.md) tokens and matching them against endpoint-level permission requirements. The [API Gateway](@/glossary/api-gateway.md) applies RBAC checks before dispatching to any backend function.

Beyond traditional user RBAC, the [AIAD](@/glossary/agent-tier.md) agent level system (L1 through L5) functions as a parallel RBAC hierarchy for autonomous agents. Higher-level agents possess broader operational authority: an L3 Strategic Commander can override decisions made by L4 Operational Specialists within their domain. This dual RBAC model -- one for human users, one for AI agents -- is a distinguishing architectural feature of the platform.

The [Color Teams](@/glossary/color-teams.md) security framework also leverages RBAC principles. Red Team agents operate under a restricted permission set that prevents production data access, while Blue Team agents have read-only monitoring permissions. The Purple Team coordinator has cross-team visibility but cannot directly execute adversarial operations, enforcing separation of duties at the agent level.

```elixir
# Plug-based RBAC enforcement in Prismatic
defmodule PrismaticWeb.Plugs.RequireRole do
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, required_role: role) do
    case conn.assigns[:current_user] do
      %{roles: roles} when is_list(roles) ->
        if role_satisfied?(roles, role) do
          conn
        else
          conn
          |> put_status(:forbidden)
          |> Phoenix.Controller.json(%{error: "Insufficient permissions"})
          |> halt()
        end

      _ ->
        conn
        |> put_status(:unauthorized)
        |> Phoenix.Controller.json(%{error: "Authentication required"})
        |> halt()
    end
  end

  defp role_satisfied?(user_roles, required_role) do
    Enum.any?(user_roles, fn role ->
      role == required_role or inherits_from?(role, required_role)
    end)
  end
end
```

## Guardian and JWT Integration

The Prismatic Platform uses the [Guardian](https://hex.pm/packages/guardian) library for [JWT](@/glossary/jwt.md)-based authentication with RBAC claims embedded in tokens. When a user authenticates, their role assignments are serialized into the JWT payload alongside standard claims like `sub`, `iat`, and `exp`. This enables stateless authorization: the API Gateway validates the JWT signature and extracts role claims without querying the database.

| JWT Claim | Purpose | Example Value |
|-----------|---------|---------------|
| `sub` | Subject (user identifier) | `"user:42"` |
| `roles` | Assigned role list | `["analyst", "viewer"]` |
| `permissions` | Explicit permission overrides | `["assets:read:all"]` |
| `team` | Team membership for scoping | `"blue-team"` |
| `exp` | Token expiration timestamp | `1706745600` |

Token refresh preserves role information, and role changes take effect at next token issuance. For immediate role revocation (security incidents), the platform maintains a token revocation list checked at the Gateway level, trading pure statelessness for security responsiveness.

## RBAC vs. Alternative Models

| Model | Approach | Strengths | Weaknesses | Prismatic Usage |
|-------|----------|-----------|------------|-----------------|
| **RBAC** | Role-based | Scalable, auditable, separation of duties | Can become complex with many roles | Primary authorization model |
| **ABAC** | Attribute-based | Context-aware, fine-grained | Complex policy management | Supplementary for OSINT scoping |
| **DAC** | Owner-based | Simple, flexible | No central control, privilege creep | Not used |
| **MAC** | Label-based | Strong isolation, military-grade | Inflexible, high admin overhead | Black Team isolation |
| **ACL** | Per-resource lists | Intuitive, per-object | Does not scale, no hierarchy | File-level permissions only |

Prismatic uses RBAC as the primary model, supplemented by attribute-based checks for context-sensitive decisions like OSINT data access scoping (e.g., "Analysts can only view assets within their assigned geographical region").

## Common Anti-Patterns

| Anti-Pattern | Problem | Mitigation |
|-------------|---------|------------|
| **Role explosion** | Creating a unique role for every permission combination | Use permission composition and hierarchy instead |
| **God role** | A single "admin" role with all permissions | Define granular admin sub-roles |
| **Permission creep** | Accumulating roles over time without review | Implement periodic access reviews |
| **Hardcoded roles** | Embedding role names in application logic | Use permission checks, not role name checks |
| **Missing audit** | No logging of role changes or access decisions | Log all authorization events with context |

## Security Considerations

RBAC implementation requires attention to several security concerns:

- **Least privilege enforcement**: Roles should be defined with minimum necessary permissions. Regular audits should identify and remove unused permission grants.
- **Role assignment governance**: Role assignment should require approval workflows, especially for privileged roles. The Prismatic Platform logs all role changes with immutable audit trails.
- **Token-based RBAC caveats**: When roles are embedded in JWTs, changes do not take effect until token refresh. Critical role revocations need a server-side revocation mechanism.
- **Cross-system consistency**: In distributed systems, RBAC policies must be consistent across all services. The Prismatic API Gateway serves as the single enforcement point, preventing policy drift.
- **[Encryption at rest](@/glossary/encryption-at-rest.md)**: Role definitions and user-role mappings stored in [PostgreSQL](@/glossary/postgresql.md) should be protected by encryption at rest to prevent unauthorized access to authorization metadata.

## Related Terms

- [JWT](@/glossary/jwt.md) - Token format carrying RBAC claims for stateless authorization
- [OAuth2](@/glossary/oauth2.md) - Authorization framework mapping scopes to RBAC roles
- [API Gateway](@/glossary/api-gateway.md) - Centralized enforcement point for RBAC policies
- [Plug](@/glossary/plug.md) - Elixir middleware implementing RBAC checks in the request pipeline
- [Encryption at Rest](@/glossary/encryption-at-rest.md) - Protects stored role and permission data
- [Agent Tier](@/glossary/agent-tier.md) - AIAD agent authority levels functioning as agent RBAC
- [Color Teams](@/glossary/color-teams.md) - Security teams with role-based operational authority
- [Rate Limiting](@/glossary/rate-limiting.md) - Per-role rate limit policies at the API gateway
- [TLS](@/glossary/tls.md) - Transport encryption protecting RBAC token exchange
- [Observability](@/glossary/observability.md) - Monitoring and auditing authorization decisions

## See Also

- [Architecture](@/architecture/_index.md) - Platform security architecture
- [Apps](@/apps/_index.md) - Prismatic API and Web applications
- [OSINT](@/osint/_index.md) - OSINT access control and data scoping

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)