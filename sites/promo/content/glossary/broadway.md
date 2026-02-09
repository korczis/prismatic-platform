+++
title = "Broadway"
weight = 15
[extra]
category = "architecture"
description = "Concurrent, multi-stage data ingestion and processing framework built on GenStage for building robust data pipelines."
related_terms = ["genstage", "backpressure", "otp"]
+++

## Definition

Broadway is an Elixir library for building concurrent, multi-stage data ingestion and processing pipelines. Built on top of GenStage, it provides automatic batching, graceful shutdown, back-pressure management, and built-in fault tolerance. Broadway abstracts the complexity of concurrent data processing into a declarative pipeline definition.

Broadway pipelines consist of producers (data sources), processors (transformation logic), and batchers (output grouping), all managed with automatic concurrency control.

## Context in Prismatic

The Prismatic Platform uses Broadway for high-throughput data processing scenarios including OSINT feed ingestion, security event processing, and bulk asset discovery in the Perimeter module. Broadway's back-pressure mechanisms integrate naturally with the platform's GenStage infrastructure and OTP supervision patterns.

## Key Characteristics

- **Automatic Batching**: Groups messages for efficient bulk processing
- **Back-Pressure**: Prevents pipeline overload through GenStage demand
- **Fault Tolerance**: Failed messages are retried or dead-lettered automatically
- **Concurrency Control**: Configurable processor and batcher concurrency

## Related Terms

- [GenStage](@/glossary/genstage.md) - Foundation library Broadway builds upon
- [Backpressure](@/glossary/backpressure.md) - Flow control mechanism
- [OTP](@/glossary/otp.md) - Framework providing supervision for Broadway processes

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
