defmodule Prismatic.LLM.Bridges.ChatGPT.CircuitBreaker do
  @moduledoc """
  Advanced per-model circuit breaker for ChatGPT API operations.

  Provides granular circuit breaker functionality with per-model tracking,
  adaptive thresholds, and intelligent fallback management.

  ## Features

  - **Per-Model Circuits**: Independent circuit state for each model
  - **Adaptive Thresholds**: Thresholds adjust based on historical performance
  - **Graceful Degradation**: Automatic fallback to cheaper/faster models
  - **Health-Based Recovery**: Smart recovery based on health probes
  - **Telemetry Integration**: Real-time circuit state monitoring

  ## Circuit States

  - `:closed` - Normal operation, all requests allowed
  - `:open` - Circuit tripped, requests blocked, waiting for timeout
  - `:half_open` - Testing recovery, limited requests allowed

  ## Usage

      # Check if model is available
      case CircuitBreaker.allow_request?("gpt-4o") do
        {:ok, :proceed} ->
          # Execute request
          result = execute_request()
          CircuitBreaker.record_result("gpt-4o", result)

        {:error, :circuit_open, fallback} ->
          # Use fallback model
          execute_request(fallback)
      end

  ## Configuration

      config :prismatic, Prismatic.LLM.Bridges.ChatGPT.CircuitBreaker,
        failure_threshold: 5,
        success_threshold: 3,
        timeout_ms: 60_000,
        half_open_max_requests: 3,
        adaptive_enabled: true,
        fallback_chain: ["gpt-4o", "gpt-4o-mini", "gpt-3.5-turbo"]
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:circuit_breaker_state_bounded,
    level: :L1,
    description: "Circuit breaker state transitions are bounded to :closed, :open, :half_open",
    verification: :test
  )

  invariant(:failure_count_non_negative,
    level: :L1,
    description: "Failure count is always non-negative",
    verification: :test
  )

  require Logger

  @ets_table :chatgpt_circuit_breaker

  # Default configuration
  @default_failure_threshold 5
  @default_success_threshold 3
  @default_timeout_ms 60_000
  @default_half_open_max_requests 3
  @default_max_backoff_ms :timer.minutes(5)
  @default_fallback_chain ["gpt-4o", "gpt-4o-mini", "gpt-3.5-turbo"]

  @type model :: String.t()
  @type circuit_state :: :closed | :open | :half_open

  @type circuit :: %{
          model: model(),
          state: circuit_state(),
          failure_count: non_neg_integer(),
          success_count: non_neg_integer(),
          last_failure_time: DateTime.t() | nil,
          next_attempt_time: DateTime.t() | nil,
          half_open_requests: non_neg_integer(),
          total_requests: non_neg_integer(),
          total_failures: non_neg_integer(),
          adaptive_threshold: non_neg_integer(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type allow_result ::
          {:ok, :proceed}
          | {:ok, :half_open_probe}
          | {:error, :circuit_open, model() | nil}

  defstruct [
    :ets_table,
    :config,
    :cleanup_timer
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the CircuitBreaker GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Checks if a request to the given model is allowed.

  ## Parameters

  - `model` - The model to check (e.g., "gpt-4o")

  ## Returns

  - `{:ok, :proceed}` - Request allowed, circuit is closed
  - `{:ok, :half_open_probe}` - Request allowed as a probe, circuit is half-open
  - `{:error, :circuit_open, fallback_model}` - Circuit is open, use fallback

  ## Examples

      case CircuitBreaker.allow_request?("gpt-4o") do
        {:ok, :proceed} -> execute_request("gpt-4o")
        {:ok, :half_open_probe} -> execute_probe_request("gpt-4o")
        {:error, :circuit_open, "gpt-4o-mini"} -> execute_request("gpt-4o-mini")
      end
  """
  @spec allow_request?(model()) :: allow_result()
  def allow_request?(model) do
    GenServer.call(__MODULE__, {:allow_request, model}, 15_000)
  end

  @doc """
  Records the result of a request.

  Updates circuit state based on success or failure.

  ## Parameters

  - `model` - The model that was used
  - `result` - Either `{:ok, _}` or `{:error, reason}`

  ## Examples

      # After successful request
      CircuitBreaker.record_result("gpt-4o", {:ok, response})

      # After failed request
      CircuitBreaker.record_result("gpt-4o", {:error, :timeout})
  """
  @spec record_result(model(), {:ok, term()} | {:error, term()}) :: :ok
  def record_result(model, result) do
    GenServer.cast(__MODULE__, {:record_result, model, result})
  end

  @doc """
  Records a successful request.

  Shorthand for `record_result(model, {:ok, nil})`.
  """
  @spec record_success(model()) :: :ok
  def record_success(model) do
    record_result(model, {:ok, nil})
  end

  @doc """
  Records a failed request.

  ## Parameters

  - `model` - The model that failed
  - `reason` - The failure reason

  ## Examples

      CircuitBreaker.record_failure("gpt-4o", :rate_limit)
      CircuitBreaker.record_failure("gpt-4o", :timeout)
  """
  @spec record_failure(model(), term()) :: :ok
  def record_failure(model, reason \\ :unknown) do
    record_result(model, {:error, reason})
  end

  @doc """
  Gets the current state of a circuit.

  ## Returns

  - `{:ok, circuit}` - Circuit state
  - `{:error, :not_found}` - Model has no circuit (never used)

  ## Examples

      {:ok, circuit} = CircuitBreaker.get_circuit("gpt-4o")
      IO.inspect(circuit.state)  # => :closed
  """
  @spec get_circuit(model()) :: {:ok, circuit()} | {:error, :not_found}
  def get_circuit(model) do
    GenServer.call(__MODULE__, {:get_circuit, model}, 15_000)
  end

  @doc """
  Gets all circuit states.

  ## Returns

  Map of model to circuit state.

  ## Examples

      circuits = CircuitBreaker.get_all_circuits()
      Enum.each(circuits, fn {model, circuit} ->
        IO.puts("\#{model}: \#{circuit.state}")
      end)
  """
  @spec get_all_circuits() :: %{model() => circuit()}
  def get_all_circuits do
    GenServer.call(__MODULE__, :get_all_circuits, 15_000)
  end

  @doc """
  Manually resets a circuit to closed state.

  Used for administrative recovery.

  ## Examples

      :ok = CircuitBreaker.reset_circuit("gpt-4o")
  """
  @spec reset_circuit(model()) :: :ok
  def reset_circuit(model) do
    GenServer.call(__MODULE__, {:reset_circuit, model}, 15_000)
  end

  @doc """
  Gets the recommended fallback model when primary is unavailable.

  ## Parameters

  - `failed_model` - The model that is unavailable

  ## Returns

  - `{:ok, fallback_model}` - Available fallback model
  - `{:error, :no_fallback}` - All models in chain are unavailable

  ## Examples

      {:ok, fallback} = CircuitBreaker.get_fallback("gpt-4o")
      # => {:ok, "gpt-4o-mini"}
  """
  @spec get_fallback(model()) :: {:ok, model()} | {:error, :no_fallback}
  def get_fallback(failed_model) do
    GenServer.call(__MODULE__, {:get_fallback, failed_model}, 15_000)
  end

  @doc """
  Gets circuit health summary.

  ## Returns

  Summary with:
  - `:healthy_count` - Number of closed circuits
  - `:unhealthy_count` - Number of open circuits
  - `:recovering_count` - Number of half-open circuits
  - `:by_model` - State per model
  """
  @spec health_summary() :: map()
  def health_summary do
    GenServer.call(__MODULE__, :health_summary, 15_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    ets_table = Keyword.get(opts, :ets_table, @ets_table)

    :ets.new(ets_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    config = load_config(opts)

    # Schedule cleanup
    cleanup_timer = Process.send_after(self(), :cleanup, :timer.minutes(10))

    Logger.info("[ChatGPT.CircuitBreaker] Started with config: #{inspect(config)}")

    {:ok,
     %__MODULE__{
       ets_table: ets_table,
       config: config,
       cleanup_timer: cleanup_timer
     }}
  end

  @impl true
  def handle_call({:allow_request, model}, _from, state) do
    circuit = get_or_create_circuit(state.ets_table, model)
    now = DateTime.utc_now()

    result =
      case circuit.state do
        :closed ->
          {:ok, :proceed}

        :half_open ->
          if circuit.half_open_requests < state.config.half_open_max_requests do
            # Allow probe request
            updated = %{circuit | half_open_requests: circuit.half_open_requests + 1}
            save_circuit(state.ets_table, model, updated)
            {:ok, :half_open_probe}
          else
            # Too many half-open requests, find fallback
            fallback = find_fallback(state.ets_table, model, state.config.fallback_chain)
            {:error, :circuit_open, fallback}
          end

        :open ->
          # Check if timeout has elapsed
          if should_transition_to_half_open?(circuit, now) do
            # Transition to half-open
            updated = %{
              circuit
              | state: :half_open,
                half_open_requests: 1,
                updated_at: now
            }

            save_circuit(state.ets_table, model, updated)
            emit_state_change_telemetry(model, :open, :half_open)
            {:ok, :half_open_probe}
          else
            # Still in timeout, use fallback
            fallback = find_fallback(state.ets_table, model, state.config.fallback_chain)
            {:error, :circuit_open, fallback}
          end
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_circuit, model}, _from, state) do
    case :ets.lookup(state.ets_table, model) do
      [{^model, circuit}] -> {:reply, {:ok, circuit}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:get_all_circuits, _from, state) do
    circuits =
      :ets.tab2list(state.ets_table)
      |> Map.new()

    {:reply, circuits, state}
  end

  @impl true
  def handle_call({:reset_circuit, model}, _from, state) do
    circuit = create_circuit(model)
    save_circuit(state.ets_table, model, circuit)
    emit_state_change_telemetry(model, :reset, :closed)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_fallback, failed_model}, _from, state) do
    fallback = find_fallback(state.ets_table, failed_model, state.config.fallback_chain)
    result = if fallback, do: {:ok, fallback}, else: {:error, :no_fallback}
    {:reply, result, state}
  end

  @impl true
  def handle_call(:health_summary, _from, state) do
    circuits = :ets.tab2list(state.ets_table)

    summary =
      Enum.reduce(circuits, %{healthy: 0, unhealthy: 0, recovering: 0, by_model: %{}}, fn {model,
                                                                                           circuit},
                                                                                          acc ->
        {healthy, unhealthy, recovering} =
          case circuit.state do
            :closed -> {acc.healthy + 1, acc.unhealthy, acc.recovering}
            :open -> {acc.healthy, acc.unhealthy + 1, acc.recovering}
            :half_open -> {acc.healthy, acc.unhealthy, acc.recovering + 1}
          end

        by_model = Map.put(acc.by_model, model, circuit.state)

        %{
          acc
          | healthy: healthy,
            unhealthy: unhealthy,
            recovering: recovering,
            by_model: by_model
        }
      end)

    {:reply, summary, state}
  end

  @impl true
  def handle_cast({:record_result, model, result}, state) do
    circuit = get_or_create_circuit(state.ets_table, model)
    now = DateTime.utc_now()

    updated_circuit =
      case {result, circuit.state} do
        # Success in closed state - no change
        {{:ok, _}, :closed} ->
          %{circuit | updated_at: now, total_requests: circuit.total_requests + 1}

        # Success in half-open state - count towards recovery
        {{:ok, _}, :half_open} ->
          new_success_count = circuit.success_count + 1

          if new_success_count >= state.config.success_threshold do
            # Transition to closed
            Logger.info("[CircuitBreaker] #{model} recovered, transitioning to :closed")
            emit_state_change_telemetry(model, :half_open, :closed)

            %{
              circuit
              | state: :closed,
                success_count: 0,
                failure_count: 0,
                half_open_requests: 0,
                updated_at: now,
                total_requests: circuit.total_requests + 1
            }
          else
            %{
              circuit
              | success_count: new_success_count,
                updated_at: now,
                total_requests: circuit.total_requests + 1
            }
          end

        # Success in open state - shouldn't happen, but treat as recovery start
        {{:ok, _}, :open} ->
          %{
            circuit
            | state: :half_open,
              success_count: 1,
              half_open_requests: 0,
              updated_at: now,
              total_requests: circuit.total_requests + 1
          }

        # Failure in any state
        {{:error, reason}, _} ->
          handle_failure(circuit, reason, now, state.config)
      end

    save_circuit(state.ets_table, model, updated_circuit)

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    if state.cleanup_timer, do: Process.cancel_timer(state.cleanup_timer)

    # Remove circuits that have been closed and idle for > 1 hour
    cutoff = DateTime.add(DateTime.utc_now(), -3600, :second)

    :ets.tab2list(state.ets_table)
    |> Enum.each(fn {model, circuit} ->
      if circuit.state == :closed and DateTime.compare(circuit.updated_at, cutoff) == :lt do
        :ets.delete(state.ets_table, model)
      end
    end)

    cleanup_timer = Process.send_after(self(), :cleanup, :timer.minutes(10))

    {:noreply, %{state | cleanup_timer: cleanup_timer}}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp load_config(opts) do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    %{
      failure_threshold:
        Keyword.get(opts, :failure_threshold) ||
          Keyword.get(app_config, :failure_threshold, @default_failure_threshold),
      success_threshold:
        Keyword.get(opts, :success_threshold) ||
          Keyword.get(app_config, :success_threshold, @default_success_threshold),
      timeout_ms:
        Keyword.get(opts, :timeout_ms) ||
          Keyword.get(app_config, :timeout_ms, @default_timeout_ms),
      half_open_max_requests:
        Keyword.get(opts, :half_open_max_requests) ||
          Keyword.get(app_config, :half_open_max_requests, @default_half_open_max_requests),
      max_backoff_ms:
        Keyword.get(opts, :max_backoff_ms) ||
          Keyword.get(app_config, :max_backoff_ms, @default_max_backoff_ms),
      fallback_chain:
        Keyword.get(opts, :fallback_chain) ||
          Keyword.get(app_config, :fallback_chain, @default_fallback_chain),
      adaptive_enabled:
        Keyword.get(opts, :adaptive_enabled) ||
          Keyword.get(app_config, :adaptive_enabled, true)
    }
  end

  defp create_circuit(model) do
    now = DateTime.utc_now()

    %{
      model: model,
      state: :closed,
      failure_count: 0,
      success_count: 0,
      last_failure_time: nil,
      next_attempt_time: nil,
      half_open_requests: 0,
      total_requests: 0,
      total_failures: 0,
      adaptive_threshold: @default_failure_threshold,
      created_at: now,
      updated_at: now
    }
  end

  defp get_or_create_circuit(ets_table, model) do
    case :ets.lookup(ets_table, model) do
      [{^model, circuit}] -> circuit
      [] -> create_circuit(model)
    end
  end

  defp save_circuit(ets_table, model, circuit) do
    :ets.insert(ets_table, {model, circuit})
  end

  defp handle_failure(circuit, reason, now, config) do
    new_failure_count = circuit.failure_count + 1
    new_total_failures = circuit.total_failures + 1

    # Calculate adaptive threshold based on historical success rate
    threshold =
      if config.adaptive_enabled do
        calculate_adaptive_threshold(circuit, config)
      else
        config.failure_threshold
      end

    if new_failure_count >= threshold do
      # Transition to open
      backoff = calculate_backoff(new_failure_count, config)
      next_attempt = DateTime.add(now, backoff, :millisecond)

      Logger.warning(
        "[CircuitBreaker] #{circuit.model} tripped - reason: #{inspect(reason)}, failures: #{new_failure_count}, backoff: #{backoff}ms"
      )

      emit_state_change_telemetry(circuit.model, circuit.state, :open)

      %{
        circuit
        | state: :open,
          failure_count: new_failure_count,
          success_count: 0,
          last_failure_time: now,
          next_attempt_time: next_attempt,
          half_open_requests: 0,
          total_requests: circuit.total_requests + 1,
          total_failures: new_total_failures,
          adaptive_threshold: threshold,
          updated_at: now
      }
    else
      # Increment failure count but stay in current state
      # Reset to open if in half-open
      new_state = if circuit.state == :half_open, do: :open, else: circuit.state

      if circuit.state == :half_open and new_state == :open do
        backoff = calculate_backoff(new_failure_count, config)
        next_attempt = DateTime.add(now, backoff, :millisecond)

        Logger.warning(
          "[CircuitBreaker] #{circuit.model} half-open probe failed, returning to :open"
        )

        emit_state_change_telemetry(circuit.model, :half_open, :open)

        %{
          circuit
          | state: :open,
            failure_count: new_failure_count,
            success_count: 0,
            last_failure_time: now,
            next_attempt_time: next_attempt,
            half_open_requests: 0,
            total_requests: circuit.total_requests + 1,
            total_failures: new_total_failures,
            updated_at: now
        }
      else
        %{
          circuit
          | state: new_state,
            failure_count: new_failure_count,
            last_failure_time: now,
            total_requests: circuit.total_requests + 1,
            total_failures: new_total_failures,
            updated_at: now
        }
      end
    end
  end

  defp should_transition_to_half_open?(circuit, now) do
    case circuit.next_attempt_time do
      nil -> true
      next_time -> DateTime.compare(now, next_time) != :lt
    end
  end

  defp calculate_backoff(failure_count, config) do
    # Exponential backoff with jitter: 2^n * 1000ms, capped at max_backoff
    base_backoff = :math.pow(2, min(failure_count, 10)) * 1000
    capped_backoff = min(round(base_backoff), config.max_backoff_ms)

    # Add 25% jitter
    jitter = :rand.uniform(div(capped_backoff, 4))
    capped_backoff + jitter
  end

  defp calculate_adaptive_threshold(circuit, config) do
    if circuit.total_requests > 100 do
      # Calculate failure rate
      failure_rate = circuit.total_failures / circuit.total_requests

      cond do
        # High failure rate - lower threshold
        failure_rate > 0.2 -> max(config.failure_threshold - 2, 2)
        # Medium failure rate - keep default
        failure_rate > 0.1 -> config.failure_threshold
        # Low failure rate - higher threshold (more tolerant)
        failure_rate > 0.05 -> config.failure_threshold + 1
        # Very low failure rate - most tolerant
        true -> config.failure_threshold + 2
      end
    else
      config.failure_threshold
    end
  end

  defp find_fallback(ets_table, failed_model, fallback_chain) do
    # Find next available model in the chain
    remaining_chain =
      Enum.drop_while(fallback_chain, fn m -> m == failed_model end)
      |> Enum.drop(1)

    Enum.find(remaining_chain, fn model ->
      case :ets.lookup(ets_table, model) do
        [{^model, circuit}] -> circuit.state == :closed
        [] -> true
      end
    end)
  end

  defp emit_state_change_telemetry(model, from_state, to_state) do
    :telemetry.execute(
      [:prismatic, :llm, :chatgpt, :circuit_breaker, :state_change],
      %{timestamp: System.system_time(:millisecond)},
      %{
        model: model,
        from_state: from_state,
        to_state: to_state
      }
    )
  end
end
