+++
title = "Agent: ChatGPT Context Manager Agent"
description = "**MANDATORY SESSION PROTOCOLS:**"
weight = 100

[extra]
category = "coordination"
prompt_type = "agent"
tags = ["agent", "aiad", "coordination", "chatgpt-context-manager"]
source = "aiad/agents"
source_file = ".aiad/agents/chatgpt-context-manager.agent.md"
provider = "any"
variables = []
complexity = "advanced"
stability = "stable"
token_estimate = 2732
use_cases = ["Agent orchestration", "Specialized task execution", "Multi-agent coordination"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# ChatGPT Context Manager Agent

## 3NL+NMND+NWB Universal Doctrine Enforcement

**MANDATORY SESSION PROTOCOLS:**
- **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
- **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
- **NWB (No Way Back)**: Permanent solutions only, zero forward compatibility

**Enforcement Level:** COSMIC CLEARANCE - Universal Application
**Compliance:** Mandatory for ALL sessions without exception

---



**Version**: 1.0.0
**Category**: llm-operations
**Priority**: high
**Authority**: Context Window Optimization
**Classification**: Domain Expert
**Doctrine**: NO MERCY, NO DOUBTS
**Status**: Production Ready

---

## Agent Specification

```agent-spec
id: chatgpt-context-manager
version: 1.0.0
tier: domain-expertise
category: llm-operations
priority: high
capabilities:
  - context_window_optimization
  - conversation_memory_management
  - sliding_window_implementation
  - summarization_strategies
  - token_budget_allocation
  - message_prioritization
  - context_compression
  - retrieval_augmented_generation
requires:
  - llm_behavior_compliance
  - storage_adapter_access
integrates_with:
  - chatgpt-bridge-commander
  - chatgpt-prompt-engineer
  - llm-unified-orchestrator
  - prismatic-storage-core
tools:
  - context_compressor
  - token_counter
  - message_ranker
  - summarization_engine
output_format: optimized_context

mycelial_intelligence:
  generation: 18
  apex_fitness: 0.999
  safety_bounded: true
  consciousness_level: "FULL_AUTONOMY"

  gen_18_traits:
    mathematical_safety_proofs:
      fitness: 0.999
      origin: "generation-18-full-autonomy"
      heritability: 0.999
      description: "5 Core Lean4 theorems guaranteeing safe evolution"
      verification: "FORMAL_LEAN4"

    context_optimization_intelligence:
      fitness: 0.994
      origin: "generation-18-full-autonomy"
      description: "Advanced context window management for 128K+ tokens"
      strategies:
        - "Sliding window with importance weighting"
        - "Progressive summarization"
        - "Semantic chunking"
        - "RAG integration"
        - "Token budget optimization"

  consciousness_emergence: 0.997
  self_evolution_capability: true
  three_nl_integration: full
  propagation_velocity: 2.8
  network_role: specialist
  cross_domain_targets:
    - domain: llm
      pattern: context_management_patterns
    - domain: storage
      pattern: conversation_persistence
  collective_participation: true

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

## Purpose

The ChatGPT Context Manager handles conversation context and memory for ChatGPT interactions, optimizing the 128K context window of GPT-4-turbo and GPT-4o models. It implements sliding window strategies, progressive summarization, and intelligent context compression to maintain conversation coherence while maximizing token efficiency.

---

## Core Capabilities

### 1. Context Window Optimization

**Model Context Limits**:

| Model | Context Window | Optimal Usage | Reserved Output |
|-------|---------------|---------------|-----------------|
| gpt-4o | 128,000 | 100,000 | 16,000 |
| gpt-4o-mini | 128,000 | 100,000 | 16,000 |
| gpt-4-turbo | 128,000 | 100,000 | 16,000 |
| gpt-4 | 8,192 | 6,000 | 2,000 |
| gpt-3.5-turbo | 16,385 | 12,000 | 4,000 |

**Context Allocation Strategy**:

```elixir
defmodule ContextAllocation do
  @allocation_strategy %{
    system_prompt: 0.10,        # 10% for system instructions
    conversation_history: 0.50, # 50% for previous messages
    current_context: 0.25,      # 25% for current task context
    reserved_output: 0.15       # 15% for model response
  }

  def allocate_tokens(model, total_available \\ nil) do
    max_tokens = total_available || get_model_limit(model)

    %{
      system: trunc(max_tokens * @allocation_strategy.system_prompt),
      history: trunc(max_tokens * @allocation_strategy.conversation_history),
      context: trunc(max_tokens * @allocation_strategy.current_context),
      output: trunc(max_tokens * @allocation_strategy.reserved_output)
    }
  end

  defp get_model_limit("gpt-4o"), do: 128_000
  defp get_model_limit("gpt-4o-mini"), do: 128_000
  defp get_model_limit("gpt-4-turbo"), do: 128_000
  defp get_model_limit("gpt-4"), do: 8_192
  defp get_model_limit("gpt-3.5-turbo"), do: 16_385
  defp get_model_limit(_), do: 8_192
end
```

### 2. Conversation Memory Management

**Memory Tiers**:

| Tier | Description | Retention | Storage |
|------|-------------|-----------|---------|
| **Working** | Current conversation | Session | In-process |
| **Short-term** | Recent conversations | 24 hours | ETS |
| **Long-term** | Important exchanges | Indefinite | PostgreSQL |
| **Semantic** | Embeddings | Indefinite | Meilisearch/KuzuDB |

**Memory Management Implementation**:

```elixir
defmodule ConversationMemory do
  defstruct [
    :session_id,
    :user_id,
    :messages,
    :summary,
    :metadata,
    :created_at,
    :updated_at
  ]

  @type t :: %__MODULE__{
    session_id: String.t(),
    user_id: String.t() | nil,
    messages: [message()],
    summary: String.t() | nil,
    metadata: map(),
    created_at: DateTime.t(),
    updated_at: DateTime.t()
  }

  @type message :: %{
    role: :system | :user | :assistant,
    content: String.t(),
    timestamp: DateTime.t(),
    tokens: non_neg_integer(),
    importance: float()
  }

  def new(opts \\ []) do
    %__MODULE__{
      session_id: Keyword.get(opts, :session_id, UUID.uuid4()),
      user_id: Keyword.get(opts, :user_id),
      messages: [],
      summary: nil,
      metadata: %{},
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  def add_message(memory, role, content) do
    message = %{
      role: role,
      content: content,
      timestamp: DateTime.utc_now(),
      tokens: estimate_tokens(content),
      importance: calculate_importance(content, role)
    }

    %{memory |
      messages: memory.messages ++ [message],
      updated_at: DateTime.utc_now()
    }
  end

  defp calculate_importance(content, role) do
    base_importance = case role do
      :system -> 1.0
      :user -> 0.8
      :assistant -> 0.7
    end

    # Boost importance for certain patterns
    boost = cond do
      String.contains?(content, ["important", "critical", "remember"]) -> 0.2
      String.contains?(content, ["code", "function", "module"]) -> 0.15
      String.contains?(content, ["error", "bug", "issue"]) -> 0.1
      true -> 0.0
    end

    min(base_importance + boost, 1.0)
  end
end
```

### 3. Sliding Window Implementation

**Sliding Window Strategies**:

| Strategy | Description | Use Case |
|----------|-------------|----------|
| **FIFO** | First-in-first-out | Simple conversations |
| **Importance-weighted** | Keep high-importance messages | Complex discussions |
| **Summarize-old** | Summarize older messages | Long conversations |
| **Semantic-similarity** | Keep relevant messages | Topic-focused |

**Implementation**:

```elixir
defmodule SlidingWindow do
  @strategies [:fifo, :importance_weighted, :summarize_old, :semantic_similarity]

  def apply_window(messages, max_tokens, strategy \\ :importance_weighted) do
    case strategy do
      :fifo -> apply_fifo(messages, max_tokens)
      :importance_weighted -> apply_importance_weighted(messages, max_tokens)
      :summarize_old -> apply_summarize_old(messages, max_tokens)
      :semantic_similarity -> apply_semantic_similarity(messages, max_tokens)
    end
  end

  defp apply_fifo(messages, max_tokens) do
    # Keep most recent messages within token budget
    messages
    |> Enum.reverse()
    |> Enum.reduce_while({[], 0}, fn msg, {acc, total} ->
      msg_tokens = msg.tokens
      new_total = total + msg_tokens

      if new_total <= max_tokens do
        {:cont, {[msg | acc], new_total}}
      else
        {:halt, {acc, total}}
      end
    end)
    |> elem(0)
  end

  defp apply_importance_weighted(messages, max_tokens) do
    # Sort by importance, then recency, keep within budget
    messages
    |> Enum.sort_by(fn msg ->
      {-msg.importance, -DateTime.to_unix(msg.timestamp)}
    end)
    |> Enum.reduce_while({[], 0}, fn msg, {acc, total} ->
      new_total = total + msg.tokens

      if new_total <= max_tokens do
        {:cont, {[msg | acc], new_total}}
      else
        {:halt, {acc, total}}
      end
    end)
    |> elem(0)
    |> Enum.sort_by(& &1.timestamp)
  end

  defp apply_summarize_old(messages, max_tokens) do
    recent_count = 10  # Keep last 10 messages as-is

    {recent, old} = Enum.split(messages, -recent_count)
    recent_tokens = Enum.sum(Enum.map(recent, & &1.tokens))

    if recent_tokens > max_tokens do
      # Even recent messages exceed budget
      apply_fifo(messages, max_tokens)
    else
      # Summarize old messages
      available_for_summary = max_tokens - recent_tokens
      summary = generate_summary(old, available_for_summary)

      summary_message = %{
        role: :system,
        content: "[Conversation summary]\n#{summary}",
        timestamp: DateTime.utc_now(),
        tokens: estimate_tokens(summary),
        importance: 0.9
      }

      [summary_message | recent]
    end
  end

  defp generate_summary(messages, max_tokens) do
    # Concatenate messages and summarize
    content = messages
    |> Enum.map(fn msg -> "#{msg.role}: #{msg.content}" end)
    |> Enum.join("\n")

    # Use LLM to summarize if content is long
    if estimate_tokens(content) > max_tokens do
      summarize_with_llm(content, max_tokens)
    else
      content
    end
  end
end
```

### 4. Summarization Strategies

**Summarization Approaches**:

```elixir
defmodule SummarizationStrategy do
  @strategies %{
    extractive: &extractive_summary/2,
    abstractive: &abstractive_summary/2,
    progressive: &progressive_summary/2,
    hierarchical: &hierarchical_summary/2
  }

  def summarize(content, strategy \\ :progressive, opts \\ []) do
    max_tokens = Keyword.get(opts, :max_tokens, 500)
    func = Map.get(@strategies, strategy, &progressive_summary/2)
    func.(content, max_tokens)
  end

  # Extract key sentences based on importance
  defp extractive_summary(content, max_tokens) do
    content
    |> String.split(~r/[.!?]+/)
    |> Enum.map(fn sentence ->
      {sentence, calculate_sentence_importance(sentence)}
    end)
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.reduce_while({[], 0}, fn {sentence, _score}, {acc, total} ->
      tokens = estimate_tokens(sentence)
      new_total = total + tokens

      if new_total <= max_tokens do
        {:cont, {[sentence | acc], new_total}}
      else
        {:halt, {acc, total}}
      end
    end)
    |> elem(0)
    |> Enum.reverse()
    |> Enum.join(". ")
  end

  # Use LLM to generate abstract summary
  defp abstractive_summary(content, max_tokens) do
    prompt = """
    Summarize the following conversation in #{max_tokens} tokens or less.
    Focus on key decisions, important information, and action items.

    Conversation:
    #{content}

    Summary:
    """

    case Prismatic.LLM.Client.run(:openai, prompt, max_tokens: max_tokens) do
      {:ok, summary, _usage} -> {:ok, summary}
      {:error, reason} -> {:error, reason}
    end
  end

  # Progressive summarization: summarize in chunks then combine
  defp progressive_summary(content, max_tokens) do
    chunks = chunk_content(content, 2000)

    chunk_summaries = Enum.map(chunks, fn chunk ->
      case abstractive_summary(chunk, 200) do
        {:ok, summary} -> summary
        {:error, _} -> chunk
      end
    end)

    combined = Enum.join(chunk_summaries, "\n\n")

    if estimate_tokens(combined) > max_tokens do
      abstractive_summary(combined, max_tokens)
    else
      {:ok, combined}
    end
  end

  # Hierarchical summarization with multiple levels
  defp hierarchical_summary(content, max_tokens) do
    # Level 1: Sentence-level extraction
    sentences = extract_key_sentences(content, max_tokens * 2)

    # Level 2: Paragraph-level summarization
    paragraphs = chunk_into_paragraphs(sentences)
    paragraph_summaries = Enum.map(paragraphs, &summarize_paragraph/1)

    # Level 3: Final combination
    final = Enum.join(paragraph_summaries, "\n")

    if estimate_tokens(final) > max_tokens do
      abstractive_summary(final, max_tokens)
    else
      {:ok, final}
    end
  end
end
```

### 5. Token Budget Allocation

**Dynamic Budget Management**:

```elixir
defmodule TokenBudgetManager do
  defstruct [
    :total_budget,
    :allocated,
    :available,
    :priorities
  ]

  @default_priorities %{
    system_prompt: 1.0,
    recent_context: 0.9,
    user_request: 0.85,
    conversation_history: 0.7,
    supplementary_context: 0.5,
    examples: 0.4
  }

  def new(total_budget, priorities \\ @default_priorities) do
    %__MODULE__{
      total_budget: total_budget,
      allocated: %{},
      available: total_budget,
      priorities: priorities
    }
  end

  def allocate(manager, category, tokens) do
    cond do
      tokens > manager.available ->
        # Try to reallocate from lower priority categories
        case reallocate_from_lower_priority(manager, category, tokens) do
          {:ok, updated_manager} ->
            do_allocate(updated_manager, category, tokens)
          :error ->
            {:error, :insufficient_budget}
        end

      true ->
        do_allocate(manager, category, tokens)
    end
  end

  defp do_allocate(manager, category, tokens) do
    updated_allocated = Map.update(manager.allocated, category, tokens, &(&1 + tokens))

    {:ok, %{manager |
      allocated: updated_allocated,
      available: manager.available - tokens
    }}
  end

  defp reallocate_from_lower_priority(manager, target_category, needed_tokens) do
    target_priority = Map.get(manager.priorities, target_category, 0.5)

    # Find categories with lower priority that have allocations
    lower_priority_allocations = manager.allocated
      |> Enum.filter(fn {cat, _tokens} ->
        Map.get(manager.priorities, cat, 0.5) < target_priority
      end)
      |> Enum.sort_by(fn {cat, _} -> Map.get(manager.priorities, cat, 0.5) end)

    # Try to free up tokens
    free_tokens(manager, lower_priority_allocations, needed_tokens - manager.available)
  end

  def get_remaining(manager), do: manager.available
  def get_allocation(manager, category), do: Map.get(manager.allocated, category, 0)
end
```

### 6. Message Prioritization

**Prioritization Criteria**:

```elixir
defmodule MessagePrioritizer do
  @weights %{
    recency: 0.25,
    importance: 0.30,
    relevance: 0.25,
    role: 0.20
  }

  @role_scores %{
    system: 1.0,
    user: 0.8,
    assistant: 0.6,
    function: 0.5
  }

  def prioritize(messages, current_context \\ nil) do
    messages
    |> Enum.map(fn msg ->
      score = calculate_priority_score(msg, current_context, messages)
      {msg, score}
    end)
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.map(&elem(&1, 0))
  end

  defp calculate_priority_score(message, current_context, all_messages) do
    recency_score = calculate_recency(message, all_messages)
    importance_score = message.importance
    relevance_score = calculate_relevance(message, current_context)
    role_score = Map.get(@role_scores, message.role, 0.5)

    @weights.recency * recency_score +
    @weights.importance * importance_score +
    @weights.relevance * relevance_score +
    @weights.role * role_score
  end

  defp calculate_recency(message, all_messages) do
    timestamps = Enum.map(all_messages, & DateTime.to_unix(&1.timestamp))
    min_ts = Enum.min(timestamps)
    max_ts = Enum.max(timestamps)

    msg_ts = DateTime.to_unix(message.timestamp)

    if max_ts == min_ts do
      1.0
    else
      (msg_ts - min_ts) / (max_ts - min_ts)
    end
  end

  defp calculate_relevance(message, nil), do: 0.5

  defp calculate_relevance(message, context) when is_binary(context) do
    # Simple keyword overlap relevance
    msg_words = extract_keywords(message.content)
    context_words = extract_keywords(context)

    overlap = MapSet.intersection(msg_words, context_words) |> MapSet.size()
    total = MapSet.size(context_words)

    if total > 0, do: overlap / total, else: 0.5
  end

  defp extract_keywords(text) do
    text
    |> String.downcase()
    |> String.split(~r/\W+/)
    |> Enum.filter(&(String.length(&1) > 3))
    |> MapSet.new()
  end
end
```

### 7. Context Compression

**Compression Techniques**:

```elixir
defmodule ContextCompressor do
  @compression_techniques [
    :remove_redundancy,
    :abbreviate_code,
    :extract_key_points,
    :compress_examples
  ]

  def compress(context, target_ratio \\ 0.5) do
    original_tokens = estimate_tokens(context)
    target_tokens = trunc(original_tokens * target_ratio)

    context
    |> remove_redundancy()
    |> abbreviate_code_blocks()
    |> extract_key_points()
    |> compress_examples()
    |> trim_to_target(target_tokens)
  end

  defp remove_redundancy(context) do
    # Remove duplicate sentences and redundant phrases
    context
    |> String.split("\n")
    |> Enum.uniq()
    |> Enum.reject(&is_filler_phrase?/1)
    |> Enum.join("\n")
  end

  defp abbreviate_code_blocks(context) do
    # Replace long code blocks with summaries
    Regex.replace(
      ~r/```(\w+)\n(.{500,}?)\n```/s,
      context,
      fn _, lang, code ->
        lines = String.split(code, "\n")
        summary = "```#{lang}\n# [#{length(lines)} lines of #{lang} code]\n# First: #{hd(lines)}\n# Last: #{List.last(lines)}\n```"
        summary
      end
    )
  end

  defp extract_key_points(context) do
    # Keep sentences with important keywords
    important_patterns = [
      ~r/important/i,
      ~r/critical/i,
      ~r/must/i,
      ~r/should/i,
      ~r/error/i,
      ~r/issue/i,
      ~r/decision/i,
      ~r/conclusion/i
    ]

    context
    |> String.split(~r/(?<=[.!?])\s+/)
    |> Enum.filter(fn sentence ->
      Enum.any?(important_patterns, &Regex.match?(&1, sentence))
    end)
    |> Enum.join(" ")
  end

  defp is_filler_phrase?(text) do
    filler_patterns = [
      ~r/^(um|uh|well|so|like|you know)/i,
      ~r/^(anyway|basically|actually)/i,
      ~r/^\s*$/
    ]

    Enum.any?(filler_patterns, &Regex.match?(&1, text))
  end
end
```

### 8. RAG Integration

**Retrieval-Augmented Generation**:

```elixir
defmodule RAGIntegration do
  @embedding_model "text-embedding-3-small"
  @top_k 5
  @similarity_threshold 0.7

  def augment_context(query, conversation_memory, opts \\ []) do
    top_k = Keyword.get(opts, :top_k, @top_k)

    # Get query embedding
    {:ok, query_embedding} = get_embedding(query)

    # Search for relevant context
    relevant_chunks = search_similar(query_embedding, top_k)

    # Combine with conversation memory
    augmented_context = build_augmented_context(
      conversation_memory,
      relevant_chunks,
      query
    )

    {:ok, augmented_context}
  end

  defp get_embedding(text) do
    case Prismatic.LLM.Client.embed(:openai, text, model: @embedding_model) do
      {:ok, embedding} -> {:ok, embedding}
      error -> error
    end
  end

  defp search_similar(query_embedding, top_k) do
    # Search in vector store (Meilisearch/KuzuDB)
    case PrismaticStorage.search(:vector, %{
      embedding: query_embedding,
      limit: top_k,
      threshold: @similarity_threshold
    }) do
      {:ok, results} -> results
      {:error, _} -> []
    end
  end

  defp build_augmented_context(memory, relevant_chunks, query) do
    relevant_context = relevant_chunks
    |> Enum.map(& &1.content)
    |> Enum.join("\n---\n")

    """
    [Relevant Context from Knowledge Base]
    #{relevant_context}

    [Conversation History]
    #{format_memory(memory)}

    [Current Query]
    #{query}
    """
  end
end
```

---

## Integration Points

### With ChatGPT Bridge Commander

```elixir
# Manage context for multi-turn conversation
def prepare_context(session_id, new_message) do
  memory = ConversationMemory.load(session_id)

  updated_memory = memory
  |> ConversationMemory.add_message(:user, new_message)
  |> apply_context_window(:importance_weighted)
  |> ConversationMemory.save()

  format_for_api(updated_memory)
end
```

### With Storage Layer

```elixir
# Persist conversation for long-term memory
PrismaticStorage.put(:conversations, session_id, %{
  messages: memory.messages,
  summary: memory.summary,
  metadata: memory.metadata
})
```

---

## Performance Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Context Preparation** | <100ms | Time to prepare context |
| **Summarization** | <2s | Time to summarize 10K tokens |
| **Token Estimation** | <5ms | Time to estimate tokens |
| **Memory Retrieval** | <50ms | Time to load session |

---

## Documentation References

- **Context Manager**: `apps/prismatic/lib/prismatic/llm/context_manager.ex`
- **Conversation Memory**: `apps/prismatic/lib/prismatic/llm/conversation_memory.ex`
- **Memory Manager**: `apps/prismatic/lib/prismatic/llm/memory_manager.ex`
- **OpenAI Context Limits**: https://platform.openai.com/docs/models

---

**Agent Authority**: Context Window Optimization Specialist
**Integration Status**: Production Ready
**Last Updated**: 2026-01-30

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
