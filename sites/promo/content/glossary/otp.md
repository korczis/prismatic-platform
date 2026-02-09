+++
title = "OTP"
weight = 40
[extra]
description = "Open Telecom Platform - Erlang/Elixir application framework for fault-tolerant systems"
category = "elixir"
abbreviation = "OTP"
related_terms = ["genserver", "supervision-tree", "ets", "behaviour", "elixir", "hot-code-reload", "3nl", "agent", "backpressure", "beam", "broadway", "circuit-breaker", "dynamic-supervisor", "ecto", "genstage", "hex", "liveview", "message-passing", "mix-task", "ollama", "openapi", "phoenix", "postgresql", "process-isolation", "protocol", "pvm", "release", "supervisor", "telemetry", "umbrella", "umbrella-application"]
+++

## Definition

The Open Telecom Platform (OTP) is a collection of libraries, design principles, and middleware for building fault-tolerant, concurrent, distributed systems in Erlang and Elixir. OTP provides behaviours (GenServer, Supervisor, Application, GenStage), the BEAM virtual machine for lightweight process management, and patterns for building systems that self-heal from failures through supervision trees.

## Context

The Prismatic Platform is built OTP-first, meaning every architectural decision starts with OTP patterns rather than conventional web application patterns. The mandatory rule "If the same solution could be written identically in Node.js, it's WRONG" enforces idiomatic OTP usage. With 90 umbrella applications, each running its own supervision tree, the platform leverages OTP's process isolation for fault containment, its message-passing for agent coordination, and its hot code loading for zero-downtime deployments.

## See Also

- [GenServer](/glossary/genserver/) - Core OTP behaviour for stateful processes
- [Supervision Tree](/glossary/supervision-tree/) - OTP fault tolerance pattern
- [ETS](/glossary/ets/) - OTP in-memory storage
- [Behaviour](/glossary/behaviour/) - OTP callback specification mechanism
