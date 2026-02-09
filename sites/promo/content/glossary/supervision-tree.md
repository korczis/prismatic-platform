+++
title = "Supervision Tree"
weight = 38
[extra]
description = "Hierarchical process monitoring with configurable restart strategies"
category = "elixir"
related_terms = ["genserver", "otp", "umbrella-application", "3nl", "agent", "beam", "cascade", "chaos-engineering", "circuit-breaker", "connection-pooling", "dynamic-supervisor", "ecto", "genstage", "process-isolation", "pvm", "self-healing", "supervisor"]
+++

## Definition

A Supervision Tree is an OTP pattern for organizing processes into a hierarchy where supervisor processes monitor their children and apply restart strategies when failures occur. Strategies include `:one_for_one` (restart only the failed child), `:one_for_all` (restart all children), and `:rest_for_one` (restart the failed child and all children started after it). This enables fault-tolerant systems that self-heal from process crashes.

## Context

Within the Prismatic Platform, supervision tree design is a mandatory prerequisite before writing any code. The platform mandate states "Process for every stateful entity" and "Supervision tree documented." Each of the 90 umbrella applications maintains its own supervision tree. The meta-rule "If the same solution could be written identically in Node.js, it's WRONG" ensures that supervision trees are used rather than try-catch error handling patterns.

## See Also

- [GenServer](/glossary/genserver/) - Processes managed by supervision trees
- [OTP](/glossary/otp/) - Framework providing supervisor behaviours
- [Umbrella Application](/glossary/umbrella-application/) - Per-app supervision trees
- [AutoHeal](/glossary/autoheal/) - Platform-level self-repair complementing OTP supervision
