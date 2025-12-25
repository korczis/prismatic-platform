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

  # Client aliases used by execute_llm_request/5
  alias Prismatic.LLM.Clients.{Claude, OpenAI, OpenRouter, Local}

  # Optional module references with safety checks
  # Note: @cost_tracker_module is used by track_cost/2
  @cost_tracker_module :erlang.list_to_atom(~c"Elixir.Prismatic.LLM.CostTracker")
  # Note: The following are defined in inner modules (ChatAction) - keeping at module level causes unused warning
  # Inner modules define their own: @quality_gate_module, @conversation_memory_module, @agent_bridge_module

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
    __MODULE__.ChatAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:complete, prompt, opts, trace_id) do
    __MODULE__.CompleteAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:stream, prompt, opts, trace_id) do
    __MODULE__.StreamAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:models, _prompt, opts, trace_id) do
    __MODULE__.ModelsAction.execute(opts, trace_id)
  end

  defp dispatch_action(:compare, prompt, opts, trace_id) do
    __MODULE__.CompareAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:estimate, prompt, opts, trace_id) do
    __MODULE__.EstimateAction.execute(prompt, opts, trace_id)
  end

  defp dispatch_action(:health, _prompt, opts, trace_id) do
    __MODULE__.HealthAction.execute(opts, trace_id)
  end

  defp dispatch_action(:config, _prompt, opts, trace_id) do
    __MODULE__.ConfigAction.execute(opts, trace_id)
  end

  defp dispatch_action(:benchmark, _prompt, opts, trace_id) do
    __MODULE__.BenchmarkAction.execute(opts, trace_id)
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

    require Logger

    # Safe module references for optional dependencies
    @conversation_memory_module :erlang.list_to_atom(~c"Elixir.Prismatic.LLM.ConversationMemory")
    @quality_gate_module :erlang.list_to_atom(~c"Elixir.Prismatic.LLM.QualityGate")
    @agent_bridge_module :erlang.list_to_atom(~c"Elixir.Prismatic.LLM.AgentBridge")

    def execute(prompt, opts, trace_id) do
      parent = Prismatic.LLM.UnifiedCommand
      session_id = Keyword.get(opts, :session_id)
      use_quality_gates = Keyword.get(opts, :quality_gates, true)

      with {:ok, provider, model} <- parent.select_provider_and_model(opts, trace_id),
           {:ok, context} <- get_conversation_context(session_id, opts),
           {:ok, enhanced_prompt} <- enhance_prompt(prompt, context, opts, trace_id),
           {:ok, response} <- parent.execute_llm_request(provider, model, enhanced_prompt, opts, trace_id),
           {:ok, validated_response} <- validate_with_quality_gates(response, prompt, opts, use_quality_gates, trace_id),
           {:ok, agent_results} <- maybe_process_agent_commands(validated_response, opts) do

        # Track cost
        parent.track_cost(validated_response, opts)

        # Store conversation turn if session_id provided
        if session_id do
          store_conversation_turn(session_id, prompt, validated_response, opts)
        end

        # Merge agent results into response
        final_response = if agent_results && agent_results.commands_executed > 0 do
          Map.put(validated_response, :agent_results, agent_results)
        else
          validated_response
        end

        {:ok, format_chat_response(final_response, trace_id)}
      else
        error -> error
      end
    end

    defp get_conversation_context(nil, _opts), do: {:ok, []}

    defp get_conversation_context(session_id, opts) do
      max_tokens = Keyword.get(opts, :context_window, 4000)

      case safe_call_module(@conversation_memory_module, :get_context, [session_id, [max_tokens: max_tokens]]) do
        {:ok, context} ->
          # Extract messages if context is a map, otherwise return empty list
          messages = case context do
            %{messages: msgs} when is_list(msgs) -> msgs
            _ -> []
          end
          {:ok, messages}
        {:error, :session_not_found} -> {:ok, []}
        {:error, _} = error -> error
        :module_not_loaded -> {:ok, []}
      end
    end

    defp validate_with_quality_gates(response, prompt, opts, true, trace_id) do
      case safe_call_module(@quality_gate_module, :validate, [response, prompt, opts]) do
        {:ok, validated} -> {:ok, validated}
        {:error, validation_result} ->
          issues = case validation_result do
            %{issues: issue_list} -> inspect(issue_list)
            _ -> inspect(validation_result)
          end
          Logger.warning("QualityGate failed for trace_id=#{trace_id}: #{issues}")
          # Return response with quality score 0 on failure but don't block
          {:ok, Map.put(response, :quality_score, 0.0)}
        :module_not_loaded ->
          Logger.debug("QualityGate module not loaded for trace_id=#{trace_id}, skipping validation")
          {:ok, Map.put(response, :quality_score, 0.5)}
      end
    end

    defp validate_with_quality_gates(response, _prompt, _opts, false, _trace_id) do
      {:ok, Map.put(response, :quality_score, 0.5)}
    end

    defp maybe_process_agent_commands(response, opts) do
      if Keyword.get(opts, :enable_agent_bridge, false) do
        case safe_call_module(@agent_bridge_module, :process_response, [response, opts]) do
          {:ok, results} -> {:ok, results}
          {:error, _} = error -> error
          :module_not_loaded ->
            Logger.debug("AgentBridge module not loaded, skipping agent processing")
            {:ok, nil}
        end
      else
        {:ok, nil}
      end
    end

    defp store_conversation_turn(session_id, prompt, response, opts) do
      model = Map.get(response, :model)
      usage = Map.get(response, :usage, %{})
      metadata = Keyword.get(opts, :metadata, %{})

      case safe_call_module(@conversation_memory_module, :store_turn, [
        session_id,
        prompt,
        Map.get(response, :content, ""),
        [model: model, usage: usage, metadata: metadata]
      ]) do
        :ok -> :ok
        {:error, reason} ->
          Logger.warning("Failed to store conversation turn: #{inspect(reason)}")
          :ok
        :module_not_loaded ->
          Logger.debug("ConversationMemory module not loaded, skipping conversation storage")
          :ok
      end
    end

    defp enhance_prompt(prompt, conversation_context, opts, _trace_id) do
      base_prompt = case Keyword.get(opts, :context, :auto) do
        :minimal -> prompt
        :focused -> add_focused_context(prompt)
        :comprehensive -> add_comprehensive_context(prompt)
        :auto -> add_auto_context(prompt, opts)
      end

      # Inject conversation history if available
      enhanced_prompt = if is_list(conversation_context) and length(conversation_context) > 0 do
        history = format_conversation_history(conversation_context)
        "#{history}\n\nUser: #{base_prompt}"
      else
        base_prompt
      end

      {:ok, enhanced_prompt}
    end

    defp format_conversation_history(messages) do
      messages
      |> Enum.map(fn msg ->
        role = String.capitalize(msg.role || "user")
        content = msg.content || ""
        "#{role}: #{content}"
      end)
      |> Enum.join("\n\n")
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

    # Helper function for safe module calls
    defp safe_call_module(module, function, args) do
      if :code.is_loaded(module) == false do
        :module_not_loaded
      else
        try do
          apply(module, function, args)
        rescue
          e ->
            Logger.warning("Error calling #{inspect(module)}.#{function}: #{inspect(e)}")
            {:error, e}
        catch
          :error, reason ->
            Logger.warning("Error calling #{inspect(module)}.#{function}: #{inspect(reason)}")
            {:error, reason}
        end
      end
    end
  end

  defmodule StreamAction do
    @moduledoc "Streaming action with real-time SSE support"

    require Logger

    # Uses parent module aliases: Claude, OpenAI, OpenRouter, Local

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

  defmodule CompleteAction do
    @moduledoc "Single completion without conversation state"

    def execute(prompt, opts, trace_id) do
      with {:ok, provider, model} <- Prismatic.LLM.UnifiedCommand.select_provider_and_model(opts, trace_id),
           {:ok, response} <- Prismatic.LLM.UnifiedCommand.execute_llm_request(provider, model, prompt, opts, trace_id),
           {:ok, validated_response} <- Prismatic.LLM.UnifiedCommand.validate_response(response, prompt, opts, trace_id) do

        # Track cost but don't store conversation (stateless)
        Prismatic.LLM.UnifiedCommand.track_cost(validated_response, opts)

        {:ok, format_complete_response(validated_response, trace_id)}
      else
        error -> error
      end
    end

    defp format_complete_response(response, trace_id) do
      %{
        content: response.content,
        provider: response.provider,
        model: response.model,
        usage: response.usage,
        cost: response.cost,
        latency_ms: response.latency_ms,
        quality_score: response.quality_score,
        trace_id: trace_id,
        type: :complete
      }
    end
  end

  defmodule CompareAction do
    @moduledoc "Multi-provider comparison for specific tasks"

    require Logger

    def execute(prompt, opts, trace_id) do
      providers = opts[:providers] || [:claude, :openai, :openrouter]
      task = prompt

      Logger.info("LLM Unified: Starting comparison across #{length(providers)} providers (#{trace_id})")

      results = providers
        |> Enum.map(fn provider ->
          compare_provider(provider, task, opts, trace_id)
        end)
        |> Enum.reject(&is_nil/1)

      analysis = analyze_comparison_results(results)

      {:ok, %{
        task: task,
        results: results,
        analysis: analysis,
        trace_id: trace_id,
        type: :compare
      }}
    end

    defp compare_provider(provider, task, opts, trace_id) do
      provider_opts = Keyword.put(opts, :provider, provider)
      start_time = System.monotonic_time(:microsecond)

      # Get default model for the provider
      model = Prismatic.LLM.UnifiedCommand.get_model_for_profile(provider, :default)

      case Prismatic.LLM.UnifiedCommand.execute_llm_request(provider, model, task, provider_opts, trace_id) do
        {:ok, response} ->
          latency_ms = (System.monotonic_time(:microsecond) - start_time) / 1000
          estimated_cost = Prismatic.LLM.UnifiedCommand.estimate_cost(provider, response.model, response.usage.total_tokens || 0)

          %{
            provider: provider,
            model: response.model,
            content: response.content,
            usage: response.usage,
            latency_ms: latency_ms,
            cost: estimated_cost,
            quality_score: Map.get(response, :quality_score, 0.8)
          }

        {:error, reason} ->
          Logger.warning("LLM Unified: Provider #{provider} failed in comparison: #{inspect(reason)} (#{trace_id})")
          %{
            provider: provider,
            error: reason,
            latency_ms: nil,
            cost: 0,
            quality_score: 0
          }
      end
    end

    defp analyze_comparison_results(results) do
      successful_results = Enum.filter(results, &(not Map.has_key?(&1, :error)))

      if Enum.empty?(successful_results) do
        %{
          recommendation: "All providers failed",
          best_provider: nil,
          avg_latency: nil,
          total_cost: 0
        }
      else
        avg_latency = successful_results
          |> Enum.map(& &1.latency_ms)
          |> Enum.sum()
          |> Kernel./(length(successful_results))

        total_cost = Enum.sum(Enum.map(results, & &1.cost))

        best_provider = successful_results
          |> Enum.max_by(fn result ->
            # Score based on quality, speed, and cost
            quality_weight = result.quality_score * 0.5
            speed_weight = (1000 / max(result.latency_ms, 1)) * 0.3
            cost_weight = (1 - min(result.cost * 1000, 1)) * 0.2
            quality_weight + speed_weight + cost_weight
          end)

        %{
          recommendation: "Use #{best_provider.provider} for optimal balance",
          best_provider: best_provider.provider,
          avg_latency: avg_latency,
          total_cost: total_cost
        }
      end
    end
  end

  defmodule BenchmarkAction do
    @moduledoc "Performance benchmarking across providers"

    require Logger

    def execute(opts, trace_id) do
      providers = opts[:providers] || [:claude, :openai, :openrouter, :local]
      iterations = opts[:iterations] || 10
      test_prompt = "Explain the benefits of functional programming in 2 paragraphs."

      Logger.info("LLM Unified: Starting benchmark with #{iterations} iterations across #{length(providers)} providers (#{trace_id})")

      benchmark_results = providers
        |> Enum.map(fn provider ->
          benchmark_provider(provider, test_prompt, iterations, opts, trace_id)
        end)
        |> Enum.reject(&is_nil/1)

      summary = calculate_benchmark_summary(benchmark_results)

      {:ok, %{
        test_prompt: test_prompt,
        iterations: iterations,
        providers: benchmark_results,
        summary: summary,
        trace_id: trace_id,
        type: :benchmark
      }}
    end

    defp benchmark_provider(provider, prompt, iterations, opts, trace_id) do
      provider_opts = Keyword.put(opts, :provider, provider)

      # Get default model for the provider
      model = Prismatic.LLM.UnifiedCommand.get_model_for_profile(provider, :default)

      results = 1..iterations
        |> Enum.map(fn _i ->
          start_time = System.monotonic_time(:microsecond)

          case Prismatic.LLM.UnifiedCommand.execute_llm_request(provider, model, prompt, provider_opts, trace_id) do
            {:ok, response} ->
              latency_ms = (System.monotonic_time(:microsecond) - start_time) / 1000
              %{
                success: true,
                latency_ms: latency_ms,
                tokens: response.usage.total_tokens || 0,
                quality_score: Map.get(response, :quality_score, 0.8)
              }

            {:error, _reason} ->
              %{success: false, latency_ms: nil, tokens: 0, quality_score: 0}
          end
        end)

      successful_results = Enum.filter(results, & &1.success)

      if Enum.empty?(successful_results) do
        nil
      else
        latencies = Enum.map(successful_results, & &1.latency_ms)
        tokens = Enum.map(successful_results, & &1.tokens)
        quality_scores = Enum.map(successful_results, & &1.quality_score)

        %{
          provider: provider,
          success_rate: length(successful_results) / length(results),
          avg_latency_ms: Enum.sum(latencies) / length(latencies),
          min_latency_ms: Enum.min(latencies),
          max_latency_ms: Enum.max(latencies),
          avg_tokens: Enum.sum(tokens) / length(tokens),
          avg_quality: Enum.sum(quality_scores) / length(quality_scores),
          total_iterations: iterations
        }
      end
    end

    defp calculate_benchmark_summary(results) do
      if Enum.empty?(results) do
        %{fastest_provider: nil, most_reliable: nil, best_quality: nil}
      else
        fastest = Enum.min_by(results, & &1.avg_latency_ms)
        most_reliable = Enum.max_by(results, & &1.success_rate)
        best_quality = Enum.max_by(results, & &1.avg_quality)

        %{
          fastest_provider: fastest.provider,
          most_reliable: most_reliable.provider,
          best_quality: best_quality.provider,
          overall_avg_latency: Enum.sum(Enum.map(results, & &1.avg_latency_ms)) / length(results)
        }
      end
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

  defp resolve_provider(:auto, _opts, trace_id) do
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

  @doc "Get model for provider/profile combination"
  @spec get_model_for_profile(atom(), atom()) :: String.t()
  def get_model_for_profile(provider, profile) do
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

  def validate_response(response, original_prompt, _opts, trace_id) do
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

  defp calculate_quality_score(response, _original_prompt) do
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
    # Only track if tenant_id/user_id is provided
    case opts[:user_id] || opts[:tenant_id] do
      nil ->
        Logger.debug("LLM Unified: Skipping cost tracking (no tenant_id)")
        :ok

      tenant_id ->
        usage_data = %{
          prompt_tokens: Map.get(response.usage, :prompt_tokens, 0),
          completion_tokens: Map.get(response.usage, :completion_tokens, 0),
          total_tokens: Map.get(response.usage, :total_tokens, 0),
          cost: response.cost || 0.0
        }

        case safe_call_module(@cost_tracker_module, :increment, [
          tenant_id,
          response.provider,
          response.model,
          usage_data
        ]) do
          :ok -> :ok
          {:error, reason} ->
            Logger.warning("Failed to track cost: #{inspect(reason)}")
            :ok
          :module_not_loaded ->
            Logger.debug("CostTracker module not loaded, skipping cost tracking")
            :ok
        end
    end
  end

  @doc false
  # TODO: Integrate with conversation memory system
  # Currently conversation storage is handled in ChatAction.store_conversation_turn/4
  def store_conversation_if_needed(_prompt, _response, opts) do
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

  @doc "Emit telemetry event"
  @spec emit_telemetry(atom(), map(), map()) :: :ok
  def emit_telemetry(event, measurements, metadata) do
    :telemetry.execute([:prismatic, :llm, :unified, event], measurements, metadata)
  end

  # ============================================================================
  # Helper Functions for Safe Module Calls
  # ============================================================================

  # Helper function for safe module calls with error handling
  defp safe_call_module(module, function, args) do
    if :code.is_loaded(module) == false do
      :module_not_loaded
    else
      try do
        apply(module, function, args)
      rescue
        e ->
          Logger.warning("Error calling #{inspect(module)}.#{function}: #{inspect(e)}")
          {:error, e}
      catch
        :error, reason ->
          Logger.warning("Error calling #{inspect(module)}.#{function}: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end
end