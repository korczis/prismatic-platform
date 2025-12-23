defmodule Prismatic.LLM.UnifiedCommand do
  @moduledoc """
  Unified LLM command runtime implementation.

  Provides single entry point for all LLM operations with 3-layer routing:
  - Layer 1: Action dispatch (chat, stream, models, etc.)
  - Layer 2: Provider selection (auto, claude, openai, openrouter, local)
  - Layer 3: Profile/model selection (default, fast, quality, code, etc.)

  Integrates with AIAD orchestrator agent for strategic coordination.
  """

  require Logger

  alias Prismatic.LLM.Clients.{Claude, OpenAI, OpenRouter, Local}
  alias Prismatic.LLM.Router
  alias Prismatic.LLM.CostTracker

  @typedoc "Supported actions"
  @type action :: :chat | :complete | :stream | :models | :compare | :estimate | :health | :config | :benchmark

  @typedoc "Supported providers"
  @type provider :: :auto | :claude | :openai | :openrouter | :ollama | :lmstudio | :local

  @typedoc "Performance/cost profiles"
  @type profile :: :default | :fast | :quality | :code | :reasoning | :cost | :local

  @typedoc "Execution options"
  @type opts :: [
    provider: provider(),
    profile: profile(),
    model: String.t() | nil,
    context: :minimal | :focused | :comprehensive | :auto,
    mode: :interactive | :rapid | :deep | :batch,
    stream: boolean(),
    temperature: float() | nil,
    max_tokens: integer() | nil,
    fallback: [provider()],
    trace_id: String.t() | nil,
    verbose: boolean()
  ]

  @typedoc "Command execution result"
  @type result :: {:ok, map()} | {:error, term()}

  # Profile to model mappings
  @profile_models %{
    claude: %{
      fast: "claude-3-haiku-20240307",
      default: "claude-3-5-sonnet-20241022",
      quality: "claude-3-opus-20240229",
      code: "claude-3-5-sonnet-20241022",
      reasoning: "claude-3-opus-20240229"
    },
    openai: %{
      fast: "gpt-4o-mini",
      default: "gpt-4o",
      quality: "gpt-4-turbo",
      code: "gpt-4o",
      reasoning: "o1-preview"
    },
    openrouter: %{
      fast: "anthropic/claude-3-haiku",
      default: "anthropic/claude-3-5-sonnet-20241022",
      quality: "openai/gpt-4-turbo",
      code: "anthropic/claude-3-5-sonnet-20241022",
      reasoning: "openai/o1-preview"
    },
    local: %{
      fast: "llama3.2",
      default: "llama3.2",
      quality: "llama3.1:70b",
      code: "qwen2.5-coder:32b",
      reasoning: "llama3.1:70b"
    }
  }

  # Default fallback chains
  @fallback_chains %{
    claude: [:openai, :openrouter, :local],
    openai: [:claude, :openrouter, :local],
    openrouter: [:claude, :openai, :local],
    local: []
  }

  @doc "Get fallback chains configuration"
  @spec fallback_chains() :: map()
  def fallback_chains, do: @fallback_chains

  @doc """
  Execute unified LLM command.

  ## Examples

      # Basic chat with auto provider selection
      {:ok, response} = UnifiedCommand.execute(:chat, "Hello", [])

      # Specific provider and profile
      {:ok, response} = UnifiedCommand.execute(:chat, "Code review",
        provider: :claude, profile: :code)

      # Streaming response
      {:ok, response} = UnifiedCommand.execute(:stream, "Long explanation",
        provider: :openrouter, stream: true)
  """
  @spec execute(action(), String.t() | nil, opts()) :: result()
  def execute(action, prompt \\ nil, opts \\ []) do
    trace_id = opts[:trace_id] || generate_trace_id()

    Logger.info("LLM Unified: Starting #{action} with trace_id=#{trace_id}")

    start_time = System.monotonic_time(:microsecond)

    try do
      # Layer 1: Action dispatch
      result = dispatch_action(action, prompt, opts, trace_id)

      duration_us = System.monotonic_time(:microsecond) - start_time
      emit_telemetry(:action_complete, %{duration: duration_us}, %{
        action: action,
        trace_id: trace_id,
        success: elem(result, 0) == :ok
      })

      result
    rescue
      e ->
        duration_us = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:action_error, %{duration: duration_us}, %{
          action: action,
          trace_id: trace_id,
          error: inspect(e)
        })

        Logger.error("LLM Unified: Action #{action} failed with trace_id=#{trace_id}: #{inspect(e)}")
        {:error, "Internal error: #{inspect(e)}"}
    end
  end

  # ============================================================================
  # Layer 1: Action Dispatch
  # ============================================================================

  defp dispatch_action(:chat, prompt, opts, trace_id) do
    ChatAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:complete, prompt, opts, trace_id) do
    CompleteAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:stream, prompt, opts, trace_id) do
    StreamAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:models, _prompt, opts, trace_id) do
    ModelsAction.execute(opts, trace_id)
  end

  defp dispatch_action(:compare, prompt, opts, trace_id) do
    CompareAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:estimate, prompt, opts, trace_id) do
    EstimateAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:health, _prompt, opts, trace_id) do
    HealthAction.execute(opts, trace_id)
  end

  defp dispatch_action(:config, _prompt, opts, trace_id) do
    ConfigAction.execute(opts, trace_id)
  end

  defp dispatch_action(:benchmark, _prompt, opts, trace_id) do
    BenchmarkAction.execute(opts, trace_id)
  end

  defp dispatch_action(action, _prompt, _opts, trace_id) do
    Logger.warning("LLM Unified: Unknown action #{action} with trace_id=#{trace_id}")
    {:error, "Unknown action: #{action}"}
  end

  # ============================================================================
  # Action Implementations
  # ============================================================================

  defmodule ChatAction do
    @moduledoc "Chat action implementation with conversation persistence"

    def execute(prompt, opts, trace_id) do
      with {:ok, provider, model} <- Prismatic.LLM.UnifiedCommand.select_provider_and_model(opts, trace_id),
           {:ok, enhanced_prompt} <- enhance_prompt(prompt, opts, trace_id),
           {:ok, response} <- Prismatic.LLM.UnifiedCommand.execute_llm_request(provider, model, enhanced_prompt, opts, trace_id),
           {:ok, validated_response} <- Prismatic.LLM.UnifiedCommand.validate_response(response, prompt, opts, trace_id) do

        # Track cost and store conversation if needed
        Prismatic.LLM.UnifiedCommand.track_cost(validated_response, opts)
        Prismatic.LLM.UnifiedCommand.store_conversation_if_needed(prompt, validated_response, opts)

        {:ok, format_chat_response(validated_response, trace_id)}
      else
        error -> error
      end
    end

    defp enhance_prompt(prompt, opts, _trace_id) do
      case opts[:context] || :auto do
        :minimal -> {:ok, prompt}
        :focused -> {:ok, add_focused_context(prompt)}
        :comprehensive -> {:ok, add_comprehensive_context(prompt)}
        :auto -> {:ok, add_auto_context(prompt, opts)}
      end
    end

    defp add_focused_context(prompt) do
      # Add focused context relevant to the prompt
      "Context: You are a helpful AI assistant specializing in technical topics.\n\n#{prompt}"
    end

    defp add_comprehensive_context(prompt) do
      # Add comprehensive context including current platform state
      """
      Context: You are Claude, an AI assistant built by Anthropic. You are integrated with the Prismatic Platform,
      a sophisticated Elixir/OTP system for OSINT intelligence, multi-agent coordination, and LLM operations.

      Platform capabilities:
      - OSINT investigations and intelligence gathering
      - Multi-storage backends (ETS, PostgreSQL, Meilisearch, KuzuDB)
      - Agent-based architecture with 333+ specialized agents
      - Real-time streaming and WebSocket communication
      - MCP (Model Context Protocol) integration

      Please provide helpful, accurate responses while being aware of this technical context.

      User request: #{prompt}
      """
    end

    defp add_auto_context(prompt, _opts) do
      # Analyze prompt to determine appropriate context level
      token_count = Prismatic.LLM.UnifiedCommand.estimate_tokens(prompt)
      cond do
        token_count < 100 -> prompt
        token_count < 500 -> add_focused_context(prompt)
        true -> add_comprehensive_context(prompt)
      end
    end

    defp format_chat_response(response, trace_id) do
      %{
        content: response.content,
        provider: response.provider,
        model: response.model,
        usage: response.usage,
        cost: response.cost,
        latency_ms: response.latency_ms,
        quality_score: response.quality_score,
        trace_id: trace_id,
        type: :chat
      }
    end
  end

  defmodule StreamAction do
    @moduledoc "Streaming action with real-time SSE support"

    require Logger

    alias Prismatic.LLM.Clients.{Claude, OpenAI, OpenRouter, Local}

    def execute(prompt, opts, trace_id) do
      with {:ok, provider, model} <- Prismatic.LLM.UnifiedCommand.select_provider_and_model(opts, trace_id),
           {:ok, stream_response} <- execute_streaming_request(provider, model, prompt, opts, trace_id) do

        {:ok, format_stream_response(stream_response, trace_id)}
      else
        error -> error
      end
    end

    defp execute_streaming_request(provider, model, prompt, opts, trace_id) do
      # Set up streaming callback
      stream_fun = fn chunk ->
        # Emit real-time telemetry for streaming chunks
        Prismatic.LLM.UnifiedCommand.emit_telemetry(:stream_chunk, %{chunk_size: byte_size(chunk)}, %{
          provider: provider,
          trace_id: trace_id
        })

        Logger.debug("Stream chunk received: #{byte_size(chunk)} bytes")
        chunk
      end

      case provider do
        :claude -> Claude.run(model, prompt, Keyword.put(opts, :stream_fun, stream_fun))
        :openai -> OpenAI.run(model, prompt, Keyword.put(opts, :stream_fun, stream_fun))
        :openrouter -> OpenRouter.run(model, prompt, Keyword.put(opts, :stream_fun, stream_fun))
        :local -> Local.run(model, prompt, Keyword.put(opts, :stream_fun, stream_fun))
        _ -> {:error, "Streaming not supported for provider: #{provider}"}
      end
    end

    defp format_stream_response(response, trace_id) do
      %{
        content: response.content,
        provider: response.provider,
        model: response.model,
        usage: response.usage,
        streamed: true,
        trace_id: trace_id,
        type: :stream
      }
    end
  end

  defmodule ModelsAction do
    @moduledoc "List available models across all providers"

    def execute(opts, trace_id) do
      provider_filter = opts[:provider]

      all_models = get_all_models()

      filtered_models = case provider_filter do
        nil -> all_models
        provider when is_atom(provider) ->
          Map.get(all_models, provider, [])
        _ -> all_models
      end

      {:ok, %{
        models: filtered_models,
        total: count_models(filtered_models),
        trace_id: trace_id,
        type: :models
      }}
    end

    defp get_all_models do
      %{
        claude: [
          %{id: "claude-3-haiku-20240307", category: ["general", "fast"], context_length: 200_000},
          %{id: "claude-3-5-sonnet-20241022", category: ["general", "code"], context_length: 200_000},
          %{id: "claude-3-opus-20240229", category: ["general", "quality"], context_length: 200_000}
        ],
        openai: [
          %{id: "gpt-4o-mini", category: ["general", "fast"], context_length: 128_000},
          %{id: "gpt-4o", category: ["general", "code"], context_length: 128_000},
          %{id: "gpt-4-turbo", category: ["general", "quality"], context_length: 128_000},
          %{id: "o1-preview", category: ["reasoning"], context_length: 32_768}
        ],
        openrouter: [
          %{id: "anthropic/claude-3-haiku", category: ["general", "fast"], context_length: 200_000},
          %{id: "anthropic/claude-3-5-sonnet-20241022", category: ["general", "code"], context_length: 200_000},
          %{id: "openai/gpt-4o", category: ["general", "code"], context_length: 128_000},
          %{id: "openai/o1-preview", category: ["reasoning"], context_length: 32_768}
        ],
        local: [
          %{id: "llama3.2", category: ["general"], context_length: 128_000},
          %{id: "llama3.1:70b", category: ["general", "quality"], context_length: 128_000},
          %{id: "qwen2.5-coder:32b", category: ["code"], context_length: 32_000}
        ]
      }
    end

    defp count_models(models) when is_map(models) do
      Enum.reduce(models, 0, fn {_provider, model_list}, acc ->
        acc + length(model_list)
      end)
    end
    defp count_models(models) when is_list(models), do: length(models)
  end

  defmodule HealthAction do
    @moduledoc "Provider health monitoring"

    def execute(opts, trace_id) do
      verbose = opts[:verbose] || false

      health_results = check_all_providers(verbose)
      overall_status = calculate_overall_status(health_results)

      {:ok, %{
        providers: health_results,
        overall: overall_status,
        trace_id: trace_id,
        type: :health
      }}
    end

    defp check_all_providers(verbose) do
      providers = [:claude, :openai, :openrouter, :local]

      Enum.reduce(providers, %{}, fn provider, acc ->
        health = check_provider_health(provider, verbose)
        Map.put(acc, provider, health)
      end)
    end

    defp check_provider_health(provider, verbose) do
      start_time = System.monotonic_time(:microsecond)

      result = case provider do
        :claude -> Claude.health_check(verbose: verbose)
        :openai -> OpenAI.health_check(verbose: verbose)
        :openrouter -> OpenRouter.health_check(verbose: verbose)
        :local -> Local.health_check(verbose: verbose)
      end

      latency_ms = (System.monotonic_time(:microsecond) - start_time) / 1000

      case result do
        :ok ->
          %{status: :healthy, latency_ms: latency_ms, success_rate: 1.0}
        {:error, reason} ->
          %{status: :unhealthy, latency_ms: latency_ms, success_rate: 0.0, error: reason}
      end
    end

    defp calculate_overall_status(health_results) do
      healthy_count =
        health_results
        |> Enum.count(fn {_provider, health} -> health.status == :healthy end)

      total_count = map_size(health_results)

      cond do
        healthy_count == total_count -> :healthy
        healthy_count >= div(total_count, 2) -> :degraded
        true -> :unhealthy
      end
    end
  end

  defmodule EstimateAction do
    @moduledoc "Token and cost estimation"

    def execute(prompt, opts, trace_id) do
      parent = Prismatic.LLM.UnifiedCommand

      with {:ok, provider, model} <- parent.select_provider_and_model(opts, trace_id) do

        estimated_tokens = parent.estimate_tokens(prompt)
        estimated_cost = parent.estimate_cost(provider, model, estimated_tokens)

        {:ok, %{
          prompt_tokens: estimated_tokens,
          estimated_completion_tokens: estimated_tokens * 0.7,  # Rough estimate
          total_estimated_tokens: estimated_tokens * 1.7,
          estimated_cost_usd: estimated_cost,
          provider: provider,
          model: model,
          trace_id: trace_id,
          type: :estimate
        }}
      else
        error -> error
      end
    end
  end

  defmodule ConfigAction do
    @moduledoc "Configuration management"

    def execute(_opts, trace_id) do
      parent = Prismatic.LLM.UnifiedCommand

      # Return current configuration
      config = %{
        default_provider: :auto,
        default_profile: :default,
        providers_available: parent.get_available_providers(),
        profiles_available: [:default, :fast, :quality, :code, :reasoning, :cost, :local],
        fallback_chains: parent.fallback_chains(),
        cost_tracking_enabled: true,
        quality_gates_enabled: true
      }

      {:ok, %{
        config: config,
        trace_id: trace_id,
        type: :config
      }}
    end
  end

  # ============================================================================
  # Layer 2: Provider Selection
  # ============================================================================

  def select_provider_and_model(opts, trace_id) do
    provider = opts[:provider] || :auto
    profile = opts[:profile] || :default
    model_override = opts[:model]

    Logger.debug("LLM Unified: Selecting provider=#{provider}, profile=#{profile}, model=#{model_override} (#{trace_id})")

    with {:ok, resolved_provider} <- resolve_provider(provider, opts, trace_id),
         {:ok, resolved_model} <- resolve_model(resolved_provider, profile, model_override, trace_id) do

      emit_telemetry(:provider_selected, %{}, %{
        provider: resolved_provider,
        model: resolved_model,
        profile: profile,
        trace_id: trace_id
      })

      {:ok, resolved_provider, resolved_model}
    else
      error -> error
    end
  end

  defp resolve_provider(:auto, opts, trace_id) do
    # Implement intelligent provider selection
    # For now, use simple fallback to claude
    Logger.debug("LLM Unified: Auto-selecting provider (#{trace_id})")

    # Check provider health and select best available
    case get_healthy_providers() do
      [] -> {:error, "No healthy providers available"}
      [provider | _] -> {:ok, provider}
    end
  end

  defp resolve_provider(provider, _opts, trace_id) when provider in [:claude, :openai, :openrouter, :local] do
    # Validate provider is available
    case provider_available?(provider) do
      true ->
        Logger.debug("LLM Unified: Provider #{provider} available (#{trace_id})")
        {:ok, provider}
      false ->
        Logger.warning("LLM Unified: Provider #{provider} not available (#{trace_id})")
        {:error, "Provider #{provider} not available"}
    end
  end

  defp resolve_provider(provider, _opts, trace_id) do
    Logger.warning("LLM Unified: Unknown provider #{provider} (#{trace_id})")
    {:error, "Unknown provider: #{provider}"}
  end

  defp resolve_model(provider, profile, model_override, trace_id) do
    model = case model_override do
      nil -> get_model_for_profile(provider, profile)
      model -> model
    end

    Logger.debug("LLM Unified: Selected model=#{model} for provider=#{provider}, profile=#{profile} (#{trace_id})")
    {:ok, model}
  end

  # ============================================================================
  # Layer 3: Profile/Model Selection
  # ============================================================================

  defp get_model_for_profile(provider, profile) do
    @profile_models
    |> get_in([provider, profile])
    || get_in(@profile_models, [provider, :default])
    || "default"
  end

  # ============================================================================
  # LLM Execution
  # ============================================================================

  def execute_llm_request(provider, model, prompt, opts, trace_id) do
    start_time = System.monotonic_time(:microsecond)

    Logger.debug("LLM Unified: Executing request with #{provider}/#{model} (#{trace_id})")

    result = case provider do
      :claude -> Claude.run(model, prompt, opts)
      :openai -> OpenAI.run(model, prompt, opts)
      :openrouter -> OpenRouter.run(model, prompt, opts)
      :local -> Local.run(model, prompt, opts)
    end

    latency_ms = (System.monotonic_time(:microsecond) - start_time) / 1000

    case result do
      {:ok, content, usage} ->
        response = %{
          content: content,
          provider: provider,
          model: model,
          usage: usage,
          latency_ms: latency_ms,
          trace_id: trace_id
        }
        {:ok, response}

      {:error, reason} ->
        Logger.error("LLM Unified: Request failed with #{provider}/#{model}: #{inspect(reason)} (#{trace_id})")
        {:error, reason}
    end
  end

  # ============================================================================
  # Quality Validation
  # ============================================================================

  def validate_response(response, original_prompt, opts, trace_id) do
    # Basic quality validation
    quality_score = calculate_quality_score(response, original_prompt)

    validated_response = Map.put(response, :quality_score, quality_score)

    if quality_score >= 0.7 do
      Logger.debug("LLM Unified: Response quality validation passed (score=#{quality_score}) (#{trace_id})")
      {:ok, validated_response}
    else
      Logger.warning("LLM Unified: Response quality validation failed (score=#{quality_score}) (#{trace_id})")
      {:error, "Response quality below threshold: #{quality_score}"}
    end
  end

  defp calculate_quality_score(response, original_prompt) do
    # Simple quality scoring based on response characteristics
    content_length_score = min(String.length(response.content) / 1000, 1.0)
    latency_score = max(0.0, 1.0 - (response.latency_ms / 10000))

    (content_length_score + latency_score) / 2
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_healthy_providers do
    [:claude, :openai, :openrouter, :local]
    |> Enum.filter(&provider_available?/1)
  end

  defp provider_available?(provider) do
    case provider do
      :claude -> System.get_env("ANTHROPIC_API_KEY") != nil
      :openai -> System.get_env("OPENAI_API_KEY") != nil
      :openrouter -> System.get_env("OPENROUTER_API_KEY") != nil
      :local -> true  # Assume local is always available
      _ -> false
    end
  end

  @doc "Get list of available providers"
  @spec get_available_providers() :: [atom()]
  def get_available_providers do
    [:claude, :openai, :openrouter, :local]
    |> Enum.filter(&provider_available?/1)
  end

  @doc "Estimate tokens for given text"
  @spec estimate_tokens(String.t()) :: integer()
  def estimate_tokens(text) when is_binary(text) do
    # Simple heuristic: ~4 characters per token
    div(String.length(text), 4) + 10
  end

  @doc "Estimate cost for provider/model/tokens"
  @spec estimate_cost(atom(), String.t(), integer()) :: float()
  def estimate_cost(provider, _model, token_count) do
    # Simple cost estimation - would be more sophisticated in production
    case provider do
      :claude -> token_count * 0.003 / 1000  # $3/1M tokens
      :openai -> token_count * 0.005 / 1000  # $5/1M tokens
      :openrouter -> token_count * 0.004 / 1000  # $4/1M tokens
      :local -> 0.0  # Free
      _ -> 0.0
    end
  end

  def track_cost(response, opts) do
    # Track cost for budgeting and analytics
    CostTracker.track_request(%{
      provider: response.provider,
      model: response.model,
      usage: response.usage,
      cost: response.cost || 0.0,
      user_id: opts[:user_id],
      trace_id: response.trace_id
    })
  end

  def store_conversation_if_needed(prompt, response, opts) do
    # Store conversation for persistence if session_id provided
    case opts[:session_id] do
      nil -> :ok
      session_id ->
        # Would integrate with conversation memory system
        Logger.debug("LLM Unified: Storing conversation for session=#{session_id}")
        :ok
    end
  end

  defp generate_trace_id do
    "llm_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute([:prismatic, :llm, :unified, event], measurements, metadata)
  end
end