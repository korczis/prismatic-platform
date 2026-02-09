+++
title = "Backpressure"
weight = 30
[extra]
category = "pattern"
description = "Flow control mechanism where consumers signal producers to slow down when overwhelmed, preventing buffer overflow and memory exhaustion in data pipelines."
related_terms = ["genserver", "otp", "seadf", "broadway"]
+++

## Definition

Backpressure is a flow control mechanism in which downstream consumers communicate their capacity to upstream producers, preventing faster producers from overwhelming slower consumers. Without backpressure, a fast producer will fill unbounded buffers until memory is exhausted, crash the consumer process, or cause silent data loss through dropped messages.

In the Elixir ecosystem, backpressure is implemented natively through GenStage's demand-driven model: consumers request a specific number of events, and producers emit only what is demanded. This pull-based approach contrasts with push-based systems that rely on buffering and hope.

## Context in Prismatic

Backpressure is critical in the Prismatic Platform's data processing pipelines. The [SEADF](@/glossary/seadf.md) scanner subsystem, intelligence collection pipelines, and telemetry aggregation all implement backpressure to handle variable-rate data sources without resource exhaustion. Agent task queues use backpressure to prevent overloading when many agents generate concurrent work items.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Demand-Driven** | Consumers pull data at their sustainable rate |
| **Buffer Bounded** | Explicit limits prevent memory exhaustion |
| **Propagation** | Pressure signals travel upstream through the pipeline |
| **Adaptive** | Rate adjusts dynamically to consumer capacity |

## Related Terms

- [GenServer](@/glossary/genserver.md) - Process receiving backpressure signals
- [OTP](@/glossary/otp.md) - Runtime providing process communication
- [SEADF](@/glossary/seadf.md) - Pipeline framework implementing backpressure

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
