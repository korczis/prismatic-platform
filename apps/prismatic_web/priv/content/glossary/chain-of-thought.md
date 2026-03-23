+++
title = "Chain of Thought"
weight = 50
[extra]
description = "A prompting and reasoning technique where large language models decompose complex problems into sequential intermediate steps before reaching a conclusion"
category = "ai-ml"
related_terms = ["ai-agent", "ai-inference", "confidence", "ai-model", "agent-orchestration"]
complexity_level = "intermediate"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["chain-of-thought", "CoT", "LLM reasoning", "prompt engineering", "step-by-step", "glossary", "Prismatic Platform"]
tags = ["glossary", "ai-ml", "reasoning"]
quality_score = 78
see_also = ["capabilities", "agents"]
image = "/images/sections/glossary.png"
image_alt = "Chain of Thought - Prismatic Platform"
+++

## Definition & Overview

Chain of Thought (CoT) is a reasoning technique used with large language models (LLMs) where the model is prompted or trained to produce intermediate reasoning steps before arriving at a final answer. Rather than generating a direct response to a complex query, CoT forces the model to externalize its reasoning process -- breaking a problem into sub-problems, evaluating each sequentially, and building toward a conclusion through logical progression.

The technique was formally introduced by Wei et al. (2022) at Google Research, demonstrating that simply adding "Let's think step by step" to prompts could dramatically improve performance on arithmetic, commonsense, and symbolic reasoning tasks. Since then, CoT has evolved into several variants: zero-shot CoT (no examples needed), few-shot CoT (reasoning examples provided), and self-consistency CoT (multiple reasoning paths sampled and aggregated).

In the Prismatic Platform, Chain of Thought is fundamental to how the 1,085 AIAD agents reason about complex OSINT investigations, security assessments, and due diligence operations. The NABLA Infinity framework's requirement for provenance-traceable beliefs effectively mandates CoT -- every conclusion must carry its full derivation chain. This aligns CoT with the platform's epistemic axiom of Provenance Mandatory, where all beliefs must be traceable to their origins.

## Technical Deep Dive

### CoT Variants and Trade-offs

| Variant | Description | Latency | Accuracy | Token Cost |
|---------|-------------|---------|----------|------------|
| **Zero-shot CoT** | "Think step by step" | Low | Good | 1.5-2x |
| **Few-shot CoT** | Examples with reasoning | Medium | Better | 3-5x |
| **Self-consistency** | Multiple paths, majority vote | High | Best | 5-10x |
| **Tree of Thought** | Branching exploration | Very High | Excellent | 10-20x |
| **Chain of Verification** | CoT + self-verification | High | Best | 5-8x |

### Agent Reasoning Pipeline

```elixir
defmodule PrismaticAgents.ReasoningPipeline do
  @moduledoc """
  Implements Chain of Thought reasoning for AIAD agents.
  Each reasoning step produces an auditable intermediate result
  that satisfies NABLA's Provenance Mandatory axiom.
  """

  @type reasoning_step :: %{
    step_id: non_neg_integer(),
    input: String.t(),
    reasoning: String.t(),
    intermediate_conclusion: String.t(),
    confidence: float(),
    sources: [String.t()]
  }

  @spec reason(String.t(), keyword()) :: {:ok, [reasoning_step()]} | {:error, atom()}
  def reason(query, opts \\ []) do
    max_steps = Keyword.get(opts, :max_steps, 10)
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.95)

    steps = decompose_problem(query)

    steps
    |> Enum.take(max_steps)
    |> Enum.reduce_while({:ok, []}, fn step, {:ok, acc} ->
      case execute_reasoning_step(step, acc) do
        {:ok, result} when result.confidence >= confidence_threshold ->
          {:halt, {:ok, Enum.reverse([result | acc])}}

        {:ok, result} ->
          {:cont, {:ok, [result | acc]}}

        {:error, reason} ->
          {:halt, {:error, reason}}
      end
    end)
  end

  @spec execute_reasoning_step(map(), [reasoning_step()]) :: {:ok, reasoning_step()} | {:error, atom()}
  defp execute_reasoning_step(step, prior_steps) do
    context = build_context(prior_steps)

    {:ok, %{
      step_id: length(prior_steps) + 1,
      input: step.description,
      reasoning: "Based on #{context}, analyzing #{step.description}",
      intermediate_conclusion: step.expected_output,
      confidence: calculate_step_confidence(step, prior_steps),
      sources: step.sources
    }}
  end

  defp decompose_problem(query) do
    [%{description: query, expected_output: "analysis", sources: []}]
  end

  defp build_context(steps) do
    steps
    |> Enum.map(& &1.intermediate_conclusion)
    |> Enum.join(" -> ")
  end

  defp calculate_step_confidence(step, prior_steps) do
    base = 0.7
    evidence_bonus = length(step.sources) * 0.05
    chain_penalty = length(prior_steps) * 0.02
    min(base + evidence_bonus - chain_penalty, 1.0)
  end
end
```

### CoT in NABLA Context

The NABLA Infinity framework enriches standard CoT with epistemic rigor:

| NABLA Axiom | CoT Enhancement |
|-------------|-----------------|
| **Signal Plurality** | Each reasoning step must cite 2+ independent sources |
| **Contradiction Preservation** | Conflicting evidence preserved as branching reasoning paths |
| **Provenance Mandatory** | Every intermediate conclusion carries full derivation chain |
| **Time Decay** | Reasoning steps timestamped; older evidence weighted lower |
| **Unknown Valid** | "Insufficient data" is a valid intermediate conclusion |

## Architecture & Implementation

In the Prismatic Platform, CoT is not merely a prompting strategy -- it is an architectural pattern embedded in the agent execution pipeline. Every AIAD agent that performs analytical work (OSINT investigation, security assessment, due diligence research) uses a structured reasoning pipeline that captures and persists each intermediate step.

The reasoning pipeline operates as a GenServer that maintains the current chain state and publishes each step via PubSub for real-time dashboard updates. This allows operators monitoring an OSINT investigation to see not just the final conclusion but the full reasoning chain that produced it -- critical for audit compliance and epistemic accountability.

Self-consistency is implemented through the Purple Team's synthesis process. When multiple agents investigate the same target, their independent reasoning chains are compared by the `purple-coordinator` agent. Contradictions between chains trigger the Contradiction Preservation axiom rather than being silently resolved, ensuring that conflicting evidence is surfaced to human operators.

## Usage in Prismatic Platform

The OSINT toolbox's 157 tools generate raw intelligence signals, but it is the CoT reasoning pipeline that transforms these signals into actionable intelligence. When an operator initiates a comprehensive investigation, multiple agents run concurrent CoT chains against different data sources. The `blue-signal-aggregator` then cross-correlates the intermediate steps across chains, identifying convergent and divergent reasoning paths.

The Academy's learning system teaches CoT methodology through the OSINT Signal Synthesis topic (GRACE framework) and the Advanced Threat Hunting topic (HUNTER framework). Learners practice constructing multi-step reasoning chains using real (anonymized) case data, with the platform automatically evaluating chain quality against expert-constructed reference chains.

For the Ollama local AI integration, CoT prompting is automatically injected into queries to compensate for the smaller model sizes (7B-20B parameters). The Ollama Coordinator Agent monitors reasoning quality and automatically falls back to cloud models when local CoT chains show low coherence scores.

## Cross-References

- [AI Agent](@/glossary/ai-agent.md) - autonomous entities that use CoT for reasoning
- **Confidence** - certainty level produced by CoT chains
- **Confidence Score** - numerical reliability metric from reasoning
- [AI Inference](@/glossary/ai-inference.md) - model execution underlying CoT
- [Agent Orchestration](@/glossary/agent-orchestration.md) - multi-agent CoT coordination
- **Livebooks**: `livebooks/domains/ai_agents/` - interactive CoT experimentation
- **Academy**: OSINT Signal Synthesis (GRACE framework) teaches structured reasoning

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
