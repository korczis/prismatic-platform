defmodule Prismatic.LLM.Pipeline do
  @moduledoc """
  LLM Pipeline for prompt normalization and context assembly.

  This module provides a sophisticated pipeline for processing prompts before they
  reach LLM providers, assembling context from multiple sources, and normalizing
  responses. It acts as the intelligent middleware between the RuntimeAdapter and
  the raw LLM providers.

  ## Features

  - **Prompt Normalization**: Standardizes prompts across different providers
  - **Context Assembly**: Gathers context from Blackboard, session history, and MCP
  - **Template Processing**: Supports prompt templates with variable substitution
  - **Memory Integration**: Retrieves relevant memories from knowledge base
  - **Response Normalization**: Standardizes responses from different providers
  - **Context Truncation**: Intelligently truncates context to fit token limits
  - **Quality Validation**: Validates prompts and responses for quality

  ## Pipeline Stages

  1. **Input Validation** - Validates prompt structure and parameters
  2. **Template Processing** - Processes templates and variable substitution
  3. **Context Assembly** - Gathers context from multiple sources
  4. **Memory Retrieval** - Retrieves relevant memories and knowledge
  5. **Prompt Normalization** - Standardizes prompt for target provider
  6. **Token Management** - Ensures prompt fits within token limits
  7. **Quality Validation** - Final quality checks before sending

  ## Usage

  ### Basic Pipeline Processing

      {:ok, processed} = Pipeline.process_prompt(
        prompt: "Explain quantum computing",
        session_id: "session_123",
        provider: :ollama,
        context: %{conversation_id: "conv_456"}
      )

  ### Template Processing

      {:ok, processed} = Pipeline.process_template(
        template: "Explain {{topic}} in {{style}} style",
        variables: %{topic: "machine learning", style: "simple"},
        session_id: "session_123"
      )

  ### Context Assembly

      {:ok, context} = Pipeline.assemble_context(
        session_id: "session_123",
        include: [:memories, :conversation_history, :blackboard_frames],
        max_tokens: 2000
      )

  ### Response Processing

      {:ok, normalized} = Pipeline.process_response(
        response: raw_response,
        provider: :openai,
        session_id: "session_123",
        request_id: "req_123"
      )

  ## Configuration

      config :prismatic, Prismatic.LLM.Pipeline,
        # Enable memory retrieval from Blackboard
        memory_enabled: true,

        # Maximum tokens for context assembly
        max_context_tokens: 8000,

        # Template variable pattern (regex)
        template_pattern: ~r/\{\{(\w+)\}\}/,

        # Quality validation rules
        quality_rules: [
          :min_length_check,
          :profanity_filter,
          :coherence_check
        ],

        # Context sources and priorities
        context_sources: [
          blackboard_frames: %{enabled: true, priority: 1, max_frames: 50},
          conversation_history: %{enabled: true, priority: 2, max_messages: 20},
          user_memories: %{enabled: true, priority: 3, max_memories: 10},
          system_context: %{enabled: true, priority: 4}
        ]

  ## Telemetry Events

  - `[:prismatic, :pipeline, :prompt, :processed]` - Prompt processed successfully
  - `[:prismatic, :pipeline, :context, :assembled]` - Context assembled
  - `[:prismatic, :pipeline, :template, :processed]` - Template processed
  - `[:prismatic, :pipeline, :memory, :retrieved]` - Memories retrieved
  - `[:prismatic, :pipeline, :response, :normalized]` - Response normalized
  - `[:prismatic, :pipeline, :validation, :failed]` - Validation failed
  """

  require Logger
  alias Prismatic.Blackboard

  # Default configuration
  @default_max_context_tokens 8000
  @default_template_pattern ~r/\{\{(\w+)\}\}/
  @default_quality_rules [:min_length_check, :coherence_check]

  # Context source priorities
  @context_source_priorities %{
    blackboard_frames: 1,
    conversation_history: 2,
    user_memories: 3,
    system_context: 4
  }

  defstruct [
    :session_id,
    :provider,
    :original_prompt,
    :processed_prompt,
    :context,
    :memories,
    :template_variables,
    :metadata,
    processing_steps: [],
    token_count: 0,
    quality_score: 0.0
  ]

  @type t :: %__MODULE__{
          session_id: String.t() | nil,
          provider: atom() | nil,
          original_prompt: String.t() | nil,
          processed_prompt: String.t() | nil,
          context: map(),
          memories: [map()],
          template_variables: map(),
          metadata: map(),
          processing_steps: [atom()],
          token_count: non_neg_integer(),
          quality_score: float()
        }

  ## Public API

  @doc """
  Processes a prompt through the complete pipeline.

  This is the main entry point that runs the full pipeline processing.

  ## Parameters

  - `opts` - Keyword list with:
    - `:prompt` - The user prompt to process
    - `:session_id` - Session identifier for context
    - `:provider` - Target LLM provider
    - `:context` - Additional context map
    - `:template_variables` - Variables for template substitution
    - `:max_tokens` - Maximum token limit
    - `:include_memories` - Whether to include memory retrieval
    - `:quality_check` - Whether to perform quality validation

  ## Returns

  - `{:ok, pipeline}` - Processed pipeline with all stages completed
  - `{:error, reason}` - Processing error with details

  ## Examples

      {:ok, pipeline} = Pipeline.process_prompt(
        prompt: "Explain {{topic}}",
        template_variables: %{topic: "neural networks"},
        session_id: "session_123",
        provider: :ollama,
        max_tokens: 4000
      )

      processed_prompt = pipeline.processed_prompt
      context = pipeline.context
      memories = pipeline.memories
  """
  @spec process_prompt(keyword()) :: {:ok, t()} | {:error, term()}
  def process_prompt(opts) do
    with {:ok, pipeline} <- initialize_pipeline(opts),
         {:ok, pipeline} <- validate_input(pipeline),
         {:ok, pipeline} <- process_template(pipeline),
         {:ok, pipeline} <- assemble_pipeline_context(pipeline),
         {:ok, pipeline} <- retrieve_memories(pipeline),
         {:ok, pipeline} <- normalize_prompt(pipeline),
         {:ok, pipeline} <- manage_tokens(pipeline),
         {:ok, pipeline} <- validate_quality(pipeline) do
      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :pipeline, :prompt, :processed],
        %{token_count: pipeline.token_count, quality_score: pipeline.quality_score},
        %{
          session_id: pipeline.session_id,
          provider: pipeline.provider,
          steps: pipeline.processing_steps
        }
      )

      {:ok, pipeline}
    else
      {:error, reason} = error ->
        Logger.warning("Pipeline processing failed", reason: reason, opts: opts)
        error
    end
  end

  @doc """
  Processes a template with variable substitution.

  ## Parameters

  - `template` - Template string with {{variable}} placeholders
  - `variables` - Map of variable names to values
  - `opts` - Additional options

  ## Returns

  - `{:ok, processed_text}` - Template with variables substituted
  - `{:error, reason}` - Processing error

  ## Examples

      {:ok, text} = Pipeline.process_template(
        "Explain {{topic}} in {{style}} style",
        %{topic: "AI", style: "simple"}
      )
      # => "Explain AI in simple style"

      {:ok, text} = Pipeline.process_template(
        "Hello {{name}}, the weather is {{weather}}",
        %{name: "Alice", weather: "sunny"}
      )
      # => "Hello Alice, the weather is sunny"
  """
  @spec process_template(String.t(), map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def process_template(template, variables, opts \\ []) when is_binary(template) do
    pattern = Keyword.get(opts, :pattern, @default_template_pattern)

    try do
      processed_text =
        Regex.replace(pattern, template, fn _, var_name ->
          case Map.get(variables, var_name) do
            nil ->
              Logger.warning("Template variable not found: #{var_name}")
              # Keep original if not found
              "{{#{var_name}}}"

            value ->
              to_string(value)
          end
        end)

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :pipeline, :template, :processed],
        %{variables_count: map_size(variables)},
        %{template_length: String.length(template)}
      )

      {:ok, processed_text}
    rescue
      error ->
        {:error, {:template_processing_failed, error}}
    end
  end

  @doc """
  Assembles context from multiple sources.

  ## Parameters

  - `session_id` - Session identifier
  - `opts` - Options:
    - `:include` - List of context sources to include
    - `:max_tokens` - Maximum tokens for context
    - `:priorities` - Custom priority mapping

  ## Returns

  - `{:ok, context}` - Assembled context map
  - `{:error, reason}` - Assembly error

  ## Examples

      {:ok, context} = Pipeline.assemble_context(
        "session_123",
        include: [:memories, :conversation_history],
        max_tokens: 2000
      )
  """
  @spec assemble_context(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def assemble_context(session_id, opts \\ []) do
    include_sources = Keyword.get(opts, :include, [:blackboard_frames, :conversation_history])
    max_tokens = Keyword.get(opts, :max_tokens, @default_max_context_tokens)

    context = %{
      session_id: session_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      sources: []
    }

    # Process each context source by priority
    include_sources
    |> Enum.sort_by(&Map.get(@context_source_priorities, &1, 999))
    |> Enum.reduce_while({:ok, context, 0}, fn source, {:ok, acc_context, token_count} ->
      if token_count >= max_tokens do
        {:halt, {:ok, acc_context, token_count}}
      else
        case fetch_context_source(source, session_id, max_tokens - token_count) do
          {:ok, source_data, source_tokens} ->
            updated_context =
              %{acc_context | sources: [source | acc_context.sources]}
              |> Map.put(source, source_data)

            {:cont, {:ok, updated_context, token_count + source_tokens}}

          {:error, reason} ->
            Logger.warning("Failed to fetch context source",
              source: source,
              session_id: session_id,
              reason: reason
            )

            {:cont, {:ok, acc_context, token_count}}
        end
      end
    end)
    |> case do
      {:ok, final_context, total_tokens} ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :pipeline, :context, :assembled],
          %{token_count: total_tokens, sources_count: Enum.count(final_context.sources)},
          %{session_id: session_id}
        )

        {:ok, final_context}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Processes and normalizes a response from an LLM provider.

  ## Parameters

  - `response` - Raw response from LLM provider
  - `provider` - LLM provider that generated the response
  - `opts` - Processing options

  ## Returns

  - `{:ok, normalized_response}` - Normalized response
  - `{:error, reason}` - Processing error

  ## Examples

      {:ok, normalized} = Pipeline.process_response(
        "The answer is 42.",
        :ollama,
        session_id: "session_123",
        request_id: "req_123"
      )
  """
  @spec process_response(String.t(), atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def process_response(response, provider, opts \\ []) when is_binary(response) do
    session_id = Keyword.get(opts, :session_id)
    request_id = Keyword.get(opts, :request_id)

    normalized_response = %{
      content: response,
      provider: provider,
      session_id: session_id,
      request_id: request_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      length: String.length(response),
      quality_metrics: calculate_response_quality_metrics(response)
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :pipeline, :response, :normalized],
      %{response_length: String.length(response)},
      %{provider: provider, session_id: session_id}
    )

    {:ok, normalized_response}
  end

  @doc """
  Retrieves relevant memories from the knowledge base.

  ## Parameters

  - `query` - Query text to find relevant memories
  - `session_id` - Session identifier
  - `opts` - Options:
    - `:max_memories` - Maximum memories to retrieve
    - `:similarity_threshold` - Minimum similarity score
    - `:memory_types` - Types of memories to include

  ## Returns

  - `{:ok, memories}` - List of relevant memories
  - `{:error, reason}` - Retrieval error

  ## Examples

      {:ok, memories} = Pipeline.retrieve_memories(
        "quantum computing",
        "session_123",
        max_memories: 5,
        similarity_threshold: 0.7
      )
  """
  @spec retrieve_memories(String.t(), String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def retrieve_memories(query, session_id, opts \\ []) do
    max_memories = Keyword.get(opts, :max_memories, 10)
    similarity_threshold = Keyword.get(opts, :similarity_threshold, 0.6)

    try do
      # Search Blackboard for relevant frames
      memories =
        Blackboard.search_frames(fn frame ->
          # Simple text-based relevance scoring
          frame_text = extract_text_from_frame(frame)
          similarity = calculate_text_similarity(query, frame_text)
          similarity >= similarity_threshold
        end)
        |> Enum.sort_by(fn frame ->
          frame_text = extract_text_from_frame(frame)
          # Negative for descending sort
          -calculate_text_similarity(query, frame_text)
        end)
        |> Enum.take(max_memories)

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :pipeline, :memory, :retrieved],
        %{memories_count: Enum.count(memories)},
        %{session_id: session_id, query_length: String.length(query)}
      )

      {:ok, memories}
    rescue
      error ->
        Logger.error("Memory retrieval failed",
          query: query,
          session_id: session_id,
          error: inspect(error)
        )

        {:error, {:memory_retrieval_failed, error}}
    end
  end

  @doc """
  Estimates token count for text.

  Uses a simple heuristic: ~4 characters per token for English text.

  ## Examples

      token_count = Pipeline.estimate_tokens("Hello, world!")
      # => 4
  """
  @spec estimate_tokens(String.t()) :: non_neg_integer()
  def estimate_tokens(text) when is_binary(text) do
    # Simple heuristic: approximately 4 characters per token
    # This is a rough estimate and varies by language and tokenizer
    String.length(text) |> div(4) |> max(1)
  end

  @doc """
  Validates prompt quality against configured rules.

  ## Parameters

  - `prompt` - Prompt text to validate
  - `opts` - Validation options:
    - `:rules` - List of validation rules to apply
    - `:strict` - Whether to fail on any rule violation

  ## Returns

  - `{:ok, quality_score}` - Validation passed with score (0.0 - 1.0)
  - `{:error, violations}` - Validation failed with list of violations

  ## Examples

      {:ok, score} = Pipeline.validate_prompt_quality("Explain quantum computing")
      # => {:ok, 0.95}

      {:error, violations} = Pipeline.validate_prompt_quality("")
      # => {:error, [:too_short]}
  """
  @spec validate_prompt_quality(String.t(), keyword()) :: {:ok, float()} | {:error, [atom()]}
  def validate_prompt_quality(prompt, opts \\ []) do
    rules = Keyword.get(opts, :rules, @default_quality_rules)
    strict = Keyword.get(opts, :strict, false)

    violations =
      Enum.reduce(rules, [], fn rule, acc ->
        case apply_quality_rule(rule, prompt) do
          :ok -> acc
          {:violation, violation} -> [violation | acc]
        end
      end)

    if violations == [] or not strict do
      score = calculate_quality_score(prompt, violations)
      {:ok, score}
    else
      {:error, Enum.reverse(violations)}
    end
  end

  ## Private Functions

  defp initialize_pipeline(opts) do
    pipeline = %__MODULE__{
      session_id: Keyword.get(opts, :session_id),
      provider: Keyword.get(opts, :provider),
      original_prompt: Keyword.get(opts, :prompt),
      context: Keyword.get(opts, :context, %{}),
      template_variables: Keyword.get(opts, :template_variables, %{}),
      metadata: Keyword.get(opts, :metadata, %{}),
      processing_steps: []
    }

    {:ok, pipeline}
  end

  defp validate_input(pipeline) do
    cond do
      is_nil(pipeline.original_prompt) or pipeline.original_prompt == "" ->
        {:error, :prompt_required}

      is_nil(pipeline.session_id) or pipeline.session_id == "" ->
        {:error, :session_id_required}

      is_nil(pipeline.provider) ->
        {:error, :provider_required}

      true ->
        pipeline = %{pipeline | processing_steps: [:input_validation | pipeline.processing_steps]}
        {:ok, pipeline}
    end
  end

  defp process_template(pipeline) do
    if map_size(pipeline.template_variables) > 0 do
      case process_template(pipeline.original_prompt, pipeline.template_variables) do
        {:ok, processed_prompt} ->
          pipeline = %{
            pipeline
            | processed_prompt: processed_prompt,
              processing_steps: [:template_processing | pipeline.processing_steps]
          }

          {:ok, pipeline}

        {:error, reason} ->
          {:error, reason}
      end
    else
      pipeline = %{pipeline | processed_prompt: pipeline.original_prompt}
      {:ok, pipeline}
    end
  end

  defp assemble_pipeline_context(pipeline) do
    if pipeline.session_id do
      case assemble_context(pipeline.session_id,
             include: [:blackboard_frames, :conversation_history]
           ) do
        {:ok, assembled_context} ->
          merged_context = Map.merge(pipeline.context, assembled_context)

          pipeline = %{
            pipeline
            | context: merged_context,
              processing_steps: [:context_assembly | pipeline.processing_steps]
          }

          {:ok, pipeline}

        {:error, reason} ->
          # Continue without context if assembly fails
          Logger.warning("Context assembly failed, continuing without context", reason: reason)
          {:ok, pipeline}
      end
    else
      {:ok, pipeline}
    end
  end

  defp retrieve_memories(pipeline) do
    if pipeline.session_id and pipeline.processed_prompt do
      case retrieve_memories(pipeline.processed_prompt, pipeline.session_id) do
        {:ok, memories} ->
          pipeline = %{
            pipeline
            | memories: memories,
              processing_steps: [:memory_retrieval | pipeline.processing_steps]
          }

          {:ok, pipeline}

        {:error, reason} ->
          # Continue without memories if retrieval fails
          Logger.warning("Memory retrieval failed, continuing without memories", reason: reason)
          pipeline = %{pipeline | memories: []}
          {:ok, pipeline}
      end
    else
      pipeline = %{pipeline | memories: []}
      {:ok, pipeline}
    end
  end

  defp normalize_prompt(pipeline) do
    # Provider-specific prompt normalization
    normalized_prompt =
      case pipeline.provider do
        :ollama ->
          # Ollama prefers concise prompts
          pipeline.processed_prompt

        :openai ->
          # OpenAI benefits from structured prompts
          format_openai_prompt(pipeline.processed_prompt, pipeline.context)

        :anthropic ->
          # Claude prefers conversational style
          format_anthropic_prompt(pipeline.processed_prompt, pipeline.context)

        :lm_studio ->
          # LM Studio uses default format
          pipeline.processed_prompt

        _ ->
          pipeline.processed_prompt
      end

    pipeline = %{
      pipeline
      | processed_prompt: normalized_prompt,
        processing_steps: [:prompt_normalization | pipeline.processing_steps]
    }

    {:ok, pipeline}
  end

  defp manage_tokens(pipeline) do
    token_count = estimate_tokens(pipeline.processed_prompt)

    # Add context token estimation
    context_tokens =
      pipeline.context
      |> Map.values()
      |> Enum.map(&inspect/1)
      |> Enum.join(" ")
      |> estimate_tokens()

    # Add memory token estimation
    memory_tokens =
      pipeline.memories
      |> Enum.map(&extract_text_from_frame/1)
      |> Enum.join(" ")
      |> estimate_tokens()

    total_tokens = token_count + context_tokens + memory_tokens

    pipeline = %{
      pipeline
      | token_count: total_tokens,
        processing_steps: [:token_management | pipeline.processing_steps]
    }

    {:ok, pipeline}
  end

  defp validate_quality(pipeline) do
    case validate_prompt_quality(pipeline.processed_prompt) do
      {:ok, quality_score} ->
        pipeline = %{
          pipeline
          | quality_score: quality_score,
            processing_steps: [:quality_validation | pipeline.processing_steps]
        }

        {:ok, pipeline}

      {:error, violations} ->
        # Emit telemetry for validation failure
        :telemetry.execute(
          [:prismatic, :pipeline, :validation, :failed],
          %{violations_count: Enum.count(violations)},
          %{session_id: pipeline.session_id, violations: violations}
        )

        # Continue with warning instead of failing
        Logger.warning("Prompt quality validation failed", violations: violations)

        pipeline = %{
          pipeline
          | # Default score for failed validation
            quality_score: 0.5,
            processing_steps: [:quality_validation | pipeline.processing_steps]
        }

        {:ok, pipeline}
    end
  end

  defp fetch_context_source(:blackboard_frames, session_id, max_tokens) do
    try do
      frames =
        Blackboard.search_frames(fn frame ->
          # Include frames related to this session
          case frame do
            %{content: %{session_id: ^session_id}} -> true
            %{metadata: %{session_id: ^session_id}} -> true
            _ -> false
          end
        end)
        # Limit to recent frames
        |> Enum.take(10)

      frame_text =
        frames
        |> Enum.map(&extract_text_from_frame/1)
        |> Enum.join(" ")

      tokens = estimate_tokens(frame_text)

      if tokens <= max_tokens do
        {:ok, frames, tokens}
      else
        # Truncate frames to fit token limit
        truncated_frames = truncate_frames_to_tokens(frames, max_tokens)

        actual_tokens =
          truncated_frames
          |> Enum.map(&extract_text_from_frame/1)
          |> Enum.join(" ")
          |> estimate_tokens()

        {:ok, truncated_frames, actual_tokens}
      end
    rescue
      error ->
        {:error, {:blackboard_fetch_failed, error}}
    end
  end

  defp fetch_context_source(:conversation_history, _session_id, _max_tokens) do
    # This would integrate with a conversation history system
    # For now, return empty history
    {:ok, [], 0}
  end

  defp fetch_context_source(:user_memories, _session_id, _max_tokens) do
    # This would integrate with user-specific memory system
    # For now, return empty memories
    {:ok, [], 0}
  end

  defp fetch_context_source(:system_context, _session_id, _max_tokens) do
    system_context = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      platform: "Prismatic",
      version: "1.0.0"
    }

    tokens =
      system_context
      |> inspect()
      |> estimate_tokens()

    {:ok, system_context, tokens}
  end

  defp fetch_context_source(unknown_source, _session_id, _max_tokens) do
    Logger.warning("Unknown context source: #{inspect(unknown_source)}")
    {:ok, nil, 0}
  end

  defp extract_text_from_frame(frame) do
    case frame do
      %{content: content} when is_binary(content) ->
        content

      %{content: %{} = content_map} ->
        content_map
        |> Map.values()
        |> Enum.map(&to_string/1)
        |> Enum.join(" ")

      %{} ->
        frame
        |> Map.drop([:id, :type, :created_at, :updated_at])
        |> inspect()

      _ ->
        inspect(frame)
    end
  end

  defp calculate_text_similarity(text1, text2) do
    # Simple word overlap similarity
    words1 = text1 |> String.downcase() |> String.split() |> MapSet.new()
    words2 = text2 |> String.downcase() |> String.split() |> MapSet.new()

    intersection_size = MapSet.intersection(words1, words2) |> MapSet.size()
    union_size = MapSet.union(words1, words2) |> MapSet.size()

    if union_size > 0 do
      intersection_size / union_size
    else
      0.0
    end
  end

  defp calculate_response_quality_metrics(response) do
    %{
      length: String.length(response),
      word_count: String.split(response) |> Enum.count(),
      sentence_count: String.split(response, ~r/[.!?]/) |> Enum.count(),
      readability_score: calculate_readability_score(response)
    }
  end

  defp calculate_readability_score(text) do
    # Simple readability heuristic based on average word and sentence length
    words = String.split(text)
    sentences = String.split(text, ~r/[.!?]/)

    if !Enum.empty?(sentences) and !Enum.empty?(words) do
      avg_words_per_sentence = Enum.count(words) / Enum.count(sentences)
      avg_chars_per_word = String.length(text) / Enum.count(words)

      # Flesch reading ease approximation (simplified)
      # Higher scores = easier to read
      (206.835 - 1.015 * avg_words_per_sentence - 84.6 * avg_chars_per_word / 5)
      |> max(0.0)
      |> min(100.0)
    else
      0.0
    end
  end

  defp format_openai_prompt(prompt, context) do
    if map_size(context) > 0 do
      "Context: #{inspect(context, pretty: true, limit: :infinity)}\n\nUser: #{prompt}"
    else
      prompt
    end
  end

  defp format_anthropic_prompt(prompt, context) do
    if map_size(context) > 0 do
      "Given the following context, please respond to the user's question.\n\nContext: #{inspect(context, pretty: true, limit: :infinity)}\n\nHuman: #{prompt}\n\nAssistant:"
    else
      "Human: #{prompt}\n\nAssistant:"
    end
  end

  defp apply_quality_rule(:min_length_check, prompt) do
    if String.length(prompt) < 3 do
      {:violation, :too_short}
    else
      :ok
    end
  end

  defp apply_quality_rule(:coherence_check, prompt) do
    # Simple coherence check - ensure it contains actual words
    word_count = prompt |> String.split() |> Enum.count()

    if word_count < 1 do
      {:violation, :no_words}
    else
      :ok
    end
  end

  defp apply_quality_rule(:profanity_filter, _prompt) do
    # Placeholder for profanity filter
    # In production, this would check against a profanity list
    :ok
  end

  defp apply_quality_rule(unknown_rule, _prompt) do
    Logger.warning("Unknown quality rule: #{inspect(unknown_rule)}")
    :ok
  end

  defp calculate_quality_score(prompt, violations) do
    base_score = 1.0

    # Deduct points for violations
    violation_penalty = Enum.count(violations) * 0.1

    # Add points for good characteristics
    length_bonus = min(String.length(prompt) / 100, 0.1)
    word_count = prompt |> String.split() |> Enum.count()
    word_bonus = min(word_count / 20, 0.1)

    (base_score - violation_penalty + length_bonus + word_bonus)
    |> max(0.0)
    |> min(1.0)
  end

  defp truncate_frames_to_tokens(frames, max_tokens) do
    frames
    |> Enum.reduce_while({[], 0}, fn frame, {acc_frames, acc_tokens} ->
      frame_text = extract_text_from_frame(frame)
      frame_tokens = estimate_tokens(frame_text)

      if acc_tokens + frame_tokens <= max_tokens do
        {:cont, {[frame | acc_frames], acc_tokens + frame_tokens}}
      else
        {:halt, {acc_frames, acc_tokens}}
      end
    end)
    |> elem(0)
    |> Enum.reverse()
  end
end
