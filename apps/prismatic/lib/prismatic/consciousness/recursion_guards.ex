defmodule Prismatic.Consciousness.RecursionGuards do
  @moduledoc """
  PROTOCOL 4: RECURSION GUARDS - Validation Infinite Loop Circuit Breakers

  Implements circuit breakers and loop detection for validation chains to prevent
  infinite validation-of-validation cycles in the tri-modal validation system.

  This protocol prevents the Prolog/Lean4/Nabla validation agents from
  recursively validating each other's validation results indefinitely.

  ## Protection Mechanisms

  - **Validation Chain Tracking**: Monitor validation request dependencies
  - **Circular Dependency Detection**: Identify and break validation cycles
  - **Max Chain Length Enforcement**: Limit validation chain depth (10 steps)
  - **Validation Loop Circuit Breakers**: Auto-break detected infinite loops
  - **Validation Memoization**: Cache validation results to prevent redundant work

  ## Tactical Deployment

      # Enable recursion guards
      RecursionGuards.enable()

      # Check if validation would create cycle
      RecursionGuards.check_validation_chain(request_id, parent_request_id)

      # Monitor validation chains
      RecursionGuards.monitor_validation_chains()
  """

  use GenServer
  require Logger

  @max_validation_chain_length 10
  # 30 seconds
  @validation_timeout 30_000
  # 5 minutes
  @cache_ttl 300_000
  # Break after 5 detected loops
  @circuit_breaker_threshold 5

  defmodule State do
    @moduledoc false
    defstruct [
      :enabled,
      :validation_chains,
      :validation_cache,
      :circular_dependencies,
      :circuit_breakers,
      :loop_detections,
      :chain_violations
    ]
  end

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec enable() :: term()
  def enable do
    GenServer.call(__MODULE__, :enable, 30_000)
  end

  @spec disable() :: term()
  def disable do
    GenServer.call(__MODULE__, :disable, 30_000)
  end

  @doc """
  Check if a validation request would create a circular dependency.

  Returns:
  - {:ok, :allowed} - Validation chain is safe
  - {:error, :circular_dependency} - Would create validation cycle
  - {:error, :chain_length_exceeded} - Validation chain too long
  - {:error, :circuit_breaker_active} - Circuit breaker preventing validation
  - {:ok, :cached, result} - Cached validation result available
  """
  @spec check_validation_chain(term(), term(), term()) :: term()
  def check_validation_chain(request_id, parent_request_id, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:check_validation_chain, request_id, parent_request_id, opts},
      30_000
    )
  end

  @doc """
  Track a validation request in the chain.
  """
  @spec track_validation_request(term(), term(), term()) :: term()
  def track_validation_request(request_id, parent_request_id, validator_type) do
    GenServer.cast(
      __MODULE__,
      {:track_validation_request, request_id, parent_request_id, validator_type}
    )
  end

  @doc """
  Cache a validation result.
  """
  @spec cache_validation_result(term(), term()) :: term()
  def cache_validation_result(request_id, result) do
    GenServer.cast(__MODULE__, {:cache_validation_result, request_id, result})
  end

  @doc """
  Get cached validation result if available.
  """
  @spec get_cached_result(term()) :: {:ok, term()} | {:error, term()}
  def get_cached_result(request_id) do
    GenServer.call(__MODULE__, {:get_cached_result, request_id}, 30_000)
  end

  @doc """
  Monitor validation chains for loops and violations.
  """
  @spec monitor_validation_chains() :: term()
  def monitor_validation_chains do
    GenServer.call(__MODULE__, :monitor_validation_chains, 30_000)
  end

  @doc """
  Get recursion guard statistics.
  """
  @spec stats() :: term()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Clear validation chain (for chain completion/timeout).
  """
  @spec clear_chain(term()) :: term()
  def clear_chain(request_id) do
    GenServer.cast(__MODULE__, {:clear_chain, request_id})
  end

  @doc """
  Emergency break all validation chains.
  """
  @spec emergency_break_all() :: term()
  def emergency_break_all do
    GenServer.call(__MODULE__, :emergency_break_all, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("[RecursionGuards] Initializing validation loop circuit breakers")

    state = %State{
      enabled: true,
      validation_chains: %{},
      validation_cache: %{},
      circular_dependencies: [],
      circuit_breakers: %{},
      loop_detections: 0,
      chain_violations: 0
    }

    # Schedule periodic cache cleanup
    schedule_cache_cleanup()

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:enable, _from, state) do
    Logger.info("[RecursionGuards] Protection ENABLED")
    {:reply, :ok, %{state | enabled: true}}
  end

  @impl true
  def handle_call(:disable, _from, state) do
    Logger.warning("[RecursionGuards] Protection DISABLED - infinite validation loops may occur")
    {:reply, :ok, %{state | enabled: false}}
  end

  @impl true
  def handle_call({:check_validation_chain, request_id, parent_request_id, _opts}, _from, state) do
    if state.enabled do
      # Check if result is cached
      case get_from_cache(state, request_id) do
        {:ok, cached_result} ->
          Logger.debug("[RecursionGuards] Using cached validation result: #{request_id}")
          {:reply, {:ok, :cached, cached_result}, state}

        :miss ->
          cond do
            # Check if circuit breaker is active
            circuit_breaker_active?(state, request_id) ->
              Logger.warning("[RecursionGuards] Circuit breaker active for: #{request_id}")
              {:reply, {:error, :circuit_breaker_active}, state}

            # Check for circular dependency
            circular_dependency?(state, request_id, parent_request_id) ->
              Logger.error(
                "[RecursionGuards] Circular dependency detected: #{request_id} -> #{parent_request_id}"
              )

              new_state = record_circular_dependency(state, request_id, parent_request_id)
              {:reply, {:error, :circular_dependency}, new_state}

            # Check chain length
            chain_length_exceeded?(state, parent_request_id) ->
              Logger.warning("[RecursionGuards] Chain length exceeded for: #{request_id}")
              new_state = %{state | chain_violations: state.chain_violations + 1}
              {:reply, {:error, :chain_length_exceeded}, new_state}

            # Validation is safe
            true ->
              {:reply, {:ok, :allowed}, state}
          end
      end
    else
      {:reply, {:ok, :allowed}, state}
    end
  end

  @impl true
  def handle_call({:get_cached_result, request_id}, _from, state) do
    result =
      case get_from_cache(state, request_id) do
        {:ok, cached} -> {:ok, cached}
        :miss -> {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:monitor_validation_chains, _from, state) do
    active_chains =
      state.validation_chains
      |> Enum.map(fn {request_id, chain_data} ->
        {request_id,
         %{
           length: chain_length(chain_data),
           validator_types: chain_data.validators,
           age_ms: System.monotonic_time(:millisecond) - chain_data.started_at
         }}
      end)
      |> Enum.filter(fn {_id, data} -> data.age_ms < @validation_timeout end)

    max_chain_length =
      if length(active_chains) > 0 do
        active_chains
        |> Enum.map(fn {_id, data} -> data.length end)
        |> Enum.max()
      else
        0
      end

    result = %{
      active_chains: length(active_chains),
      max_chain_length: max_chain_length,
      max_allowed_length: @max_validation_chain_length,
      loop_detections: state.loop_detections,
      chain_violations: state.chain_violations,
      cached_results: map_size(state.validation_cache),
      active_circuit_breakers: count_active_circuit_breakers(state),
      circular_dependencies_detected: length(state.circular_dependencies)
    }

    {:reply, result, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      enabled: state.enabled,
      active_validation_chains: map_size(state.validation_chains),
      cached_results: map_size(state.validation_cache),
      loop_detections: state.loop_detections,
      chain_violations: state.chain_violations,
      circular_dependencies: length(state.circular_dependencies),
      active_circuit_breakers: count_active_circuit_breakers(state),
      max_chain_length: @max_validation_chain_length,
      cache_ttl_seconds: div(@cache_ttl, 1000)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:emergency_break_all, _from, state) do
    Logger.warning("[RecursionGuards] EMERGENCY BREAK - terminating all validation chains")

    # Clear all active chains
    new_state = %{state | validation_chains: %{}, circuit_breakers: %{}}

    {:reply, :ok, new_state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast(
        {:track_validation_request, request_id, parent_request_id, validator_type},
        state
      ) do
    now = System.monotonic_time(:millisecond)

    chain_data =
      if parent_request_id do
        # Continue existing chain
        parent_chain =
          Map.get(state.validation_chains, parent_request_id, %{
            chain: [],
            validators: [],
            started_at: now
          })

        %{
          chain: [parent_request_id | parent_chain.chain],
          validators: [validator_type | parent_chain.validators],
          started_at: parent_chain.started_at
        }
      else
        # Start new chain
        %{
          chain: [],
          validators: [validator_type],
          started_at: now
        }
      end

    new_chains = Map.put(state.validation_chains, request_id, chain_data)

    {:noreply, %{state | validation_chains: new_chains}}
  end

  @impl true
  def handle_cast({:cache_validation_result, request_id, result}, state) do
    now = System.monotonic_time(:millisecond)

    cache_entry = %{
      result: result,
      cached_at: now,
      expires_at: now + @cache_ttl
    }

    new_cache = Map.put(state.validation_cache, request_id, cache_entry)

    {:noreply, %{state | validation_cache: new_cache}}
  end

  @impl true
  def handle_cast({:clear_chain, request_id}, state) do
    new_chains = Map.delete(state.validation_chains, request_id)
    {:noreply, %{state | validation_chains: new_chains}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:cleanup_cache, state) do
    now = System.monotonic_time(:millisecond)

    # Remove expired cache entries
    new_cache =
      state.validation_cache
      |> Enum.filter(fn {_id, entry} -> entry.expires_at > now end)
      |> Map.new()

    # Remove stale validation chains (older than timeout)
    new_chains =
      state.validation_chains
      |> Enum.filter(fn {_id, chain_data} ->
        now - chain_data.started_at < @validation_timeout
      end)
      |> Map.new()

    # Remove old circuit breakers
    new_breakers =
      state.circuit_breakers
      |> Enum.filter(fn {_id, timestamp} ->
        now - timestamp < @validation_timeout
      end)
      |> Map.new()

    new_state = %{
      state
      | validation_cache: new_cache,
        validation_chains: new_chains,
        circuit_breakers: new_breakers
    }

    schedule_cache_cleanup()
    {:noreply, new_state}
  end

  ## Private Functions

  defp schedule_cache_cleanup do
    # Clean up every minute
    Process.send_after(self(), :cleanup_cache, 60_000)
  end

  defp circular_dependency?(state, request_id, parent_request_id) do
    if parent_request_id == nil do
      false
    else
      # Check if request_id appears in parent's chain
      case Map.get(state.validation_chains, parent_request_id) do
        nil -> false
        chain_data -> request_id in chain_data.chain
      end
    end
  end

  defp chain_length_exceeded?(state, parent_request_id) do
    if parent_request_id == nil do
      false
    else
      case Map.get(state.validation_chains, parent_request_id) do
        nil -> false
        chain_data -> chain_length(chain_data) >= @max_validation_chain_length
      end
    end
  end

  defp chain_length(chain_data) do
    length(chain_data.chain) + 1
  end

  defp circuit_breaker_active?(state, request_id) do
    case Map.get(state.circuit_breakers, request_id) do
      nil ->
        false

      timestamp ->
        now = System.monotonic_time(:millisecond)
        now - timestamp < @validation_timeout
    end
  end

  defp record_circular_dependency(state, request_id, parent_request_id) do
    dependency = %{
      request_id: request_id,
      parent_request_id: parent_request_id,
      detected_at: System.monotonic_time(:millisecond)
    }

    new_circular_deps = [dependency | state.circular_dependencies] |> Enum.take(100)
    new_loop_detections = state.loop_detections + 1

    # Activate circuit breaker if too many loops detected
    new_circuit_breakers =
      if new_loop_detections >= @circuit_breaker_threshold do
        Logger.error("[RecursionGuards] Circuit breaker activated for: #{request_id}")
        Map.put(state.circuit_breakers, request_id, System.monotonic_time(:millisecond))
      else
        state.circuit_breakers
      end

    %{
      state
      | circular_dependencies: new_circular_deps,
        loop_detections: new_loop_detections,
        circuit_breakers: new_circuit_breakers
    }
  end

  defp get_from_cache(state, request_id) do
    case Map.get(state.validation_cache, request_id) do
      nil ->
        :miss

      entry ->
        now = System.monotonic_time(:millisecond)

        if entry.expires_at > now do
          {:ok, entry.result}
        else
          :miss
        end
    end
  end

  defp count_active_circuit_breakers(state) do
    now = System.monotonic_time(:millisecond)

    state.circuit_breakers
    |> Enum.count(fn {_id, timestamp} ->
      now - timestamp < @validation_timeout
    end)
  end
end
