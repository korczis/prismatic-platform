+++
title = "GenStage"
weight = 27
[extra]
category = "otp"
description = "Elixir library for building data processing pipelines with built-in backpressure, enabling producers, consumers, and producer-consumers to exchange events at sustainable rates."
related_terms = ["otp", "genserver", "supervision-tree", "seadf", "broadway"]
+++

## Definition

GenStage is an Elixir library that provides a framework for building data processing pipelines with built-in demand-driven backpressure. It defines three roles -- producers (emit events), consumers (absorb events), and producer-consumers (both receive and emit) -- connected into directed acyclic graphs where data flows from producers to consumers at a rate the consumers can sustain.

The key innovation of GenStage is its demand model: consumers tell producers how many events they can handle, preventing producers from overwhelming slow consumers. This eliminates buffer overflow and memory exhaustion issues common in naive pipeline architectures.

## Context in Prismatic

The Prismatic Platform uses GenStage patterns in the [SEADF](@/glossary/seadf.md) pipeline for processing intelligence data, quality scan results, and agent telemetry streams. The scanner subsystem collects raw data (producer), normalizes and enriches it (producer-consumer stages), and delivers structured output to storage and analysis consumers.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Demand-Driven** | Consumers request events they can handle; producers never push unsolicited |
| **Backpressure** | Automatic rate limiting propagates upstream through the pipeline |
| **Dispatcher** | Configurable event routing: broadcast, demand, partition |
| **Batching** | ConsumerSupervisor for spawning per-event worker processes |

## Related Terms

- [OTP](@/glossary/otp.md) - GenStage builds on OTP GenServer behavior
- [GenServer](@/glossary/genserver.md) - Underlying process behavior for each stage
- [Supervision Tree](@/glossary/supervision-tree.md) - Pipeline stages run under supervision
- [SEADF](@/glossary/seadf.md) - Platform framework using GenStage patterns

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
