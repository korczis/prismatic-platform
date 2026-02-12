+++
title = "Inference"
weight = 36
[extra]
category = "technology"
description = "Executing a trained AI model to generate predictions or outputs"
related_terms = ["ollama", "beam", "telemetry", "observability", "rate-limiting", "backpressure"]
+++

## Definition

Inference is the process of running a trained AI model to produce outputs from new inputs, as opposed to training which adjusts model weights. In production systems, inference encompasses tokenizing input, feeding it through the model's neural network, sampling output tokens, and decoding the result. Inference performance is measured by latency (time to first token, time to completion), throughput (tokens per second), and resource consumption (memory, GPU utilization). Optimizations include quantization, batching, KV-cache management, and speculative decoding.

## Context in Prismatic

The Prismatic Platform runs inference workloads through Ollama's local AI infrastructure, achieving sub-3-second response times with 7B-20B parameter models (qwen3-coder, gpt-oss:20b, deepseek-coder). Inference requests from the 434 AIAD agents are managed with backpressure and rate limiting to prevent resource exhaustion on the host machine. The Ollama Coordinator Agent monitors inference latency and memory consumption via telemetry, automatically falling back to cloud providers when local inference performance degrades below configured thresholds. The platform targets less than 8GB memory usage per inference session.

## Key Characteristics

- **Latency Sensitivity**: Time-to-first-token and total generation time directly impact user experience
- **Resource Management**: GPU memory, CPU utilization, and concurrent request limits require careful balancing
- **Quantization Tradeoffs**: Lower precision (INT4, INT8) reduces memory and speeds inference at some quality cost
- **Batching Efficiency**: Grouping multiple requests improves throughput but increases individual request latency

## Related Terms

- [Ollama](@/glossary/ollama.md) - Local AI runtime executing inference for platform models
- [Backpressure](@/glossary/backpressure.md) - Flow control preventing inference request overload
- [Rate Limiting](@/glossary/rate-limiting.md) - Request throttling protecting inference resources
- [Telemetry](@/glossary/telemetry.md) - Metrics system monitoring inference performance
- [Observability](@/glossary/observability.md) - Monitoring infrastructure tracking inference health

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
