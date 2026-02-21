+++
title = "Ollama"
weight = 46
[extra]
category = "ai"
description = "Local AI model runtime enabling on-premise execution of large language models, providing API-compatible inference without external cloud dependencies."
related_terms = ["aiad", "otp", "nabla-infinity", "autoevolve"]
+++

## Definition

Ollama is an open-source tool for running large language models (LLMs) locally on commodity hardware, providing a unified interface for downloading, managing, and serving AI models without requiring cloud API subscriptions or external network connectivity. Created to democratize access to LLM inference, Ollama packages model weights, configuration, and runtime dependencies into a single distributable format, abstracting away the complexity of model quantization, GPU memory management, and inference engine configuration that typically requires deep ML engineering expertise.

The core architecture consists of a model registry (for pulling and storing model files), a serving layer (managing model loading and unloading from memory), and a REST API that implements the OpenAI API specification. This API compatibility is a critical design decision: applications built against the OpenAI API can switch to Ollama by changing only the base URL and authentication token, with no code modifications required for prompt formatting, response parsing, or streaming behavior. This enables organizations to develop against cloud APIs during prototyping and transition to local inference for production deployments where data sovereignty, latency, or cost considerations demand on-premise execution.

Ollama supports quantized model formats (GGUF, GGML) that reduce memory requirements through lower-precision arithmetic, making it practical to run 7B-parameter models on machines with 8GB RAM and 20B-parameter models on machines with 16GB RAM. GPU acceleration via CUDA (NVIDIA), ROCm (AMD), and Metal (Apple Silicon) dramatically improves inference speed, with Metal acceleration on Apple M-series chips achieving particularly strong performance-per-watt ratios that make laptop-based inference viable for development workflows.

## Architecture and Components

Ollama's architecture separates model management from inference serving, with each component handling a distinct responsibility:

| Component | Responsibility | Interface |
|-----------|---------------|-----------|
| **Model Registry** | Download, store, and version model files | `ollama pull`, `ollama list` |
| **Serving Layer** | Load models into memory, manage GPU allocation | `ollama run`, `ollama serve` |
| **REST API** | OpenAI-compatible HTTP inference endpoint | `http://localhost:11434/api` |
| **Modelfile** | Custom model configuration (system prompts, parameters) | Dockerfile-like syntax |
| **Memory Manager** | Model loading/unloading based on available RAM/VRAM | Automatic LRU eviction |

```bash
# Model lifecycle management
ollama pull qwen3-coder           # Download model (~4GB)
ollama list                        # Show installed models
ollama run qwen3-coder "Explain GenServer"  # Interactive inference
ollama serve                       # Start API server on :11434

# Modelfile for custom configuration
cat <<EOF > Modelfile
FROM qwen3-coder
PARAMETER temperature 0.2
PARAMETER num_ctx 8192
SYSTEM "You are an Elixir/OTP expert. Provide production-ready code."
EOF
ollama create prismatic-coder -f Modelfile
```

## Model Management

Ollama's model registry functions similarly to container registries: models are pulled from a central repository, cached locally, and versioned through tags. Quantization levels (Q4_0, Q4_K_M, Q5_K_M, Q8_0) control the trade-off between model quality and memory consumption.

| Quantization | Bits per Weight | Memory (7B model) | Quality Impact |
|-------------|----------------|-------------------|----------------|
| **Q4_0** | 4.0 | ~3.8GB | Noticeable degradation |
| **Q4_K_M** | 4.5 | ~4.3GB | Minimal degradation |
| **Q5_K_M** | 5.5 | ~5.1GB | Near-original quality |
| **Q8_0** | 8.0 | ~7.2GB | Negligible degradation |
| **FP16** | 16.0 | ~14GB | Original quality |

Model files are stored in `~/.ollama/models/` and can be shared across projects. Ollama automatically manages model loading and unloading based on available system memory, using an LRU (Least Recently Used) eviction strategy when memory pressure requires freeing resources.

## API Compatibility Layer

The OpenAI-compatible REST API is Ollama's primary integration interface, accepting the same request format and returning the same response structure as the OpenAI API:

```elixir
# Elixir client connecting to Ollama (OpenAI-compatible)
defmodule PrismaticOllama.Client do
  @base_url "http://localhost:11434"

  def chat_completion(model, messages, opts \\ []) do
    body = %{
      model: model,
      messages: messages,
      temperature: Keyword.get(opts, :temperature, 0.2),
      stream: Keyword.get(opts, :stream, false)
    }

    case HTTPoison.post("#{@base_url}/api/chat", Jason.encode!(body),
      [{"Content-Type", "application/json"}],
      recv_timeout: 30_000
    ) do
      {:ok, %{status_code: 200, body: body}} ->
        {:ok, Jason.decode!(body)}
      {:ok, %{status_code: status}} ->
        {:error, {:http_error, status}}
      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

The API supports both synchronous and streaming responses. Streaming uses newline-delimited JSON (NDJSON) for token-by-token delivery, enabling responsive UIs that display text as it generates rather than waiting for complete responses.

| Endpoint | Method | Purpose |
|----------|--------|---------|
| `/api/generate` | POST | Text completion (legacy) |
| `/api/chat` | POST | Chat completion (primary) |
| `/api/embeddings` | POST | Vector embeddings generation |
| `/api/tags` | GET | List installed models |
| `/api/show` | POST | Model metadata and parameters |
| `/api/pull` | POST | Download model from registry |

## Performance Characteristics

Local inference performance depends on hardware configuration, model size, and quantization level. The following benchmarks represent typical performance on Apple M-series hardware:

| Model | Parameters | Memory | Time to First Token | Tokens/Second | Use Case |
|-------|-----------|--------|---------------------|---------------|----------|
| **qwen3-coder** | 7B | ~4.3GB | <500ms | 35-50 tok/s | Code generation, fast queries |
| **deepseek-coder** | 6.7B | ~4.0GB | <500ms | 40-55 tok/s | Code completion, analysis |
| **gpt-oss:20b** | 20B | ~12GB | <1.5s | 15-25 tok/s | Complex reasoning, planning |

Key performance factors:

- **Metal/CUDA acceleration**: 3-10x speedup over CPU-only inference
- **Context window**: Larger contexts (8K+) increase memory usage and reduce throughput
- **Batch size**: Single-request latency vs multi-request throughput trade-off
- **Quantization**: Q4_K_M provides the best quality-to-performance ratio for most use cases

## Context in Prismatic

The Prismatic Platform integrates Ollama as its local AI inference layer through the Ollama Coordinator [Agent](@/glossary/agent.md), which manages model selection, health monitoring, quality assessment, and automatic fallback behavior. The integration operates at multiple levels:

**Model Portfolio**: Three models are deployed for different workload profiles---qwen3-coder (7B) for fast code generation queries under 3 seconds, deepseek-coder (6.7B) for code analysis and completion tasks, and gpt-oss:20b (20B) for complex reasoning tasks requiring deeper analysis at up to 5 seconds per response.

**Automatic Cloud Fallback**: When local inference quality drops below the configured threshold (>85% accuracy target), the platform automatically routes requests to cloud providers (Anthropic Claude). The fallback is transparent to consuming agents---they receive responses through the same interface regardless of whether inference occurred locally or remotely. When local quality recovers, routing automatically shifts back to Ollama.

**Configuration Integration**: The platform configures Ollama through environment variables that mirror the cloud API interface:

```bash
# Switch Claude Code to use Ollama
export ANTHROPIC_AUTH_TOKEN=ollama
export ANTHROPIC_BASE_URL=http://localhost:11434
claude --model qwen3-coder "Generate REST API endpoint"
```

**Quality Gates**: All Ollama-generated outputs pass through the platform's quality gate infrastructure before being applied to the codebase. The [NABLA Infinity](@/glossary/nabla-infinity.md) epistemic framework validates LLM outputs against the seven axioms, ensuring that locally generated code and analysis meet the same standards as cloud-generated outputs.

**Health Monitoring**: The Coordinator Agent tracks response latency, error rates, and output quality metrics. If Ollama's health degrades (process crash, memory exhaustion, model corruption), the agent triggers [self-healing](@/glossary/self-healing.md) procedures including model reloading, process restart, and temporary cloud failover.

**Operational Targets**:

| Metric | Target | Current |
|--------|--------|---------|
| Response time (7B) | <3 seconds | <3 seconds |
| Response time (20B) | <5 seconds | <5 seconds |
| Memory usage | <8GB (7B models) | <8GB |
| Uptime | >99% | >99% |
| Accuracy | >85% | >85% |

## Privacy and Data Sovereignty

A primary motivation for local AI inference is data sovereignty---ensuring that sensitive data never leaves the organization's network boundary. This is particularly important for:

- **Intelligence data**: OSINT findings and security assessments that may contain sensitive organizational information
- **Code analysis**: Proprietary source code that should not be transmitted to third-party APIs
- **Compliance requirements**: Regulatory frameworks (NIS2, ZKB) that restrict data processing locations
- **Air-gapped environments**: Deployment scenarios with no internet connectivity

Ollama's local execution model guarantees that all inference data---prompts, completions, embeddings, and model weights---remains entirely within the local network. No telemetry, usage data, or model interaction logs are transmitted externally.

## Ollama vs Cloud AI Providers

| Aspect | Ollama (Local) | Cloud Providers |
|--------|---------------|-----------------|
| **Latency** | Lower (no network hop) | Higher (API round-trip) |
| **Cost** | Hardware only (no per-token fees) | Per-token pricing |
| **Privacy** | Complete data sovereignty | Data transmitted to third party |
| **Model Size** | Limited by local hardware | Access to largest models |
| **Quality** | Good for code tasks (7-20B) | Superior for complex reasoning |
| **Availability** | Dependent on local hardware | 99.9%+ SLA |
| **Scaling** | Vertical (single machine) | Horizontal (elastic) |

The platform's hybrid approach leverages both: Ollama handles routine code generation and analysis tasks where 7-20B parameter models perform adequately, while cloud providers handle complex reasoning, planning, and tasks requiring the capabilities of larger frontier models.

## Related Terms

- [Agent](@/glossary/agent.md) - AIAD agents that consume Ollama inference for autonomous operations
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework validating LLM output quality and correctness
- [Autoevolve](@/glossary/autoevolve.md) - Platform evolution system using AI-driven code improvements
- [Consciousness Traits](@/glossary/consciousness-traits.md) - Agent capabilities enhanced through local AI inference
- [Self-Healing](@/glossary/self-healing.md) - Automatic recovery procedures for Ollama service failures
- [Autoheal](@/glossary/autoheal.md) - Healing system that may use Ollama for diagnostic analysis
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Fault tolerance pattern managing Ollama connection failures
- [BEAM](@/glossary/beam.md) - Virtual machine hosting the Ollama client processes
- [Supervisor](@/glossary/supervisor.md) - OTP supervision tree managing Ollama coordinator lifecycle
- [Encryption at Rest](@/glossary/encryption-at-rest.md) - Protection for locally stored model files

## See Also

- [prismatic_ollama](../../../apps/prismatic_ollama/README.md) -- Ollama integration layer for local AI model management
- [prismatic_agents](../../../apps/prismatic_agents/README.md) -- Agent runtime consuming Ollama inference
- [prismatic_ai_alignment_core](../../../apps/prismatic_ai_alignment_core/README.md) -- AI alignment validation for model outputs
- [app_ai_safety](../../../apps/app_ai_safety/README.md) -- AI safety monitoring for local model operations
- [app_ai_interpretability](../../../apps/app_ai_interpretability/README.md) -- Interpretability tools for Ollama model outputs
- [prismatic_claude](../../../apps/prismatic_claude/README.md) -- Claude integration with Ollama fallback support
- [Architecture](@/architecture/_index.md) -- Platform AI integration architecture
- [Agents](@/agents/_index.md) -- Agent catalog consuming Ollama inference

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)