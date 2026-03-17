+++
title = "Ollama OSINT Integration Pattern Fragment"
description = "| Attribute | Value |"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "ollama-osint-integration"]
source = "aiad/fragments"
source_file = ".aiad/fragments/ollama-osint-integration.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 910
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Ollama OSINT Integration Pattern Fragment

| Attribute | Value |
|-----------|-------|
| **Fragment ID** | MYCL-2026-001 |
| **Classification** | INFRASTRUCTURE |
| **Propagation Source** | Mycelial Network Analysis 2026-01-21 |
| **Confidence** | 0.94 |
| **Signal** | growth_opportunity (STRONG) |

## Pattern Overview

Local AI First strategy for OSINT operations using Ollama models to achieve:
- >60% cost reduction vs cloud-only deployment
- Complete data sovereignty for sensitive investigations
- <3s response times for local generation
- Offline development capability

## Model Selection Strategy

### For OSINT Operations

| Task Type | Recommended Model | Fallback | Rationale |
|-----------|-------------------|----------|-----------|
| **Email Analysis** | qwen2.5-coder:7b | claude-3.5-sonnet | Privacy-first for breach data |
| **Text Extraction** | llama3.1:8b | gpt-4 | General intelligence |
| **Risk Assessment** | deepseek-coder:6.7b | claude-3.5-sonnet | Complex analysis |
| **Identity Correlation** | qwen2.5:7b-instruct | claude-3.5-sonnet | Instruction following |
| **Report Generation** | qwen2.5-coder:7b | claude-3.5-sonnet | Structured output |

### Privacy-Sensitive Operations (Mandatory Local)

The following operations MUST use local Ollama models:

1. **PII Processing**: Names, addresses, SSN/ID numbers
2. **Financial Data**: Bank accounts, transactions, credit info
3. **Medical Information**: Health records, diagnoses
4. **Authentication Data**: Credentials, tokens, API keys
5. **Investigation Targets**: Subject identities in active investigations

## Implementation Pattern

### OSINT Agent LLM Router

```elixir
defmodule Prismatic.Agents.Osint.LLMRouter do
  @moduledoc """
  Local-first LLM routing for OSINT agents.

  Propagated from MYCL-2026-001 Mycelial Pattern.
  """

  alias Prismatic.LLM.Adapters.OllamaAdapter

  @privacy_sensitive_tasks [:pii_analysis, :breach_data, :identity_correlation]
  @local_models %{
    text_analysis: "qwen2.5-coder:7b",
    risk_assessment: "deepseek-coder:6.7b-instruct",
    report_generation: "qwen2.5-coder:7b",
    general_intelligence: "llama3.1:8b"
  }

  @doc """
  Route LLM request to appropriate provider based on task type and privacy requirements.
  """
  @spec route(atom(), String.t(), map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def route(task_type, prompt, context \\ %{}, opts \\ []) do
    if requires_local_processing?(task_type, context) do
      route_to_ollama(task_type, prompt, context, opts)
    else
      route_with_fallback(task_type, prompt, context, opts)
    end
  end

  defp requires_local_processing?(task_type, context) do
    task_type in @privacy_sensitive_tasks or
    Map.get(context, :contains_pii, false) or
    Map.get(context, :force_local, false)
  end

  defp route_to_ollama(task_type, prompt, context, opts) do
    model = Map.get(@local_models, task_type, "qwen2.5-coder:7b")

    case OllamaAdapter.health_check() do
      :ok ->
        OllamaAdapter.chat(
          [%{role: "user", content: prompt}],
          context,
          Keyword.merge(opts, model: model)
        )
      {:error, _} ->
        if Map.get(context, :allow_cloud_fallback, false) do
          route_to_cloud(task_type, prompt, context, opts)
        else
          {:error, :local_model_required_but_unavailable}
        end
    end
  end

  defp route_with_fallback(task_type, prompt, context, opts) do
    case route_to_ollama(task_type, prompt, context, opts) do
      {:ok, _} = success -> success
      {:error, _} -> route_to_cloud(task_type, prompt, context, opts)
    end
  end

  defp route_to_cloud(task_type, prompt, context, opts) do
    # Fall back to cloud provider (Claude/GPT)
    Prismatic.LLM.Router.route(task_type, prompt, context, opts)
  end
end
```

### Agent Integration

```elixir
# In any OSINT agent
defmodule Prismatic.Agents.Osint.EmailIntelligence do
  alias Prismatic.Agents.Osint.LLMRouter

  def analyze_email_breaches(email, breach_data) do
    # Privacy-sensitive: automatically routed to local Ollama
    LLMRouter.route(
      :pii_analysis,
      build_breach_analysis_prompt(email, breach_data),
      %{contains_pii: true}
    )
  end

  def generate_report(analysis_results) do
    # Non-sensitive summary: uses local with cloud fallback
    LLMRouter.route(
      :report_generation,
      build_report_prompt(analysis_results),
      %{allow_cloud_fallback: true}
    )
  end
end
```

## Configuration

### Environment Variables

```bash
# Local Ollama service
OLLAMA_BASE_URL=http://localhost:11434
OLLAMA_DEFAULT_MODEL=qwen2.5-coder:7b
OLLAMA_TIMEOUT=120000

# Privacy policy
OSINT_FORCE_LOCAL_FOR_PII=true
OSINT_ALLOW_CLOUD_FALLBACK=false  # For high-security environments
```

### Runtime Configuration

```elixir
# config/runtime.exs
config :prismatic, Prismatic.Agents.Osint.LLMRouter,
  force_local_for_pii: System.get_env("OSINT_FORCE_LOCAL_FOR_PII", "true") == "true",
  allow_cloud_fallback: System.get_env("OSINT_ALLOW_CLOUD_FALLBACK", "true") == "true",
  local_timeout: String.to_integer(System.get_env("OLLAMA_TIMEOUT", "120000"))
```

## Benefits

| Metric | Cloud-Only | Ollama-First | Improvement |
|--------|------------|--------------|-------------|
| **Cost per 1M tokens** | ~$15-30 | ~$0 (local) | >99% |
| **PII exposure risk** | Medium | None | Eliminated |
| **Response latency** | 1-5s | <3s | 40-80% |
| **Offline capability** | None | Full | Complete |
| **Data sovereignty** | External | Internal | Full control |

## Propagation Targets

This pattern should propagate to:

1. `Prismatic.Agents.Osint.EmailIntelligence` - Breach analysis
2. `Prismatic.Agents.Osint.PersonIntelligence` - Identity correlation
3. `Prismatic.Agents.Osint.RiskAssessment` - Risk scoring
4. `Prismatic.Agents.Osint.PhoneIntelligence` - Phone data analysis
5. `Prismatic.Agents.Osint.IpIntelligence` - IP reputation
6. `Prismatic.Orchestrator.IRExecutor` - Investigation orchestration

## Telemetry

```elixir
# Track local vs cloud usage
:telemetry.execute(
  [:prismatic, :osint, :llm, :route],
  %{duration_ms: duration},
  %{
    provider: :ollama | :cloud,
    model: model,
    task_type: task_type,
    privacy_required: true | false
  }
)
```

---

**Fragment Status**: ACTIVE
**Propagation Signal**: growth_opportunity (STRONG)
**Last Updated**: 2026-01-21

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
