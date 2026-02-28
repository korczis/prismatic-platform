defprotocol Prismatic.LLM.RoutingProtocol do
  @moduledoc """
  Mycelial Routing Protocol - Protocol-based LLM routing with decision trace.

  This protocol defines a minimalistic interface for LLM routing strategies
  with comprehensive decision logging. Each implementation must provide:

  - Strategy-specific routing logic
  - Detailed decision trace generation
  - Fallback capability handling
  - Health assessment integration

  ## Protocol Design

  The protocol follows mycelial patterns:
  - **Distributed decision-making**: Each implementation handles its domain
  - **Trace propagation**: Decisions flow through interconnected strategies
  - **Adaptive selection**: Protocol chooses optimal implementation dynamically
  - **Fault tolerance**: Automatic fallback between implementations

  ## Implementation Strategy

  ```elixir
  defimpl Prismatic.LLM.RoutingProtocol, for: RequestBased do
    @spec route(term(), term()) :: term()
    def route(request, options) do
      # Request-based routing logic
    end

    @spec decision_trace(term(), term(), term()) :: term()
    def decision_trace(request, result, options) do
      # Generate detailed decision trace
    end
  end
  ```

  ## Telemetry

  All protocol operations emit telemetry events:
  - `[:prismatic, :router, :decision, :start]`
  - `[:prismatic, :router, :decision, :stop]`
  - `[:prismatic, :router, :decision, :fallback]`
  - `[:prismatic, :router, :decision, :error]`

  ## Usage

  ```elixir
  # Route request through protocol
  request = %RequestBased{prompt: "Hello", complexity: :simple}
  {:ok, provider, trace} = RoutingProtocol.route_with_trace(request, [])

  # Automatic fallback on failure
  request = %CapabilityBased{required: [:streaming]}
  {:ok, provider, trace} = RoutingProtocol.route_with_fallback(request,
    fallback_strategies: [RequestBased, LoadBalanced])
  ```
  """

  @type request :: struct()
  @type provider :: atom()
  @type routing_result :: {:ok, provider()} | {:error, term()}
  @type decision_entry :: %{
          timestamp: DateTime.t(),
          strategy: atom(),
          reasoning: String.t(),
          provider: provider() | nil,
          metadata: map()
        }
  @type decision_trace :: [decision_entry()]

  @doc """
  Routes a request to the optimal provider based on strategy implementation.

  ## Parameters
  - `request` - Request struct (implementation determines routing logic)
  - `options` - Strategy-specific options and constraints

  ## Returns
  - `{:ok, provider}` - Successfully selected provider
  - `{:error, reason}` - No suitable provider found

  ## Examples

      # Request-based routing
      request = %RequestBased{prompt: "Hello", complexity: :simple}
      {:ok, :ollama} = RoutingProtocol.route(request, [])

      # Capability-based routing
      request = %CapabilityBased{required: [:streaming, :vision]}
      {:ok, :openai} = RoutingProtocol.route(request, [])
  """
  @spec route(request(), keyword()) :: routing_result()
  def route(request, options \\ [])

  @doc """
  Generates a detailed decision trace explaining routing logic.

  The trace includes:
  - Timestamp for each decision step
  - Strategy used for routing
  - Reasoning behind provider selection
  - Metadata about request analysis
  - Fallback attempts (if any)

  ## Parameters
  - `request` - Original request struct
  - `result` - Routing result (provider or error)
  - `options` - Options used during routing

  ## Returns
  - `decision_trace()` - Ordered list of decision entries

  ## Example Trace

      [
        %{
          timestamp: ~U[2025-11-07 10:30:15.123Z],
          strategy: RequestBased,
          reasoning: "Simple request routed to cost-effective local model",
          provider: :ollama,
          metadata: %{
            complexity: :simple,
            token_count: 45,
            cost_tier: :free
          }
        }
      ]
  """
  @spec decision_trace(request(), routing_result(), keyword()) :: decision_trace()
  def decision_trace(request, result, options \\ [])

  @doc """
  Assesses the health and suitability of a provider for the given request.

  ## Parameters
  - `request` - Request struct to assess against
  - `provider` - Provider atom to assess
  - `options` - Assessment options

  ## Returns
  - `:healthy` - Provider is optimal for this request
  - `:degraded` - Provider works but suboptimal
  - `:unhealthy` - Provider should not be used
  - `{:error, reason}` - Assessment failed

  ## Examples

      request = %RequestBased{complexity: :complex}
      :healthy = RoutingProtocol.assess_provider_health(request, :openai, [])
      :degraded = RoutingProtocol.assess_provider_health(request, :ollama, [])
  """
  @spec assess_provider_health(request(), provider(), keyword()) ::
          :healthy | :degraded | :unhealthy | {:error, term()}
  def assess_provider_health(request, provider, options \\ [])
end
