+++
title = "ETS Table"
weight = 30
[extra]
category = "technology"
description = "In-memory key-value storage with concurrent read access on the BEAM"
related_terms = ["ets", "genserver", "beam", "otp", "process-isolation", "registry-otp"]
+++

## Definition

ETS (Erlang Term Storage) tables are in-memory key-value stores built into the BEAM virtual machine, providing O(1) average lookup time for arbitrary Erlang terms. ETS tables support four types: set, ordered_set, bag, and duplicate_bag. Unlike process state, ETS tables allow concurrent read access from multiple processes without serialization bottlenecks. Tables are owned by a single process and destroyed when that process terminates, making ownership management and heir configuration critical for production systems.

## Context in Prismatic

The Prismatic Platform relies heavily on ETS tables across its 89 umbrella applications for high-performance shared state. The StackConversation GenServer uses ETS-backed persistence for frame storage. The Agent Registry caches 434 agent definitions in ETS for O(1) lookup. Prismatic API's auto-discovery scanner caches endpoint metadata in ETS tables. The platform's PrismaticSupervisor AppRegistry uses ETS with Behaviour-based backends, supporting both ETS (development) and Horde (production) configurations.

## Key Characteristics

- **Concurrent Reads**: Multiple processes read simultaneously without locking or serialization overhead
- **Four Table Types**: Set (unique keys), ordered_set (sorted), bag (duplicate values), duplicate_bag (full duplicates)
- **Process Ownership**: Tables are bound to an owning process with configurable heir for crash resilience
- **Term Storage**: Stores arbitrary Erlang/Elixir terms as keys and values without serialization cost

## Related Terms

- [ETS](@/glossary/ets.md) - The Erlang Term Storage system encompassing table management
- [GenServer](@/glossary/genserver.md) - Stateful processes that commonly own and manage ETS tables
- [BEAM](@/glossary/beam.md) - Virtual machine providing native ETS table support
- [Registry (OTP)](@/glossary/registry-otp.md) - Process registry built on top of ETS tables
- [Process Isolation](@/glossary/process-isolation.md) - Isolation model that ETS tables bridge for shared data

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
