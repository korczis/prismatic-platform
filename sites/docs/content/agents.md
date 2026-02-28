+++
title = "Agent Hierarchy"
template = "base.html"
+++

# Agent Hierarchy & Command Chain

The platform implements a military-inspired hierarchical command structure to coordinate 393 specialized agents.

## Command Levels

### 1. Supreme Command

Example: `ARCHER Supreme`, `Prismatic Supreme Commander`

- **Authority**: Platform-wide.
- **Responsibility**: Strategic alignment, mission override, resource allocation.

### 2. Strategic Command

Example: `Tactical Command`, `Strategic Coordinator`

- **Authority**: Multi-domain coordination.
- **Responsibility**: Project planning, cross-domain conflict resolution.

### 3. Domain Coordinators

Example: `OSINT Coordinator`, `Financial Coordinator`

- **Authority**: Domain-specific.
- **Responsibility**: Task assignment within a domain, quality gates.

### 4. Specialized Agents

Example: `ARES Specialist`, `Malware Analyst`, `Code Reviewer`

- **Authority**: Task-specific.
- **Responsibility**: Execution of atomic tasks, reporting results.

## Escalation Protocols

When a task exceeds an agent's authority or resource limits:

1. **Request**: The agent sends a request up the chain.
2. **Authorization**: Higher level approves or redirects resources.
3. **Resolution**: Task proceeds with expanded authority.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
