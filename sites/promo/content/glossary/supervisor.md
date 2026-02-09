+++
title = "Supervisor"
weight = 15
[extra]
category = "otp"
description = "OTP behavior that monitors and automatically restarts child processes according to configurable restart strategies."
related_terms = ["supervision-tree", "genserver", "dynamic-supervisor", "otp", "umbrella"]
+++

## Definition

A Supervisor is an OTP behavior responsible for starting, monitoring, and restarting child processes. It implements fault tolerance by defining restart strategies -- one-for-one, one-for-all, or rest-for-one -- that determine how failures propagate and how recovery occurs. Supervisors form the backbone of the "let it crash" philosophy central to Erlang/Elixir systems.

Supervisors can manage both worker processes (GenServers, Tasks) and other supervisors, creating hierarchical supervision trees of arbitrary depth.

## Context in Prismatic

Every stateful component in the Prismatic Platform runs under supervision. The umbrella application defines top-level supervisors per app, with nested supervision trees managing agent pools, cache processes, and monitoring infrastructure. The NO MERCY doctrine mandates that no GenServer exists without supervision -- orphan processes are a blocking violation.

## Key Characteristics

- **Restart Strategies**: one_for_one, one_for_all, rest_for_one define failure handling
- **Child Specifications**: Declarative definition of what each child process needs
- **Max Restarts**: Configurable threshold before supervisor itself escalates failure
- **Dynamic Children**: DynamicSupervisor allows runtime child addition and removal

## Related Terms

- [Supervision Tree](@/glossary/supervision-tree.md) - Hierarchical structure of supervisors
- [GenServer](@/glossary/genserver.md) - Common child process type
- [Dynamic Supervisor](@/glossary/dynamic-supervisor.md) - Runtime child management
- [OTP](@/glossary/otp.md) - Framework providing the Supervisor behavior

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
