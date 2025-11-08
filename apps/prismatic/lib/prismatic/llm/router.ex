defmodule Prismatic.LLM.Router do
  @moduledoc """
  Intelligent LLM request routing based on complexity, cost, and provider capabilities.

  This module implements intelligent routing logic to select optimal LLM providers based on:
  - Request complexity (simple vs complex prompts)
  - Cost optimization (free local models vs paid cloud APIs)
  - Load balancing (distribute across healthy providers)
  - Provider availability and health status
  - Token count estimation and context window requirements
  - Capability matching (streaming, embeddings, vision, etc.)

  ## Routing Strategies

  ### 1. Cost-Optimized Routing
  Routes simple requests to free local models (Ollama, LM Studio) and complex
  requests to premium cloud providers (OpenAI, Anthropic).

  ### 2. Performance-Optimized Routing
  Routes to providers with lowest latency and highest throughput.

  ### 3. Capability-Based Routing
  Matches request requirements (embeddings, streaming, vision) to provider capabilities.

  ### 4. Load-Balanced Routing
  Distributes requests evenly across healthy providers to prevent overload.

  ## Usage

      # Route request with cost optimization
      {:ok, provider} = Router.route_request(request, strategy: :cost_optimized)

      # Route with performance priority
      {:ok, provider} = Router.route_request(request, strategy: :performance)

      # Route based on capabilities
      {:ok, provider} = Router.route_request(request,
        strategy: :capability,
        required_capabilities: [:streaming, :vision]
      )

  ## Integration with Orchestrator

  The Router works in conjunction with PrismaticWeb.LLM.Orchestrator:
  1. Orchestrator receives request
  2. Router selects optimal provider
  3. Orchestrator executes request with selected provider
  4. Circuit breaker handles failures and triggers re-routing
  """

  require Logger
  alias Prismatic.LLM.ProviderRegistry

  @type routing_strategy ::
          :cost_optimized | :performance | :capability | :load_balanced | :random
  @type request :: map()
  @type provider :: atom()
  @type routing_result :: {:ok, provider()} | {:error, term()}

  @doc """
  Routes an LLM request to the optimal provider.

  ## Parameters
  - `request` - Request map containing messages, options, and metadata
  - `opts` - Routing options:
    - `:strategy` - Routing strategy (default: :cost_optimized)
    - `:required_capabilities` - List of required capabilities
    - `:exclude_providers` - List of providers to exclude
    - `:max_cost_per_token` - Maximum acceptable cost per token
    - `:max_latency_ms` - Maximum acceptable latency

  ## Returns
  - `{:ok, provider}` - Selected provider atom
  - `{:error, reason}` - No suitable provider found

  ## Examples

      # Cost-optimized routing
      {:ok, :ollama} = Router.route_request(
        %{messages: [%{role: :user, content: "Hello"}]},
        strategy: :cost_optimized
      )

      # Performance routing
      {:ok, :openai} = Router.route_request(
        %{messages: [...]},
        strategy: :performance,
        max_latency_ms: 500
      )

      # Capability-based routing
      {:ok, :anthropic} = Router.route_request(
        %{messages: [...], attachments: [...]},
        strategy: :capability,
        required_capabilities: [:vision, :streaming]
      )
  """
  @spec route_request(request(), keyword()) :: routing_result()
  def route_request(request, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :cost_optimized)

    Logger.debug("[LLM.Router] Routing request with strategy: #{strategy}")

    case strategy do
      :cost_optimized -> route_cost_optimized(request, opts)
      :performance -> route_performance(request, opts)
      :capability -> route_by_capability(request, opts)
      :load_balanced -> route_load_balanced(request, opts)
      :random -> route_random(opts)
      _ -> {:error, :unknown_strategy}
    end
  end

  @doc """
  Estimates request complexity for routing decisions.

  ## Complexity Factors
  - Token count (higher tokens = higher complexity)
  - Conversation length (longer history = higher complexity)
  - Presence of attachments or special features
  - Required capabilities (vision, function calling, etc.)

  ## Returns
  - `:simple` - Can be handled by local models
  - `:moderate` - May benefit from mid-tier models
  - `:complex` - Requires premium models

  ## Examples

      estimate_complexity(%{
        messages: [%{role: :user, content: "Hello"}]
      })
      # => :simple

      estimate_complexity(%{
        messages: [lengthy conversation...],
        attachments: [image1, image2]
      })
      # => :complex
  """
  @spec estimate_complexity(request()) :: :simple | :moderate | :complex
  def estimate_complexity(request) do
    factors = [
      token_complexity(request),
      conversation_complexity(request),
      feature_complexity(request),
      attachment_complexity(request)
    ]

    complexity_score = Enum.sum(factors)

    cond do
      complexity_score < 3 -> :simple
      complexity_score < 6 -> :moderate
      true -> :complex
    end
  end

  @doc """
  Calculates estimated cost for a request with a specific provider.

  ## Parameters
  - `request` - Request map
  - `provider` - Provider atom

  ## Returns
  - `{:ok, cost_usd}` - Estimated cost in USD
  - `{:error, reason}` - Cost calculation failed

  ## Examples

      {:ok, 0.002} = estimate_cost(request, :openai)
      {:ok, 0.0} = estimate_cost(request, :ollama)  # Free local model
  """
  @spec estimate_cost(request(), provider()) :: {:ok, float()} | {:error, term()}
  def estimate_cost(request, provider) do
    with {:ok, info} <- ProviderRegistry.get_provider_info(provider),
         estimated_tokens <- estimate_token_count(request) do
      cost_per_token = get_cost_per_token(provider, info)
      estimated_cost = estimated_tokens * cost_per_token

      {:ok, Float.round(estimated_cost, 6)}
    end
  end

  ## Private Functions - Routing Strategies

  # Cost-optimized routing: prefer free local models for simple requests
  defp route_cost_optimized(request, opts) do
    complexity = estimate_complexity(request)
    exclude = Keyword.get(opts, :exclude_providers, [])

    candidates =
      case complexity do
        :simple ->
          # Simple requests: try local models first
          [:ollama, :lm_studio, :openai, :anthropic]
          |> Enum.reject(&(&1 in exclude))

        :moderate ->
          # Moderate requests: prefer cost-effective cloud models
          [:anthropic, :openai, :ollama, :lm_studio]
          |> Enum.reject(&(&1 in exclude))

        :complex ->
          # Complex requests: use premium models
          [:openai, :anthropic, :ollama]
          |> Enum.reject(&(&1 in exclude))
      end

    select_first_healthy(candidates, opts)
  end

  # Performance routing: prefer low-latency providers
  defp route_performance(_request, opts) do
    max_latency = Keyword.get(opts, :max_latency_ms, 1000)
    exclude = Keyword.get(opts, :exclude_providers, [])

    with {:ok, all_status} <- ProviderRegistry.health_check_all() do
      # Filter healthy providers within latency threshold
      candidates =
        all_status
        |> Enum.filter(fn {provider, status} ->
          provider not in exclude and
            Map.get(status, :healthy, false) and
            Map.get(status, :latency_ms, 9999) < max_latency
        end)
        |> Enum.sort_by(fn {_provider, status} -> Map.get(status, :latency_ms, 9999) end)
        |> Enum.map(fn {provider, _status} -> provider end)

      case candidates do
        [] ->
          Logger.warning("[LLM.Router] No providers meet performance requirements")
          {:error, :no_providers_meet_requirements}

        [provider | _] ->
          Logger.info("[LLM.Router] Selected #{provider} for performance")
          {:ok, provider}
      end
    end
  end

  # Capability-based routing: match required capabilities
  defp route_by_capability(_request, opts) do
    required = Keyword.get(opts, :required_capabilities, [])
    exclude = Keyword.get(opts, :exclude_providers, [])

    case ProviderRegistry.find_by_capability(required) do
      {:ok, []} ->
        Logger.error(
          "[LLM.Router] No providers support required capabilities: #{inspect(required)}"
        )

        {:error, :no_providers_with_capabilities}

      {:ok, capable_providers} ->
        candidates =
          capable_providers
          |> Enum.reject(&(&1 in exclude))
          |> Enum.filter(&provider_configured?/1)

        select_first_healthy(candidates, opts)
    end
  end

  # Load-balanced routing: distribute evenly across healthy providers
  defp route_load_balanced(_request, opts) do
    exclude = Keyword.get(opts, :exclude_providers, [])

    with {:ok, all_status} <- ProviderRegistry.health_check_all() do
      healthy_providers =
        all_status
        |> Enum.filter(fn {provider, status} ->
          provider not in exclude and Map.get(status, :healthy, false)
        end)
        |> Enum.map(fn {provider, _status} -> provider end)

      case healthy_providers do
        [] -> {:error, :no_healthy_providers}
        providers -> {:ok, Enum.random(providers)}
      end
    end
  end

  # Random routing: for testing and fallback
  defp route_random(opts) do
    exclude = Keyword.get(opts, :exclude_providers, [])

    all_providers = ProviderRegistry.list_providers()
    candidates = Enum.reject(all_providers, &(&1 in exclude))

    case candidates do
      [] -> {:error, :no_providers_available}
      providers -> {:ok, Enum.random(providers)}
    end
  end

  ## Private Functions - Selection Logic

  # Select first healthy provider from candidate list
  defp select_first_healthy(candidates, _opts) do
    case Enum.find(candidates, &provider_healthy?/1) do
      nil ->
        Logger.warning("[LLM.Router] No healthy providers in candidates: #{inspect(candidates)}")
        {:error, :no_healthy_providers}

      provider ->
        Logger.info("[LLM.Router] Selected provider: #{provider}")
        {:ok, provider}
    end
  end

  # Check if provider is configured and healthy
  defp provider_healthy?(provider) do
    case ProviderRegistry.health_check(provider) do
      :ok -> true
      {:error, :not_configured} -> false
      {:error, _reason} -> false
    end
  end

  # Check if provider is configured
  defp provider_configured?(provider) do
    ProviderRegistry.is_provider_configured?(provider)
  end

  ## Private Functions - Complexity Estimation

  # Token-based complexity (0-3 points)
  defp token_complexity(request) do
    tokens = estimate_token_count(request)

    cond do
      tokens < 500 -> 0
      tokens < 2000 -> 1
      tokens < 5000 -> 2
      true -> 3
    end
  end

  # Conversation length complexity (0-2 points)
  defp conversation_complexity(request) do
    messages = Map.get(request, :messages, [])
    message_count = length(messages)

    cond do
      message_count < 5 -> 0
      message_count < 15 -> 1
      true -> 2
    end
  end

  # Feature complexity (0-2 points)
  defp feature_complexity(request) do
    features = [
      Map.has_key?(request, :functions),
      Map.has_key?(request, :tools),
      Map.get(request, :stream, false),
      Map.get(request, :temperature, 0.7) > 1.0
    ]

    Enum.count(features, & &1)
    |> min(2)
  end

  # Attachment complexity (0-3 points)
  defp attachment_complexity(request) do
    attachments = Map.get(request, :attachments, [])

    case length(attachments) do
      0 -> 0
      1 -> 1
      count when count < 5 -> 2
      _ -> 3
    end
  end

  ## Private Functions - Cost Estimation

  # Estimate total tokens for request
  defp estimate_token_count(request) do
    messages = Map.get(request, :messages, [])

    # Simple estimation: ~4 characters per token
    total_chars =
      messages
      |> Enum.map(fn msg ->
        content = Map.get(msg, :content, "")
        String.length(content)
      end)
      |> Enum.sum()

    # Add 10 tokens for overhead
    div(total_chars, 4) + 10
  end

  # Get cost per token for provider (in USD)
  defp get_cost_per_token(_provider, info) do
    case info[:cost_tier] do
      :free -> 0.0
      # $0.001 per 1K tokens
      :low -> 0.000001
      # $0.005 per 1K tokens
      :medium -> 0.000005
      # $0.01 per 1K tokens
      :premium -> 0.00001
      # Default to premium pricing
      _ -> 0.00001
    end
  end

  ## Public Coordination API

  @doc """
  Lists all configured LLM providers.

  Returns a list of provider atoms that are currently configured and available.

  ## Examples

      Router.list_providers()
      # => [:openai, :anthropic, :ollama, :lm_studio]
  """
  @spec list_providers() :: [provider()]
  def list_providers do
    ProviderRegistry.list_providers()
  end

  @doc """
  Checks the health status of a specific provider.

  ## Parameters
  - `provider` - Provider atom to check

  ## Returns
  - `:ok` - Provider is healthy and responding
  - `{:error, :not_configured}` - Provider not configured
  - `{:error, reason}` - Provider unhealthy

  ## Examples

      Router.health_check(:openai)
      # => :ok

      Router.health_check(:unconfigured_provider)
      # => {:error, :not_configured}
  """
  @spec health_check(provider()) :: :ok | {:error, term()}
  def health_check(provider) do
    ProviderRegistry.health_check(provider)
  end

  @doc """
  Selects the optimal provider for a given task specification.

  This is a convenience wrapper around `route_request/2` with a simplified interface
  for generic coordination systems.

  ## Parameters
  - `task_spec` - Map containing task description and constraints:
    - `:task` - Task description (string)
    - `:complexity` - Optional complexity hint (:simple | :moderate | :complex)
    - `:constraints` - Optional constraints map:
      - `:max_cost` - Maximum cost per request
      - `:max_latency_ms` - Maximum acceptable latency
      - `:required_capabilities` - List of required capabilities
      - `:preferred_providers` - List of preferred providers
      - `:exclude_providers` - List of providers to exclude
  - `opts` - Additional routing options (passed to route_request/2)

  ## Returns
  - `{:ok, provider}` - Successfully selected provider
  - `{:error, reason}` - No suitable provider found

  ## Examples

      task_spec = %{
        task: "Generate code review",
        complexity: :complex,
        constraints: %{
          max_cost: 0.10,
          required_capabilities: [:streaming]
        }
      }
      Router.select_provider(task_spec, [])
      # => {:ok, :anthropic}

      task_spec = %{task: "Simple translation"}
      Router.select_provider(task_spec, [])
      # => {:ok, :ollama}
  """
  @spec select_provider(map(), keyword()) :: routing_result()
  def select_provider(task_spec, opts \\ []) when is_map(task_spec) do
    # Convert task_spec to router request format
    request = %{
      messages: [%{role: :user, content: Map.get(task_spec, :task, "")}],
      # Default complexity or estimated from task
      complexity: Map.get(task_spec, :complexity, :moderate),
      # Pass through any additional metadata
      metadata: task_spec
    }

    # Extract constraints from task_spec
    constraints = Map.get(task_spec, :constraints, %{})

    # Build routing options
    routing_opts =
      opts
      |> Keyword.put(:exclude_providers, Map.get(constraints, :exclude_providers, []))
      |> Keyword.put(:required_capabilities, Map.get(constraints, :required_capabilities, []))
      |> Keyword.put(:max_latency_ms, Map.get(constraints, :max_latency_ms))

    # Determine routing strategy based on constraints and complexity
    strategy =
      cond do
        Map.has_key?(constraints, :required_capabilities) -> :capability
        Map.has_key?(constraints, :max_latency_ms) -> :performance
        Map.has_key?(constraints, :preferred_providers) -> :load_balanced
        true -> :cost_optimized
      end

    routing_opts = Keyword.put(routing_opts, :strategy, strategy)

    # Route the request
    route_request(request, routing_opts)
  end
end
