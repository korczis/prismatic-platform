+++
title = "Message Passing"
weight = 32
[extra]
category = "otp"
description = "BEAM's fundamental communication mechanism where processes exchange data by sending immutable messages to each other's mailboxes, enforcing isolation and enabling distribution."
related_terms = ["beam", "genserver", "otp", "pubsub"]
+++

## Definition

Message passing is the sole mechanism by which [BEAM](@/glossary/beam.md) processes communicate. Processes cannot access each other's memory directly; instead, they send messages that are copied into the recipient's mailbox. The recipient process selectively matches and retrieves messages using `receive` blocks or [GenServer](@/glossary/genserver.md) callbacks.

This model eliminates entire categories of concurrency bugs -- race conditions on shared memory, lock contention, deadlocks from lock ordering -- because there is no shared mutable state. It also enables transparent distribution: sending a message to a process on another BEAM node uses the same syntax as local messaging.

## Context in Prismatic

Message passing is the communication backbone of the Prismatic Platform. Agent coordination, telemetry event propagation, supervision signals, PubSub notifications, and inter-application communication all use BEAM message passing. The platform's distributed architecture relies on message passing transparency to operate across multiple BEAM nodes.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Asynchronous** | `send/2` returns immediately; recipient processes at its own pace |
| **Copy Semantics** | Messages copied into recipient heap; no shared references |
| **Selective Receive** | Recipient pattern-matches on message shape |
| **Ordered Per-Pair** | Messages between two specific processes arrive in send order |
| **Distribution** | Same API for local and remote (cross-node) messaging |

## Related Terms

- [BEAM](@/glossary/beam.md) - Virtual machine implementing the message passing runtime
- [GenServer](@/glossary/genserver.md) - Abstraction over raw message passing
- [OTP](@/glossary/otp.md) - Framework patterns built on message passing

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
