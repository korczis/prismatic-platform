defmodule Prismatic.LLM.Router do
  @moduledoc """
  LLM Router for intelligent provider selection and prompt management.

  Handles:
  - Provider routing based on model capabilities and availability
  - Prompt stacking with system prompts, memory injection, and tool definitions
  - Memory policy enforcement and memory injection
  - Load balancing across multiple provider instances
  - Fallback strategies when providers are unavailable
  - Cost optimization and budget management

  ## Router Configuration

      config = %{
        providers: [
          {:openai, OpenAI, %{api_key: "sk-..."}},
          {:anthropic, Anthropic, %{api_key: "sk-ant-..."}},
          {:ollama, Ollama, %{base_url: "http://localhost:11434"}},
          {:lm_studio, LMStudio, %{base_url: "http://localhost:1234/v1"}}
        ],
        routing_strategy: :capability_based,  # :round_robin, :lowest_cost, :fastest
        fallback_strategy: :next_available,   # :fail_fast, :queue_retry
        memory_policy: :auto_inject,          # :explicit_only, :disabled
        prompt_stacking: :enabled,            # :disabled
        cost_budget: %{daily_limit: 100.0, currency: "USD"}
      }

  ## Example Usage

      # Route based on model requirements
      {:ok, response} = Router.chat(
        messages,
        model: "gpt-4",
        memory_context: conversation_id,
        system_prompt: "You are a helpful assistant",
        tools: [search_tool, calculator_tool]
      )

      # Stream with automatic provider selection
      {:ok, stream_ref} = Router.stream_chat(
        messages,
        model_type: :code_generation,
        memory_policy: :include_recent,
        cost_limit: 5.0
      )
  """

  alias Prismatic.LLM.Contracts.{Message, ProviderResponse, StreamChunk}
  alias Prismatic.LLM.{Provider, MemoryManager, PromptLibrary, TelemetryTracker}
  alias Prismatic.LLM.Providers.{OpenAI, Anthropic, Ollama, LMStudio}

  require Logger

  @type provider_config :: {atom(), module(), map()}
  @type routing_strategy :: :capability_based | :round_robin | :lowest_cost | :fastest
  @type fallback_strategy :: :next_available | :fail_fast | :queue_retry
  @type memory_policy :: :auto_inject | :explicit_only | :disabled
  @type model_type :: :general | :code_generation | :analysis | :creative | :local_only

  @type router_config :: %{
    providers: [provider_config()],
    routing_strategy: routing_strategy(),
    fallback_strategy: fallback_strategy(),
    memory_policy: memory_policy(),
    prompt_stacking: boolean(),
    cost_budget: map() | nil
  }

  @type chat_opts :: [
    model: String.t(),
    model_type: model_type(),
    memory_context: String.t(),
    memory_policy: memory_policy(),
    system_prompt: String.t(),
    system_prompt_id: String.t(),
    tools: [map()],
    temperature: float(),
    max_tokens: non_neg_integer(),
    cost_limit: float(),
    timeout: non_neg_integer(),
    prefer_local: boolean()
  ]

  @default_config %{
    providers: [],
    routing_strategy: :capability_based,
    fallback_strategy: :next_available,
    memory_policy: :auto_inject,
    prompt_stacking: true,
    cost_budget: nil
  }

  # Provider capabilities mapping
  @provider_capabilities %{
    OpenAI => %{
      models: ["gpt-4", "gpt-3.5-turbo", "gpt-4-32k"],
      capabilities: [:chat, :streaming, :tools, :vision],
      cost_tier: :premium,
      latency_tier: :fast
    },
    Anthropic => %{
      models: ["claude-3-opus-20240229", "claude-3-sonnet-20240229", "claude-3-haiku-20240307"],
      capabilities: [:chat, :streaming, :tools, :vision, :artifacts],
      cost_tier: :premium,
      latency_tier: :fast
    },
    Ollama => %{
      models: ["llama2", "codellama", "mistral", "neural-chat"],
      capabilities: [:chat, :streaming, :local],
      cost_tier: :free,
      latency_tier: :variable
    },
    LMStudio => %{
      models: ["local-model"],
      capabilities: [:chat, :streaming, :local, :openai_compatible],
      cost_tier: :free,
      latency_tier: :variable
    }
  }

  @doc """
  Send messages through the router with intelligent provider selection.
  """
  @spec chat([Message.t()], router_config(), chat_opts()) ::
    {:ok, ProviderResponse.t()} | {:error, atom()}
  def chat(messages, config \\ @default_config, opts \\ []) do
    with {:ok, provider, provider_config} <- select_provider(config, opts),
         {:ok, enhanced_messages} <- enhance_messages(messages, config, opts),
         {:ok, response} <- provider.chat(enhanced_messages, provider_config, opts) do

      # Track usage and costs
      track_usage(provider, response, opts)

      {:ok, response}
    else
      {:error, :no_available_provider} ->
        handle_fallback(messages, config, opts)

      error ->
        error
    end
  end

  @doc """
  Stream messages through the router with provider selection.
  """
  @spec stream_chat([Message.t()], router_config(), chat_opts()) ::
    {:ok, reference()} | {:error, atom()}
  def stream_chat(messages, config \\ @default_config, opts \\ []) do
    with {:ok, provider, provider_config} <- select_provider(config, opts),
         {:ok, enhanced_messages} <- enhance_messages(messages, config, opts),
         {:ok, stream_ref} <- provider.stream_chat(enhanced_messages, provider_config, opts) do

      # Monitor stream for cost tracking
      monitor_stream(provider, stream_ref, opts)

      {:ok, stream_ref}
    else
      {:error, :no_available_provider} ->
        handle_stream_fallback(messages, config, opts)

      error ->
        error
    end
  end

  @doc """
  Check health of all configured providers.
  """
  @spec health_check(router_config()) :: %{atom() => map()}
  def health_check(config) do
    config.providers
    |> Enum.map(fn {name, module, provider_config} ->
      health_result = case module.health_check(provider_config) do
        {:ok, health} -> Map.put(health, :status, :healthy)
        {:error, reason} -> %{status: :unhealthy, error: reason}
      end

      {name, health_result}
    end)
    |> Map.new()
  end

  @doc """
  Get available models from all providers.
  """
  @spec list_models(router_config()) :: {:ok, map()} | {:error, atom()}
  def list_models(config) do
    models_by_provider = config.providers
    |> Enum.map(fn {name, module, provider_config} ->
      case module.model_info(provider_config) do
        {:ok, %{models: models}} -> {name, models}
        {:error, _} -> {name, []}
      end
    end)
    |> Map.new()

    {:ok, models_by_provider}
  end

  @doc """
  Calculate estimated cost for a request across providers.
  """
  @spec estimate_cost([Message.t()], router_config(), chat_opts()) ::
    {:ok, map()} | {:error, atom()}
  def estimate_cost(messages, config, opts \\ []) do
    # Estimate token usage
    estimated_input_tokens = estimate_tokens(messages)
    estimated_output_tokens = Keyword.get(opts, :max_tokens, 1000)

    costs = config.providers
    |> Enum.map(fn {name, module, provider_config} ->
      model = get_model_for_provider(module, opts)

      case module.calculate_cost(model, estimated_input_tokens, estimated_output_tokens, provider_config) do
        {:ok, cost_info} -> {name, cost_info}
        {:error, _} -> {name, %{total_cost: 0.0, note: "Cost calculation unavailable"}}
      end
    end)
    |> Map.new()

    {:ok, costs}
  end

  # Private functions

  defp select_provider(config, opts) do
    strategy = Map.get(config, :routing_strategy, :capability_based)

    case strategy do
      :capability_based -> select_by_capability(config, opts)
      :round_robin -> select_round_robin(config, opts)
      :lowest_cost -> select_lowest_cost(config, opts)
      :fastest -> select_fastest(config, opts)
    end
  end

  defp select_by_capability(config, opts) do
    required_model = Keyword.get(opts, :model)
    model_type = Keyword.get(opts, :model_type, :general)
    prefer_local = Keyword.get(opts, :prefer_local, false)
    required_tools = Keyword.get(opts, :tools, [])

    candidates = config.providers
    |> Enum.filter(fn {_name, module, provider_config} ->
      capabilities = Map.get(@provider_capabilities, module, %{})

      # Check model availability
      model_match = case required_model do
        nil -> true
        model -> model in Map.get(capabilities, :models, [])
      end

      # Check capability requirements
      capability_match = case {model_type, required_tools} do
        {:local_only, _} -> :local in Map.get(capabilities, :capabilities, [])
        {_, []} -> true
        {_, _tools} -> :tools in Map.get(capabilities, :capabilities, [])
      end

      # Check local preference
      local_match = if prefer_local do
        :local in Map.get(capabilities, :capabilities, [])
      else
        true
      end

      model_match and capability_match and local_match
    end)

    case candidates do
      [] -> {:error, :no_available_provider}
      [{name, module, provider_config} | _] -> {:ok, module, provider_config}
    end
  end

  defp select_round_robin(config, _opts) do
    # Simple round-robin selection (would need state management for real implementation)
    case config.providers do
      [] -> {:error, :no_available_provider}
      [{_name, module, provider_config} | _] -> {:ok, module, provider_config}
    end
  end

  defp select_lowest_cost(config, opts) do
    case estimate_cost([], config, opts) do
      {:ok, costs} ->
        {_name, module, provider_config} =
          config.providers
          |> Enum.min_by(fn {name, _module, _config} ->
            get_in(costs, [name, :total_cost]) || Float.max_finite()
          end)

        {:ok, module, provider_config}

      {:error, _} ->
        select_by_capability(config, opts)  # Fallback
    end
  end

  defp select_fastest(config, _opts) do
    # Select based on latency tier (would need real latency tracking)
    fast_providers = config.providers
    |> Enum.filter(fn {_name, module, _config} ->
      capabilities = Map.get(@provider_capabilities, module, %{})
      Map.get(capabilities, :latency_tier) == :fast
    end)

    case fast_providers do
      [] -> select_by_capability(config, [])  # Fallback
      [{_name, module, provider_config} | _] -> {:ok, module, provider_config}
    end
  end

  defp enhance_messages(messages, config, opts) do
    if Map.get(config, :prompt_stacking, true) do
      messages
      |> inject_system_prompt(opts)
      |> inject_memory(config, opts)
      |> inject_tools(opts)
      |> wrap_ok()
    else
      {:ok, messages}
    end
  end

  defp inject_system_prompt(messages, opts) do
    case {Keyword.get(opts, :system_prompt), Keyword.get(opts, :system_prompt_id)} do
      {nil, nil} ->
        messages

      {prompt, nil} when is_binary(prompt) ->
        system_message = %Message{
          role: :system,
          content: prompt
        }
        [system_message | messages]

      {nil, prompt_id} when is_binary(prompt_id) ->
        case PromptLibrary.get_latest_version(prompt_id) do
          {:ok, prompt_version} ->
            system_message = %Message{
              role: :system,
              content: prompt_version.body
            }
            [system_message | messages]

          {:error, _} ->
            messages
        end

      {prompt, _prompt_id} ->
        # Direct prompt takes precedence
        system_message = %Message{
          role: :system,
          content: prompt
        }
        [system_message | messages]
    end
  end

  defp inject_memory(messages, config, opts) do
    memory_policy = Keyword.get(opts, :memory_policy, Map.get(config, :memory_policy, :auto_inject))

    case {memory_policy, Keyword.get(opts, :memory_context)} do
      {:disabled, _} -> messages
      {:explicit_only, nil} -> messages
      {_policy, nil} -> messages
      {policy, context_id} ->
        case MemoryManager.get_relevant_memories(context_id, policy) do
          {:ok, []} -> messages
          {:ok, memories} ->
            memory_content = format_memories(memories)
            memory_message = %Message{
              role: :system,
              content: "Relevant context:\n#{memory_content}"
            }
            [memory_message | messages]

          {:error, _} -> messages
        end
    end
  end

  defp inject_tools(messages, opts) do
    case Keyword.get(opts, :tools) do
      nil -> messages
      [] -> messages
      _tools -> messages  # Tools are handled at the provider level
    end
  end

  defp format_memories(memories) do
    memories
    |> Enum.map(fn memory ->
      "- #{memory.content} (#{memory.kind}, score: #{memory.score})"
    end)
    |> Enum.join("\n")
  end

  defp wrap_ok(result), do: {:ok, result}

  defp handle_fallback(messages, config, opts) do
    case Map.get(config, :fallback_strategy, :next_available) do
      :fail_fast ->
        {:error, :no_available_provider}

      :next_available ->
        # Try the next available provider (simplified)
        {:error, :no_available_provider}

      :queue_retry ->
        # Queue for retry when providers become available
        {:error, :no_available_provider}
    end
  end

  defp handle_stream_fallback(_messages, _config, _opts) do
    {:error, :no_available_provider}
  end

  defp track_usage(provider, response, opts) do
    case response.usage do
      usage when map_size(usage) > 0 ->
        TelemetryTracker.track_usage(provider, usage, opts)

      _ ->
        :ok
    end
  end

  defp monitor_stream(provider, stream_ref, opts) do
    # Monitor stream for usage tracking
    spawn(fn ->
      receive do
        {:stream_done, ^stream_ref, final_response} ->
          track_usage(provider, final_response, opts)
      after
        300_000 ->  # 5 minute timeout
          :timeout
      end
    end)
  end

  defp estimate_tokens(messages) do
    # Rough estimation: 4 characters per token
    messages
    |> Enum.map(&String.length(&1.content))
    |> Enum.sum()
    |> div(4)
  end

  defp get_model_for_provider(module, opts) do
    required_model = Keyword.get(opts, :model)

    case {module, required_model} do
      {OpenAI, nil} -> "gpt-3.5-turbo"
      {Anthropic, nil} -> "claude-3-sonnet-20240229"
      {Ollama, nil} -> "llama2"
      {LMStudio, nil} -> "local-model"
      {_module, model} -> model
    end
  end
end