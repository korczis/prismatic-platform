+++
title = "RBAC"
weight = 36
[extra]
category = "security"
description = "Role-Based Access Control - authorization model that assigns permissions to roles rather than individual users, simplifying access management and enforcing least-privilege principles."
acronym = "RBAC"
related_terms = ["aiad", "color-teams", "plug"]
+++

## Definition

RBAC (Role-Based Access Control) is an authorization model that restricts system access based on roles assigned to users rather than granting permissions directly to individual accounts. Users are assigned one or more roles, and each role carries a defined set of permissions. This indirection simplifies access management: instead of managing permissions per-user, administrators define roles that map to organizational responsibilities.

RBAC follows the principle of least privilege by default: users receive only the permissions their role requires. It supports role hierarchies, separation of duties, and permission inheritance, making it suitable for both simple and complex authorization requirements.

## Context in Prismatic

The Prismatic Platform implements RBAC across its web interfaces and API layer. The `PrismaticWeb.Plugs.APIAuth` module enforces role-based authorization on all API requests, while the [AIAD](@/glossary/aiad.md) agent level system (L1-L5) functions as an RBAC hierarchy for agent authority -- higher-level agents can override lower-level agents' decisions within their scope.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Roles** | Named collections of permissions (admin, operator, viewer) |
| **Permissions** | Granular access rights (read, write, execute, delete) |
| **Assignment** | Users receive roles; roles carry permissions |
| **Hierarchy** | Higher roles inherit permissions from lower roles |
| **Separation of Duties** | Critical operations require multiple roles |

## Related Terms

- [AIAD](@/glossary/aiad.md) - Agent authority levels function as RBAC for agents
- [Color Teams](@/glossary/color-teams.md) - Security teams with role-based operational authority

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
