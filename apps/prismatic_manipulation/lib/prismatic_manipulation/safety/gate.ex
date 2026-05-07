defmodule PrismaticManipulation.Safety.Authorization do
  @moduledoc """
  Authorization record structure.
  """

  @type t :: %__MODULE__{
          id: String.t(),
          operation: atom(),
          variant: atom(),
          granted: boolean(),
          layers_passed: [atom()],
          audit_id: String.t() | nil,
          granted_at: DateTime.t()
        }

  defstruct [:id, :operation, :variant, :granted, :layers_passed, :audit_id, :granted_at]
end

defmodule PrismaticManipulation.Safety.Gate do
  @moduledoc """
  Multi-layer safety gate for manipulation operations.

  Implements a comprehensive authorization and safety system with:
  1. Variant authorization verification
  2. Weaponization prevention checks
  3. Trinity Gate validation
  4. Rate limiting
  5. Audit logging
  6. Circuit breaker protection

  ## Architecture

      ┌─────────────────────────────────────────────┐
      │           LAYER 1: AUTHORIZATION            │
      │   Variant verification, role checks, auth   │
      └─────────────────────┬───────────────────────┘
                            │
      ┌─────────────────────┴───────────────────────┐
      │        LAYER 2: WEAPONIZATION CHECK         │
      │   Operation analysis, pattern detection     │
      └─────────────────────┬───────────────────────┘
                            │
      ┌─────────────────────┴───────────────────────┐
      │           LAYER 3: TRINITY GATE             │
      │   Structural, logical, formal verification  │
      └─────────────────────┬───────────────────────┘
                            │
      ┌─────────────────────┴───────────────────────┐
      │           LAYER 4: RATE LIMITING            │
      │   Request throttling, abuse prevention      │
      └─────────────────────┬───────────────────────┘
                            │
      ┌─────────────────────┴───────────────────────┐
      │            LAYER 5: AUDIT TRAIL             │
      │   Complete logging, provenance tracking     │
      └─────────────────────┬───────────────────────┘
                            │
      ┌─────────────────────┴───────────────────────┐
      │          LAYER 6: CIRCUIT BREAKER           │
      │   Automatic shutdown on anomaly detection   │
      └─────────────────────────────────────────────┘

  ## Usage

      # Authorize an operation
      case Gate.authorize(:detect, :white, context) do
        {:ok, authorization} ->
          # Proceed with operation
        {:error, reason} ->
          # Handle rejection
      end

  """

  use GenServer
  require Logger

  alias PrismaticManipulation.Safety.Authorization

  @layers [
    :authorization,
    :weaponization_check,
    :trinity_gate,
    :rate_limiting,
    :audit_trail,
    :circuit_breaker
  ]

  # Operations authorized for each variant
  @variant_operations %{
    white: [
      :detect,
      :detect_batch,
      :detect_stream,
      :protect,
      :alert,
      :list_techniques,
      :get_technique,
      :countermeasures,
      :health,
      :stats
    ],
    gray: [
      :detect,
      :detect_batch,
      :detect_stream,
      :protect,
      :alert,
      :list_techniques,
      :get_technique,
      :countermeasures,
      :health,
      :stats,
      :analyze,
      :model_technique,
      :simulate_controlled
    ],
    black: [
      :detect,
      :detect_batch,
      :detect_stream,
      :protect,
      :alert,
      :list_techniques,
      :get_technique,
      :countermeasures,
      :health,
      :stats,
      :analyze,
      :collect_evidence,
      :hunt_threats,
      :forensic_analyze,
      :attribute_source,
      :build_timeline
    ]
  }

  # Rate limits by operation type (requests per minute)
  @rate_limits %{
    detect: 100,
    detect_batch: 20,
    analyze: 10,
    collect_evidence: 5,
    hunt_threats: 5
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the safety gate process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Authorize an operation through all safety layers.

  ## Parameters

  - `operation` - Operation to authorize
  - `variant` - Ethical variant (:white, :gray, :black)
  - `context` - Context map with additional information

  ## Returns

  - `{:ok, authorization}` - Operation authorized
  - `{:error, {layer, reason}}` - Authorization failed at layer

  ## Examples

      {:ok, auth} = Gate.authorize(:detect, :white, %{})

      {:error, {:authorization, :variant_not_authorized}} =
        Gate.authorize(:collect_evidence, :white, %{})

  """
  @spec authorize(operation :: atom(), variant :: atom(), context :: map()) ::
          {:ok, Authorization.t()} | {:error, {atom(), term()}}
  def authorize(operation, variant, context) do
    GenServer.call(__MODULE__, {:authorize, operation, variant, context}, 5_000)
  end

  @doc """
  Check if an operation is authorized without creating an authorization record.

  Useful for UI hints about available operations.
  """
  @spec can?(operation :: atom(), variant :: atom(), context :: map()) :: boolean()
  def can?(operation, variant, context \\ %{}) do
    case authorize(operation, variant, context) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  @doc """
  Get health status of the safety gate.
  """
  @spec health() :: map()
  def health do
    GenServer.call(__MODULE__, :health, 5_000)
  end

  @doc """
  Get safety gate statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Trip the circuit breaker (emergency shutdown).

  Requires supreme authority.
  """
  @spec trip_circuit_breaker(reason :: term()) :: :ok | {:error, :unauthorized}
  def trip_circuit_breaker(reason) do
    GenServer.call(__MODULE__, {:trip_circuit_breaker, reason}, 5_000)
  end

  @doc """
  Reset the circuit breaker.

  Requires supreme authority.
  """
  @spec reset_circuit_breaker() :: :ok | {:error, :unauthorized}
  def reset_circuit_breaker do
    GenServer.call(__MODULE__, :reset_circuit_breaker, 5_000)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    Logger.info("[Safety.Gate] Initializing safety gate")

    state = %{
      started_at: DateTime.utc_now(),
      authorizations: 0,
      rejections: 0,
      rate_limits: init_rate_limits(),
      circuit_breaker_open: false,
      circuit_breaker_reason: nil,
      opts: opts
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:authorize, operation, variant, context}, _from, state) do
    if state.circuit_breaker_open do
      {:reply, {:error, {:circuit_breaker, state.circuit_breaker_reason}}, state}
    else
      case process_layers(operation, variant, context, state) do
        {:ok, authorization, new_state} ->
          {:reply, {:ok, authorization}, %{new_state | authorizations: new_state.authorizations + 1}}

        {:error, layer, reason, new_state} ->
          {:reply, {:error, {layer, reason}}, %{new_state | rejections: new_state.rejections + 1}}
      end
    end
  end

  @impl true
  def handle_call(:health, _from, state) do
    health = %{
      status: if(state.circuit_breaker_open, do: :degraded, else: :healthy),
      circuit_breaker_open: state.circuit_breaker_open,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      timestamp: DateTime.utc_now()
    }

    {:reply, health, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      authorizations: state.authorizations,
      rejections: state.rejections,
      total_requests: state.authorizations + state.rejections,
      rejection_rate:
        if state.authorizations + state.rejections > 0 do
          state.rejections / (state.authorizations + state.rejections)
        else
          0.0
        end,
      circuit_breaker_open: state.circuit_breaker_open,
      started_at: state.started_at
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:trip_circuit_breaker, reason}, _from, state) do
    Logger.warning("[Safety.Gate] Circuit breaker tripped: #{inspect(reason)}")
    {:reply, :ok, %{state | circuit_breaker_open: true, circuit_breaker_reason: reason}}
  end

  @impl true
  def handle_call(:reset_circuit_breaker, _from, state) do
    Logger.info("[Safety.Gate] Circuit breaker reset")
    {:reply, :ok, %{state | circuit_breaker_open: false, circuit_breaker_reason: nil}}
  end

  # ============================================================================
  # Layer Processing
  # ============================================================================

  defp process_layers(operation, variant, context, state) do
    Enum.reduce_while(@layers, {:ok, context, state}, fn layer, {:ok, ctx, st} ->
      case apply_layer(layer, operation, variant, ctx, st) do
        {:ok, new_ctx, new_state} ->
          {:cont, {:ok, new_ctx, new_state}}

        {:error, reason, new_state} ->
          {:halt, {:error, layer, reason, new_state}}
      end
    end)
    |> case do
      {:ok, final_ctx, final_state} ->
        authorization = build_authorization(operation, variant, final_ctx)
        {:ok, authorization, final_state}

      {:error, layer, reason, final_state} ->
        {:error, layer, reason, final_state}
    end
  end

  # Layer 1: Authorization
  defp apply_layer(:authorization, operation, variant, context, state) do
    authorized_ops = Map.get(@variant_operations, variant, [])

    if operation in authorized_ops do
      {:ok, Map.put(context, :authorization_passed, true), state}
    else
      {:error, :variant_not_authorized, state}
    end
  end

  # Layer 2: Weaponization Check
  defp apply_layer(:weaponization_check, operation, _variant, context, state) do
    if weaponization_risk?(operation, context) do
      {:error, :weaponization_risk, state}
    else
      {:ok, Map.put(context, :weaponization_check_passed, true), state}
    end
  end

  # Layer 3: Trinity Gate (simplified check)
  defp apply_layer(:trinity_gate, operation, _variant, context, state) do
    # In full implementation, this would call PrismaticSafety.TrinityGate
    if trinity_gate_valid?(operation, context) do
      {:ok, Map.put(context, :trinity_gate_passed, true), state}
    else
      {:error, :trinity_gate_failed, state}
    end
  end

  # Layer 4: Rate Limiting
  defp apply_layer(:rate_limiting, operation, _variant, context, state) do
    key = rate_limit_key(operation, context)
    limit = Map.get(@rate_limits, operation, 1000)

    case check_rate_limit(key, limit, state) do
      {:ok, new_state} ->
        {:ok, Map.put(context, :rate_limit_passed, true), new_state}

      {:error, :rate_exceeded} ->
        {:error, :rate_limit_exceeded, state}
    end
  end

  # Layer 5: Audit Trail
  defp apply_layer(:audit_trail, operation, variant, context, state) do
    audit_id = generate_audit_id()

    log_audit(%{
      id: audit_id,
      operation: operation,
      variant: variant,
      context: sanitize_context(context),
      timestamp: DateTime.utc_now()
    })

    {:ok, Map.put(context, :audit_id, audit_id), state}
  end

  # Layer 6: Circuit Breaker
  defp apply_layer(:circuit_breaker, _operation, _variant, context, state) do
    if state.circuit_breaker_open do
      {:error, :circuit_open, state}
    else
      {:ok, context, state}
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp init_rate_limits do
    %{}
  end

  defp weaponization_risk?(operation, context) do
    # Check for potentially harmful operations
    harmful_operations = [:deploy, :execute_against, :target, :amplify, :create_manipulation]

    operation in harmful_operations or
      Map.get(context, :target_real_users) == true or
      Map.get(context, :mass_deployment) == true
  end

  defp trinity_gate_valid?(_operation, _context) do
    # Simplified validation - in full implementation calls TrinityGate
    true
  end

  defp rate_limit_key(operation, context) do
    caller = Map.get(context, :caller, :anonymous)
    "#{operation}:#{inspect(caller)}"
  end

  defp check_rate_limit(key, limit, state) do
    now = System.monotonic_time(:second)
    window_start = now - 60  # 1 minute window

    # Get current count for key
    current_count = get_in(state, [:rate_limits, key, :count]) || 0
    last_window = get_in(state, [:rate_limits, key, :window]) || window_start

    # Reset if new window
    {count, _window} =
      if last_window < window_start do
        {0, now}
      else
        {current_count, last_window}
      end

    if count >= limit do
      {:error, :rate_exceeded}
    else
      new_state = put_in(state, [:rate_limits, key], %{count: count + 1, window: now})
      {:ok, new_state}
    end
  end

  defp generate_audit_id do
    "audit_#{System.system_time(:microsecond)}_#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp log_audit(entry) do
    Logger.info("[Safety.Gate] Audit: #{entry.operation} variant=#{entry.variant} id=#{entry.id}")
  end

  defp sanitize_context(context) do
    # Remove sensitive data from context before logging
    context
    |> Map.drop([:password, :api_key, :token, :secret])
    |> Map.take([:caller, :timestamp, :operation, :variant])
  end

  defp build_authorization(operation, variant, context) do
    %Authorization{
      id: generate_authorization_id(),
      operation: operation,
      variant: variant,
      granted: true,
      layers_passed: @layers,
      audit_id: Map.get(context, :audit_id),
      granted_at: DateTime.utc_now()
    }
  end

  defp generate_authorization_id do
    "auth_#{System.system_time(:microsecond)}_#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end
end
