+++
title = "Ollama"
weight = 46
[extra]
category = "ai"
description = "Local AI model runtime enabling on-premise execution of large language models, providing API-compatible inference without external cloud dependencies."
related_terms = ["aiad", "otp", "nabla-infinity", "autoevolve"]
+++

## Definition

Ollama is an open-source tool for running large language models locally on commodity hardware. It provides a simple CLI and REST API for downloading, managing, and serving LLM models, with an API interface compatible with the OpenAI API format. This enables applications built for cloud AI providers to seamlessly fall back to local inference without code changes.

Ollama supports quantized model formats that reduce memory requirements, making it practical to run 7B-20B parameter models on machines with 8-16GB RAM. Models run entirely on-premise with no data leaving the local network.

## Context in Prismatic

The Prismatic Platform integrates Ollama as its local AI inference layer, enabling operation without external API dependencies. The Ollama Coordinator Agent manages model selection, health monitoring, and fallback behavior. Primary models include qwen3-coder (7B, <3s response), gpt-oss:20b (20B, <5s response), and deepseek-coder (6.7B, <3s response). The platform automatically falls back to cloud providers when local inference quality is insufficient, and routes back to local models when appropriate.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Local Execution** | Models run on-premise; no data leaves the network |
| **API Compatible** | OpenAI-compatible REST API for drop-in replacement |
| **Model Management** | Pull, run, and manage multiple models via CLI |
| **Quantization** | Reduced-precision models for lower memory requirements |
| **GPU Acceleration** | Optional GPU support for faster inference |
| **Multi-Model** | Run multiple models simultaneously |

## Related Terms

- [AIAD](@/glossary/aiad.md) - Agent framework consuming LLM inference
- [OTP](@/glossary/otp.md) - Runtime managing Ollama client connections
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework validating LLM outputs

## See Also

- [Technologies](@/technologies/_index.md) - Full technology stack
