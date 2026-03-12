+++
title = "Role"
weight = 50

[extra]
description = "A named set of permissions and access controls assigned to users or system components, implementing role-based access control (RBAC) for authorization decisions."
category = "security"
related_terms = ["rbac", "scope", "session", "user", "token"]
tags = ["role", "rbac", "authorization", "permissions", "access-control", "security"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 82
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Roles in Prismatic Platform map to AIAD tier levels (L1-L5) for agents and standard RBAC roles for users, with permission enforcement at the API gateway and LiveView levels."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Role", "RBAC", "authorization", "permissions", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Role - Prismatic Platform"
word_count = 850
see_also = ["capabilities", "architecture"]
+++

## Definition

A **role** is an abstraction that groups a set of permissions under a named identity, simplifying access control management. Instead of assigning individual permissions to each user, administrators assign roles, and the system derives permissions from role membership. This indirection reduces management complexity and ensures consistent authorization across users with similar responsibilities.

RBAC (Role-Based Access Control) is the standard authorization model for enterprise systems. It defines a hierarchy: users are assigned roles, roles contain permissions, and permissions grant access to resources and operations. Advanced RBAC models support role hierarchies (senior roles inherit junior role permissions), constraints (mutual exclusion between roles), and dynamic activation (users activate specific roles per session).

## Technical Deep Dive

Role implementation in web applications typically involves three components: role storage (database or configuration), role assignment (associating users with roles), and role enforcement (checking permissions before allowing operations). In Phoenix applications, role enforcement uses plugs that inspect the current user's roles and compare them against the required permissions for the requested resource.

The Prismatic Platform implements a dual role system. For human users, standard roles (admin, analyst, viewer) control access to LiveView dashboards and API endpoints. For AIAD agents, the tier system (L1 through L5, plus COSMIC CLEARANCE) defines what operations an agent is authorized to perform, with higher tiers having broader access to destructive operations and sensitive data.

## Usage in Prismatic Platform

The API gateway enforces roles through the `PrismaticWeb.Plugs.APIAuth` plug, which extracts the user's role from the authentication token and verifies it against the endpoint's required permissions. LiveView pages check roles in the `mount/3` callback, redirecting unauthorized users.

Agent roles (AIAD tiers) are defined in agent specification files and enforced at the command execution level. An L2 tactical agent cannot execute L3 strategic commands, and no agent below COSMIC CLEARANCE can modify doctrine-level configurations.

## Code Examples

```elixir
defmodule PrismaticWeb.Plugs.RequireRole do
  @moduledoc """
  Plug that enforces role-based access control on routes.
  """

  import Plug.Conn
  import Phoenix.Controller

  @behaviour Plug

  @impl true
  def init(roles) when is_list(roles), do: roles
  def init(role) when is_atom(role), do: [role]

  @impl true
  def call(conn, required_roles) do
    user_roles = conn.assigns[:current_user_roles] || []

    if Enum.any?(required_roles, &(&1 in user_roles)) do
      conn
    else
      conn
      |> put_status(:forbidden)
      |> json(%{error: "insufficient_permissions", required: required_roles})
      |> halt()
    end
  end
end

defmodule PrismaticAgents.TierAuthorization do
  @moduledoc """
  Enforces AIAD tier-based authorization for agent operations.
  """

  @tier_hierarchy %{
    l1_operational: 1,
    l2_tactical: 2,
    l3_strategic: 3,
    l4_specialist: 4,
    l5_supreme: 5,
    cosmic: 6
  }

  @spec authorized?(atom(), atom()) :: boolean()
  def authorized?(agent_tier, required_tier) do
    agent_level = Map.get(@tier_hierarchy, agent_tier, 0)
    required_level = Map.get(@tier_hierarchy, required_tier, 0)
    agent_level >= required_level
  end
end
```

## Best Practices

1. **Principle of least privilege** -- assign the minimum role necessary for each user or agent to perform their duties.
2. **Separate role definition from assignment** -- roles should be defined once and assigned independently, never hardcoded per user.
3. **Audit role assignments regularly** -- stale role assignments create security risks; review quarterly.
4. **Use role hierarchies** -- avoid permission duplication by having senior roles inherit from junior roles.
5. **Enforce at the boundary** -- check roles at API entry points and LiveView mounts, not deep in business logic.

## Related Terms

- [RBAC](@/glossary/rbac.md) -- the access control model that roles implement
- **Scope** -- fine-grained permission boundaries within a role
- **Token** -- the authentication artifact that carries role claims
- **User** -- the entity to which roles are assigned

## See Also

- [Security Architecture](/architecture/) -- platform authorization design
- [AIAD Agent Tiers](/agents/) -- agent role hierarchy

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
