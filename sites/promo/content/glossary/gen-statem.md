+++
title = "GenStatem"
weight = 38
[extra]
category = "technology"
description = "OTP state machine behaviour for modeling complex stateful protocols"
related_terms = ["genserver", "otp", "behaviour", "supervision-tree", "beam", "message-passing"]
+++

## Definition

GenStatem (`:gen_statem`) is an OTP behaviour for building finite state machines and event-driven state processes on the BEAM virtual machine. Unlike GenServer, which manages arbitrary state, GenStatem enforces explicit state transitions with callback functions per state, making complex protocols, handshakes, and multi-phase workflows type-safe and auditable. It supports both callback mode and state-enter mode, where entry actions execute automatically when transitioning between states.

## Context in Prismatic

Within the Prismatic Platform, GenStatem models complex multi-phase workflows where explicit state transitions are critical. Protocol handshakes in the EASM scanner pipeline, multi-step compliance assessments in Prismatic Perimeter, and agent lifecycle management across the 434 runtime agents all benefit from state machine modeling. The platform's OTP-first mandate favors GenStatem over ad-hoc state tracking whenever a process has well-defined states and transitions.

## Key Characteristics

- **Explicit State Transitions**: Each state has dedicated callback handlers, preventing invalid state jumps
- **State-Enter Callbacks**: Automatic actions on state entry enable clean resource allocation and teardown per phase
- **Event-Driven Processing**: Both internal and external events drive transitions with full pattern matching
- **Timeout Management**: Built-in state timeouts, event timeouts, and generic timeouts for complex temporal logic

## Related Terms

- [GenServer](@/glossary/genserver.md) - Simpler stateful process behaviour for non-FSM use cases
- [OTP](@/glossary/otp.md) - Framework providing GenStatem and other standard behaviours
- [Behaviour](@/glossary/behaviour.md) - Callback mechanism that GenStatem implements
- [Supervision Tree](@/glossary/supervision-tree.md) - Process monitoring ensuring state machine fault tolerance
- [BEAM](@/glossary/beam.md) - Virtual machine executing GenStatem processes

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
