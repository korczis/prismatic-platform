defmodule Prismatic.IR.BEAM.TelemetryAdapter do
  @moduledoc """
  Telemetry adapter for integrating BEAM capability data with PVM telemetry.

  Bridges BEAM introspection capabilities with the existing PVM telemetry infrastructure,
  enabling real-time performance tracking and cost model updates based on actual execution data.

  ## Integration Points

  - `Prismatic.PVM.Telemetry` - Receives aggregated metrics
  - `Darwinization.Telemetry` - Provides fitness data for capabilities
  - `Prismatic.Runtime.Telemetry` - System-level performance data

  ## Usage

      # Start the adapter
      {:ok, pid} = TelemetryAdapter.start_link()

      # Adapter automatically subscribes to relevant telemetry events
      # and updates capability cost profiles based on real execution data

  ## Telemetry Events

  ### Consumed Events:
  - `[:prismatic, :pvm, :telemetry, :pipeline_complete]` - PVM execution metrics
  - `[:darwinization, :outcome, :recorded]` - Fitness outcomes
  - `[:prismatic, :runtime, :performance]` - Runtime performance data

  ### Emitted Events:
  - `[:prismatic, :ir, :beam, :capability, :updated]` - Capability cost updated
  - `[:prismatic, :ir, :beam, :telemetry, :adapter, :metrics]` - Adapter metrics

  ## Cost Model Updates

  The adapter uses real telemetry data to update capability cost profiles:
  - Latency estimates from PVM pipeline completion times
  - Memory usage from runtime performance metrics
  - Success/error rates from Darwinization fitness data
  """

  use GenServer

  alias Prismatic.IR.BEAM.{Registry, CostProfile}

  require Logger

  @typedoc """
  Adapter state.
  """
  @type state :: %{
    telemetry_handlers: [tuple()],
    metrics_buffer: map(),
    update_interval_ms: pos_integer(),
    last_update: DateTime.t(),
    enabled: boolean()
  }

  @telemetry_events [
    # PVM telemetry events
    [:prismatic, :pvm, :telemetry, :pipeline_complete],
    [:prismatic, :pvm, :telemetry, :trace_stop],
    [:prismatic, :pvm, :telemetry, :memory_snapshot],

    # Darwinization telemetry events
    [:darwinization, :outcome, :recorded],
    [:darwinization, :fitness, :updated],

    # Runtime telemetry events
    [:prismatic, :runtime, :performance],
    [:prismatic, :runtime, :coordinator, :heartbeat],

    # Storage telemetry events
    [:prismatic_storage, :operation, :stop],
    [:prismatic_storage, :migration, :stop]
  ]

  @default_update_interval_ms 30_000  # 30 seconds

  # Public API

  @doc """
  Starts the telemetry adapter GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Prismatic.IR.BEAM.TelemetryAdapter.start_link(arg_1)
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.start_link(arg_2)
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets current adapter metrics.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics)
  end

  @doc """
  Forces an immediate update of capability cost profiles.
  """
  @spec force_update() :: :ok
  def force_update do
    GenServer.call(__MODULE__, :force_update)
  end

  @doc """
  Enables or disables the telemetry adapter.
  """
  @spec set_enabled(boolean()) :: :ok
  @doc """
  Sets enabled given enabled.

    iex> Prismatic.IR.BEAM.TelemetryAdapter.set_enabled(arg_1)
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.set_enabled(arg_2)
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.set_enabled(arg_3)
    result
  """
  def set_enabled(enabled) when is_boolean(enabled) do
    GenServer.call(__MODULE__, {:set_enabled, enabled})
  end

  @doc """
  Gets adapter status and statistics.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  # GenServer Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> Prismatic.IR.BEAM.TelemetryAdapter.init([])
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.init([])
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.init([])
    result
  """
  def init(opts) do
    update_interval_ms = Keyword.get(opts, :update_interval_ms, @default_update_interval_ms)
    enabled = Keyword.get(opts, :enabled, true)

    # Attach telemetry handlers
    handler_id = "beam_telemetry_adapter_#{System.unique_integer()}"

    telemetry_handlers = if enabled do
      attach_telemetry_handlers(handler_id)
    else
      []
    end

    # Schedule periodic updates
    if enabled and update_interval_ms > 0 do
      Process.send_after(self(), :update_capabilities, update_interval_ms)
    end

    state = %{
      telemetry_handlers: telemetry_handlers,
      metrics_buffer: %{},
      update_interval_ms: update_interval_ms,
      last_update: DateTime.utc_now(),
      enabled: enabled,
      handler_id: handler_id
    }

    Logger.info("BEAM telemetry adapter started (enabled: #{enabled})")

    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from.

    iex> Prismatic.IR.BEAM.TelemetryAdapter.handle_call(:value, arg_1, match_1)
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.handle_call(:value, arg_2, match_2)
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.handle_call(:value, arg_3, match_3)
    result
  """
  def handle_call(:get_metrics, _from, %{metrics_buffer: metrics} = state) do
    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:force_update, _from, state) do
    new_state = update_capability_costs(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:set_enabled, enabled}, _from, %{enabled: current_enabled, handler_id: handler_id} = state) do
    new_state = if enabled != current_enabled do
      if enabled do
        # Attach handlers and start updates
        handlers = attach_telemetry_handlers(handler_id)
        if state.update_interval_ms > 0 do
          Process.send_after(self(), :update_capabilities, state.update_interval_ms)
        end
        %{state | enabled: true, telemetry_handlers: handlers}
      else
        # Detach handlers
        detach_telemetry_handlers(state.telemetry_handlers)
        %{state | enabled: false, telemetry_handlers: []}
      end
    else
      state
    end

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      enabled: state.enabled,
      last_update: state.last_update,
      metrics_count: map_size(state.metrics_buffer),
      handlers_attached: length(state.telemetry_handlers),
      update_interval_ms: state.update_interval_ms
    }

    {:reply, status, state}
  end

  @impl true
  def handle_info(:update_capabilities, %{enabled: true, update_interval_ms: interval} = state) do
    new_state = update_capability_costs(state)

    # Schedule next update
    if interval > 0 do
      Process.send_after(self(), :update_capabilities, interval)
    end

    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info.

    iex> Prismatic.IR.BEAM.TelemetryAdapter.handle_info(:value, match_1)
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.handle_info(:value, match_2)
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.handle_info(:value, match_3)
    result
  """
  def handle_info(:update_capabilities, %{enabled: false} = state) do
    # Skip update if disabled
    {:noreply, state}
  end

  @impl true
  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    new_state = process_telemetry_event(event_name, measurements, metadata, state)
    {:noreply, new_state}
  end

  @impl true
  @spec terminate(atom() | term(), map()) :: :ok
  @doc """
  Executes terminate.

    iex> Prismatic.IR.BEAM.TelemetryAdapter.terminate(arg_1, %{key: "value"})
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.terminate(arg_2, %{key: "value"})
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.terminate(arg_3, %{key: "value"})
    result
  """
  def terminate(_reason, %{telemetry_handlers: handlers}) do
    detach_telemetry_handlers(handlers)
    Logger.info("BEAM telemetry adapter terminated")
    :ok
  end

  # Private Functions

  defp attach_telemetry_handlers(handler_id) do
    Enum.map(@telemetry_events, fn event_name ->
      full_handler_id = "#{handler_id}_#{Enum.join(event_name, "_")}"

      :telemetry.attach(
        full_handler_id,
        event_name,
        &handle_telemetry_event/4,
        %{adapter_pid: self()}
      )

      {full_handler_id, event_name}
    end)
  rescue
    error ->
      Logger.warning("Failed to attach telemetry handler: #{inspect(error)}")
      []
  end

  defp detach_telemetry_handlers(handlers) do
    Enum.each(handlers, fn {handler_id, _event_name} ->
      try do
        :telemetry.detach(handler_id)
      rescue
        error ->
          Logger.warning("Failed to detach telemetry handler #{handler_id}: #{inspect(error)}")
      end
    end)
  end

  @doc false
  @spec handle_telemetry_event(String.t(), list(), list() | map(), map()) :: {:noreply, Phoenix.LiveView.Socket.t()}
  @doc """
  Handles telemetry event given event name and given measurements and given metadata and from the map.

    iex> Prismatic.IR.BEAM.TelemetryAdapter.handle_telemetry_event("name_1", arg_1, arg_1, %{key: "value"})
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.handle_telemetry_event("name_2", arg_2, arg_2, %{key: "value"})
    result

    iex> Prismatic.IR.BEAM.TelemetryAdapter.handle_telemetry_event("name_3", arg_3, arg_3, %{key: "value"})
    result
  """
  def handle_telemetry_event(event_name, measurements, metadata, %{adapter_pid: pid}) do
    send(pid, {:telemetry_event, event_name, measurements, metadata})
  end

  defp process_telemetry_event(event_name, measurements, metadata, state) do
    case event_name do
      [:prismatic, :pvm, :telemetry, :pipeline_complete] ->
        process_pvm_completion(measurements, metadata, state)

      [:darwinization, :outcome, :recorded] ->
        process_darwinization_outcome(measurements, metadata, state)

      [:prismatic, :runtime, :performance] ->
        process_runtime_performance(measurements, metadata, state)

      [:prismatic_storage, :operation, :stop] ->
        process_storage_operation(measurements, metadata, state)

      _ ->
        # Log unhandled events for debugging
        Logger.debug("Unhandled telemetry event: #{inspect(event_name)}")
        state
    end
  end

  defp process_pvm_completion(%{total_duration_ms: duration, step_count: steps}, metadata, state) do
    session_id = Map.get(metadata, :session_id)

    # Extract MFA information from metadata if available
    case extract_mfa_from_metadata(metadata) do
      {:ok, module, function, arity} ->
        key = {module, function, arity}

        metrics = Map.get(state.metrics_buffer, key, %{
          executions: [],
          total_calls: 0,
          avg_duration_ms: 0,
          p95_duration_ms: 0,
          success_rate: 1.0
        })

        # Add new execution data
        executions = [{duration, steps, session_id} | metrics.executions]
        executions = Enum.take(executions, 100)  # Keep last 100 executions

        updated_metrics = metrics
          |> Map.put(:executions, executions)
          |> Map.put(:total_calls, metrics.total_calls + 1)
          |> recalculate_performance_metrics()

        new_buffer = Map.put(state.metrics_buffer, key, updated_metrics)
        %{state | metrics_buffer: new_buffer}

      :error ->
        state
    end
  end

  defp process_darwinization_outcome(%{latency_ms: latency, cost_units: cost}, metadata, state) do
    lineage_id = Map.get(metadata, :lineage_id)
    task_type = Map.get(metadata, :task_type)
    success? = Map.get(metadata, :success?, true)

    # Try to map lineage/task to MFA
    # Note: Currently map_lineage_to_mfa always returns :error since it needs
    # integration with the actual Darwinization system. When integrated, this
    # will update capability cost profiles with real lineage data.
    case map_lineage_to_mfa(lineage_id, task_type, metadata) do
      {:ok, module, function, arity} ->
        key = {module, function, arity}

        metrics = Map.get(state.metrics_buffer, key, %{})

        updated_metrics = Map.merge(metrics, %{
          darwinization_latency_ms: latency,
          cost_units: cost,
          darwinization_success?: success?
        })

        new_buffer = Map.put(state.metrics_buffer, key, updated_metrics)
        %{state | metrics_buffer: new_buffer}

      :error ->
        state
    end
  end

  defp process_runtime_performance(%{latency: latency, throughput: throughput}, _metadata, state) do
    # Global runtime metrics - update all capabilities with system-level data
    system_metrics = %{
      system_latency: latency,
      system_throughput: throughput,
      timestamp: DateTime.utc_now()
    }

    # Store system-level metrics separately
    new_buffer = Map.put(state.metrics_buffer, :system_metrics, system_metrics)
    %{state | metrics_buffer: new_buffer}
  end

  defp process_storage_operation(%{duration: duration}, %{adapter: adapter, operation: operation}, state) do
    # Map storage operations to capabilities
    case map_storage_to_mfa(adapter, operation) do
      {:ok, module, function, arity} ->
        key = {module, function, arity}

        metrics = Map.get(state.metrics_buffer, key, %{storage_executions: []})
        executions = [{duration, adapter, operation} | metrics.storage_executions]
        executions = Enum.take(executions, 50)  # Keep last 50 storage ops

        updated_metrics = Map.put(metrics, :storage_executions, executions)
        new_buffer = Map.put(state.metrics_buffer, key, updated_metrics)
        %{state | metrics_buffer: new_buffer}

      :error ->
        state
    end
  end

  defp update_capability_costs(state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Process each capability with buffered metrics
      updates_applied = state.metrics_buffer
        |> Enum.reduce(0, fn {key, metrics}, acc ->
          case key do
            {module, function, arity} ->
              case Registry.lookup(module, function, arity) do
                {:ok, capability} ->
                  updated_capability = update_capability_cost_profile(capability, metrics)
                  Registry.register(updated_capability)

                  # Emit telemetry
                  :telemetry.execute(
                    [:prismatic, :ir, :beam, :capability, :updated],
                    %{latency_update: true},
                    %{module: module, function: function, arity: arity}
                  )

                  acc + 1

                {:error, :not_found} ->
                  acc
              end

            :system_metrics ->
              acc
          end
        end)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Emit adapter metrics
      :telemetry.execute(
        [:prismatic, :ir, :beam, :telemetry, :adapter, :metrics],
        %{updates_applied: updates_applied, duration_ms: duration_ms},
        %{buffer_size: map_size(state.metrics_buffer)}
      )

      # Clear old metrics (keep only recent data)
      cleaned_buffer = clean_old_metrics(state.metrics_buffer)

      %{state |
        metrics_buffer: cleaned_buffer,
        last_update: DateTime.utc_now()
      }

    rescue
      error ->
        Logger.error("Failed to update capability costs: #{Exception.message(error)}")
        state
    end
  end

  defp update_capability_cost_profile(capability, metrics) do
    current_cost_profile = capability.cost_profile || CostProfile.new()

    # Update latency estimates from execution data
    executions = Map.get(metrics, :executions)

    updated_cost_profile = if executions do
      durations = Enum.map(executions, &elem(&1, 0))

      if durations != [] do
        avg = Enum.sum(durations) / length(durations)
        p95 = percentile(durations, 95)
        max_duration = Enum.max(durations)

        CostProfile.update_metrics(current_cost_profile,
          avg_execution_time_ms: avg,
          p95_execution_time_ms: p95,
          worst_case_latency_ms: max_duration,
          success_rate: calculate_success_rate(executions)
        )
      else
        current_cost_profile
      end
    else
      current_cost_profile
    end

    # Update with Darwinization data if available
    darwinization_data = Map.get(metrics, :darwinization_latency_ms)

    final_cost_profile = if darwinization_data do
      %{updated_cost_profile |
        latency_estimate_ms: min(updated_cost_profile.latency_estimate_ms, round(darwinization_data))
      }
    else
      updated_cost_profile
    end

    %{capability | cost_profile: final_cost_profile}
  end

  # Helper Functions

  defp extract_mfa_from_metadata(metadata) do
    # Try to extract MFA information from various metadata fields
    with module when not is_nil(module) <- Map.get(metadata, :module),
         function when not is_nil(function) <- Map.get(metadata, :function),
         arity when is_integer(arity) <- Map.get(metadata, :arity) do
      {:ok, module, function, arity}
    else
      _ -> :error
    end
  end

  defp map_lineage_to_mfa(_lineage_id, _task_type, metadata) do
    # Try to extract MFA from metadata first, if present
    # Otherwise, this would need to integrate with the actual Darwinization system
    # to map lineage IDs back to specific MFA tuples
    with module when not is_nil(module) <- Map.get(metadata, :module),
         function when not is_nil(function) <- Map.get(metadata, :function),
         arity when is_integer(arity) <- Map.get(metadata, :arity) do
      {:ok, module, function, arity}
    else
      _ -> :error
    end
  end

  defp map_storage_to_mfa(adapter, operation) do
    # Map storage adapter operations to their corresponding MFA
    case {adapter, operation} do
      {:ets, :get} -> {:ok, PrismaticStorage.ETSAdapter, :get, 2}
      {:ets, :put} -> {:ok, PrismaticStorage.ETSAdapter, :put, 3}
      {:postgres, :get} -> {:ok, PrismaticStorage.EctoAdapter, :get, 2}
      {:postgres, :put} -> {:ok, PrismaticStorage.EctoAdapter, :put, 3}
      _ -> :error
    end
  end

  defp recalculate_performance_metrics(metrics) do
    executions = metrics.executions
    durations = Enum.map(executions, &elem(&1, 0))

    if durations != [] do
      avg = Enum.sum(durations) / length(durations)
      p95 = percentile(durations, 95)

      %{metrics |
        avg_duration_ms: avg,
        p95_duration_ms: p95
      }
    else
      metrics
    end
  end

  defp percentile([], _), do: 0
  defp percentile(values, percentile) when is_list(values) do
    sorted = Enum.sort(values)
    index = round(percentile / 100 * (length(sorted) - 1))
    Enum.at(sorted, index) || 0
  end

  defp calculate_success_rate(executions) do
    # For now, assume all completions are successes
    # This could be enhanced to track actual success/failure from metadata
    if executions != [], do: 1.0, else: 0.0
  end

  defp clean_old_metrics(buffer) do
    # Keep only recent metrics (last 1000 entries per MFA)
    cutoff_time = DateTime.add(DateTime.utc_now(), -300, :second)  # 5 minutes

    Map.new(buffer, fn {key, metrics} ->
      case key do
        {_module, _function, _arity} ->
          cleaned_executions = metrics
            |> Map.get(:executions, [])
            |> Enum.take(100)  # Keep only last 100 executions

          {key, Map.put(metrics, :executions, cleaned_executions)}

        :system_metrics ->
          # Keep system metrics if recent
          case Map.get(metrics, :timestamp) do
            timestamp when not is_nil(timestamp) ->
              if DateTime.compare(timestamp, cutoff_time) == :gt do
                {key, metrics}
              else
                {key, %{}}
              end
            _ ->
              {key, %{}}
          end
      end
    end)
    |> Enum.reject(fn {_key, metrics} -> metrics == %{} end)
    |> Enum.into(%{})
  end
end
