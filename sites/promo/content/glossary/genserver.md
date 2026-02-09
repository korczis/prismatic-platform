+++
title = "GenServer"
weight = 37
[extra]
description = "OTP generic server behaviour for building stateful processes"
category = "elixir"
related_terms = ["otp", "supervision-tree", "ets", "behaviour", "registry-otp", "backpressure", "beam", "cascade", "channel", "connection-pooling", "dynamic-supervisor", "genstage", "hot-code-reload", "liveview", "message-passing", "pvm", "supervisor", "telemetry"]
+++

## Definition

GenServer is an OTP behaviour that abstracts the common client-server interaction pattern into a generic module. It provides a standardized interface for synchronous calls, asynchronous casts, and info message handling, while managing process state, crash recovery, and lifecycle callbacks. Every stateful entity in an OTP application should be backed by a GenServer process.

## Context

Within the Prismatic Platform, GenServer is the fundamental building block for stateful components. The StackConversation GenServer (1,128 lines) manages stack-based conversation state with ETS-backed persistence. The SessionLifecycle GenServer (905 lines) manages session hooks with circuit breaker patterns. Quality Floor Guardian, Agent Registry, and SEADF subsystems all use GenServer processes under supervision trees. The platform's OTP-first mandate means every piece of mutable state has its own GenServer process.

## See Also

- [OTP](/glossary/otp/) - The framework providing GenServer
- [Supervision Tree](/glossary/supervision-tree/) - Process monitoring for GenServers
- [ETS](/glossary/ets/) - In-memory storage often backing GenServer state
- [Behaviour](/glossary/behaviour/) - The callback mechanism GenServer implements
