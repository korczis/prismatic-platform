+++
title = "Supervision Tree"
weight = 38
[extra]
description = "Hierarchical process monitoring with configurable restart strategies"
category = "elixir"
related_terms = ["genserver", "otp", "umbrella-application", "3nl", "agent", "beam", "cascade-pattern", "circuit-breaker", "dynamic-supervisor", "process-isolation", "self-healing", "supervisor"]
+++

## Definition

A Supervision Tree is an OTP pattern for organizing processes into a hierarchy where supervisor processes monitor their children and apply restart strategies when failures occur. Strategies include `:one_for_one` (restart only the failed child), `:one_for_all` (restart all children), and `:rest_for_one` (restart the failed child and all children started after it). This enables fault-tolerant systems that self-heal from process crashes.

## Context in Prismatic

Within the Prismatic Platform, supervision tree design is a mandatory prerequisite before writing any code. The platform mandate states "Process for every stateful entity" and "Supervision tree documented." Each of the 90 umbrella applications maintains its own supervision tree. The meta-rule "If the same solution could be written identically in Node.js, it's WRONG" ensures that supervision trees are used rather than try-catch error handling patterns.

## Key Characteristics

- **Configurable Strategies**: Three restart strategies (one_for_one, one_for_all, rest_for_one) for different failure scenarios
- **Self-Healing**: Automatic process restart ensures system recovery without manual intervention
- **Design-First Mandate**: Supervision tree must be documented before any code implementation begins
- **Per-App Isolation**: Each umbrella application maintains its own independent supervision tree

## Related Terms

- [GenServer](@/glossary/genserver.md) - Stateful processes managed within supervision trees
- [OTP](@/glossary/otp.md) - Framework providing supervisor behaviours and patterns
- [Umbrella Application](@/glossary/umbrella-application.md) - Per-app supervision tree isolation
- [Elixir](@/glossary/elixir.md) - Language providing supervision tree primitives
- [SEADF](@/glossary/seadf.md) - Platform-level self-healing complementing OTP supervision

## See Also

- [Technologies](@/technologies/_index.md) - Technology stack details
- [Architecture](@/architecture/_index.md) - Platform architecture overview
