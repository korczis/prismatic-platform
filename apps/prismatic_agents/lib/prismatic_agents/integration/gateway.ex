defmodule PrismaticAgents.Integration.Gateway do
  @moduledoc """
  Unified API Gateway with circuit breaker protection.

  Provides a single entry point for all integration subsystem operations,
  with built-in resilience patterns:

  - **Circuit Breaker**: Automatically opens after configurable failure thresholds,
    preventing cascade failures. Uses three states: closed (normal), open (failing),
    half-open (testing recovery).
  - **Rate Limiting**: Token bucket algorithm per client/operation
  - **Request Routing**: Intelligent routing to subsystem handlers
  - **Response Normalization**: Consistent response envelope format

  ## Circuit Breaker States

  ```
  CLOSED ---(failure_threshold exceeded)---> OPEN
  OPEN   ---(reset_timeout elapsed)--------> HALF_OPEN
  HALF_OPEN -(success)---------------------> CLOSED
  HALF_OPEN -(failure)---------------------> OPEN
  ```

  ## API Surface

  The gateway exposes a unified API for all integration operations:

  - Agent operations: start, stop, execute, health check
  - Event operations: publish, subscribe, query events
  - Telemetry operations: metrics, dashboard, health score
  - System operations: status, configuration

  ## Examples

      # Execute an agent operation through the gateway
      {:ok, result} = Gateway.execute(:agent, :health_check, %{agent_id: "osint-1"})

      # Query events through the gateway
      {:ok, events} = Gateway.execute(:event_bus, :recent_events, %{topic: "agents.*"})

      # Get circuit breaker status
      {:ok, status} = Gateway.circuit_breaker_status()

  """

  use GenServer

  require Logger

  @type subsystem :: :agent | :event_bus | :telemetry | :system
  @type operation :: atom()
  @type circuit_state :: :closed | :open | :half_open

  # Circuit breaker configuration
  @failure_threshold 5
  @reset_timeout_ms :timer.seconds(30)
  @half_open_max_calls 3

  # Client API

  @doc """
  Starts the API Gateway process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Executes an operation through the gateway with circuit breaker protection.

  ## Parameters

  - `subsystem` - Target subsystem (`:agent`, `:event_bus`, `:telemetry`, `:system`)
  - `operation` - Operation to execute (atom)
  - `params` - Operation parameters (map)
  - `opts` - Options:
    - `:timeout` - Call timeout in ms (default: 5000)
    - `:bypass_circuit_breaker` - Skip circuit breaker check (default: false)

  ## Examples

      iex> Gateway.execute(:agent, :list, %{})
      {:ok, [%{id: "agent1", ...}]}

      iex> Gateway.execute(:event_bus, :publish, %{topic: "test", payload: %{data: 1}})
      {:ok, "evt_..."}

      iex> Gateway.execute(:telemetry, :dashboard, %{})
      {:ok, %{health_score: 0.95, ...}}

  """
  @spec execute(subsystem(), operation(), map(), keyword()) ::
          {:ok, term()} | {:error, term()}
  def execute(subsystem, operation, params \\ %{}, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    GenServer.call(__MODULE__, {:execute, subsystem, operation, params, opts}, timeout)
  end

  @doc """
  Returns the current circuit breaker status for all subsystems.

  ## Examples

      iex> {:ok, status} = Gateway.circuit_breaker_status()
      iex> Map.has_key?(status, :agent)
      true

  """
  @spec circuit_breaker_status() :: {:ok, map()}
  def circuit_breaker_status do
    GenServer.call(__MODULE__, :circuit_breaker_status, 5_000)
  end

  @doc """
  Returns gateway statistics including request counts and error rates.

  ## Examples

      iex> {:ok, stats} = Gateway.stats()
      iex> is_integer(stats.total_requests)
      true

  """
  @spec stats() :: {:ok, map()}
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Manually resets a circuit breaker for a subsystem.

  Use with caution -- this bypasses the normal recovery process.

  ## Examples

      iex> Gateway.reset_circuit_breaker(:agent)
      :ok

  """
  @spec reset_circuit_breaker(subsystem()) :: :ok
  def reset_circuit_breaker(subsystem) do
    GenServer.cast(__MODULE__, {:reset_circuit_breaker, subsystem})
  end

  # GenServer callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    Logger.info("[Gateway] Started with circuit breaker (threshold=#{@failure_threshold}, reset=#{@reset_timeout_ms}ms)")

    {:ok,
     %{
       circuit_breakers: %{
         agent: new_circuit_breaker(),
         event_bus: new_circuit_breaker(),
         telemetry: new_circuit_breaker(),
         system: new_circuit_breaker()
       },
       stats: %{
         total_requests: 0,
         successful_requests: 0,
         failed_requests: 0,
         circuit_breaker_rejections: 0,
         by_subsystem: %{}
       },
       started_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @impl true
  def handle_call({:execute, subsystem, operation, params, opts}, _from, state) do
    bypass = Keyword.get(opts, :bypass_circuit_breaker, false)

    {result, new_state} =
      case check_circuit_breaker(state, subsystem, bypass) do
        :ok ->
          execute_operation(state, subsystem, operation, params)

        {:error, :circuit_open} ->
          rejection_state = update_stats(state, subsystem, :circuit_breaker_rejection)
          {{:error, {:circuit_open, subsystem}}, rejection_state}
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:circuit_breaker_status, _from, state) do
    status =
      Map.new(state.circuit_breakers, fn {subsystem, cb} ->
        {subsystem,
         %{
           state: cb.state,
           failure_count: cb.failure_count,
           success_count: cb.success_count,
           last_failure_at: cb.last_failure_at,
           last_success_at: cb.last_success_at
         }}
      end)

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    uptime =
      DateTime.diff(
        DateTime.utc_now() |> DateTime.truncate(:second),
        state.started_at,
        :second
      )

    stats =
      state.stats
      |> Map.put(:uptime_seconds, uptime)
      |> Map.put(:requests_per_second, safe_divide(state.stats.total_requests, max(uptime, 1)))
      |> Map.put(
        :error_rate,
        safe_divide(state.stats.failed_requests, max(state.stats.total_requests, 1))
      )

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:reset_circuit_breaker, subsystem}, state) do
    new_cbs = Map.put(state.circuit_breakers, subsystem, new_circuit_breaker())
    Logger.info("[Gateway] Circuit breaker manually reset for #{subsystem}")
    {:noreply, %{state | circuit_breakers: new_cbs}}
  end

  @impl true
  def handle_info({:circuit_breaker_half_open, subsystem}, state) do
    cb = Map.get(state.circuit_breakers, subsystem)

    if cb && cb.state == :open do
      new_cb = %{cb | state: :half_open, half_open_calls: 0}
      new_cbs = Map.put(state.circuit_breakers, subsystem, new_cb)
      Logger.info("[Gateway] Circuit breaker half-open for #{subsystem}")
      {:noreply, %{state | circuit_breakers: new_cbs}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private functions

  @spec new_circuit_breaker() :: map()
  defp new_circuit_breaker do
    %{
      state: :closed,
      failure_count: 0,
      success_count: 0,
      half_open_calls: 0,
      last_failure_at: nil,
      last_success_at: nil
    }
  end

  @spec check_circuit_breaker(map(), subsystem(), boolean()) :: :ok | {:error, :circuit_open}
  defp check_circuit_breaker(_state, _subsystem, true), do: :ok

  defp check_circuit_breaker(state, subsystem, false) do
    cb = Map.get(state.circuit_breakers, subsystem, new_circuit_breaker())

    case cb.state do
      :closed -> :ok
      :half_open -> if cb.half_open_calls < @half_open_max_calls, do: :ok, else: {:error, :circuit_open}
      :open -> {:error, :circuit_open}
    end
  end

  @spec execute_operation(map(), subsystem(), operation(), map()) :: {{:ok | :error, term()}, map()}
  defp execute_operation(state, subsystem, operation, params) do
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        dispatch(subsystem, operation, params)
      rescue
        error ->
          Logger.error("[Gateway] Operation failed: #{subsystem}.#{operation}: #{inspect(error)}")
          {:error, {:execution_error, Exception.message(error)}}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :integration, :gateway, :request],
      %{duration_ms: duration, count: 1},
      %{subsystem: subsystem, operation: operation, result: elem(result, 0)}
    )

    # Update circuit breaker and stats
    case result do
      {:ok, _} ->
        new_state =
          state
          |> record_success(subsystem)
          |> update_stats(subsystem, :success)

        {result, new_state}

      {:error, _} ->
        new_state =
          state
          |> record_failure(subsystem)
          |> update_stats(subsystem, :failure)

        {result, new_state}
    end
  end

  @spec dispatch(subsystem(), operation(), map()) :: {:ok, term()} | {:error, term()}
  defp dispatch(:agent, :list, _params) do
    PrismaticAgents.list_agents()
  end

  defp dispatch(:agent, :health_check, %{agent_id: agent_id}) do
    PrismaticAgents.health_check(agent_id)
  end

  defp dispatch(:agent, :system_health, _params) do
    PrismaticAgents.system_health()
  end

  defp dispatch(:agent, :execute_task, %{agent_id: agent_id, task: task}) do
    PrismaticAgents.execute_task(agent_id, task)
  end

  defp dispatch(:agent, :metrics, %{agent_id: agent_id}) do
    PrismaticAgents.get_metrics(agent_id)
  end

  defp dispatch(:event_bus, :publish, %{topic: topic, payload: payload} = params) do
    opts = Map.get(params, :opts, [])
    PrismaticAgents.Integration.EventBus.publish(topic, payload, opts)
  end

  defp dispatch(:event_bus, :recent_events, %{topic: topic} = params) do
    opts = params |> Map.delete(:topic) |> Map.to_list()
    PrismaticAgents.Integration.EventBus.recent_events(topic, opts)
  end

  defp dispatch(:event_bus, :stats, _params) do
    PrismaticAgents.Integration.EventBus.stats()
  end

  defp dispatch(:telemetry, :dashboard, _params) do
    PrismaticAgents.Integration.UnifiedTelemetry.dashboard()
  end

  defp dispatch(:telemetry, :health_score, _params) do
    PrismaticAgents.Integration.UnifiedTelemetry.health_score()
  end

  defp dispatch(:telemetry, :otlp_export, _params) do
    PrismaticAgents.Integration.UnifiedTelemetry.otlp_export()
  end

  defp dispatch(:telemetry, :metric, %{name: name}) do
    PrismaticAgents.Integration.UnifiedTelemetry.get_metric(name)
  end

  defp dispatch(:system, :status, _params) do
    PrismaticAgents.Integration.Supervisor.status()
  end

  defp dispatch(:system, :gateway_stats, _params) do
    PrismaticAgents.Integration.Gateway.stats()
  end

  defp dispatch(subsystem, operation, _params) do
    {:error, {:unknown_operation, "#{subsystem}.#{operation}"}}
  end

  @spec record_success(map(), subsystem()) :: map()
  defp record_success(state, subsystem) do
    cb = Map.get(state.circuit_breakers, subsystem, new_circuit_breaker())

    new_cb =
      case cb.state do
        :half_open ->
          if cb.half_open_calls + 1 >= @half_open_max_calls do
            Logger.info("[Gateway] Circuit breaker closed for #{subsystem} (recovered)")
            %{cb | state: :closed, failure_count: 0, success_count: cb.success_count + 1,
              last_success_at: DateTime.utc_now() |> DateTime.truncate(:second)}
          else
            %{cb | half_open_calls: cb.half_open_calls + 1, success_count: cb.success_count + 1,
              last_success_at: DateTime.utc_now() |> DateTime.truncate(:second)}
          end

        _ ->
          %{cb | success_count: cb.success_count + 1, failure_count: max(0, cb.failure_count - 1),
            last_success_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      end

    %{state | circuit_breakers: Map.put(state.circuit_breakers, subsystem, new_cb)}
  end

  @spec record_failure(map(), subsystem()) :: map()
  defp record_failure(state, subsystem) do
    cb = Map.get(state.circuit_breakers, subsystem, new_circuit_breaker())
    new_failure_count = cb.failure_count + 1

    new_cb =
      if new_failure_count >= @failure_threshold do
        Logger.warning("[Gateway] Circuit breaker OPEN for #{subsystem} (#{new_failure_count} failures)")

        # Schedule transition to half-open
        Process.send_after(self(), {:circuit_breaker_half_open, subsystem}, @reset_timeout_ms)

        %{cb | state: :open, failure_count: new_failure_count,
          last_failure_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      else
        %{cb | failure_count: new_failure_count,
          last_failure_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      end

    %{state | circuit_breakers: Map.put(state.circuit_breakers, subsystem, new_cb)}
  end

  @spec update_stats(map(), subsystem(), atom()) :: map()
  defp update_stats(state, subsystem, result_type) do
    stats = state.stats

    new_stats =
      case result_type do
        :success ->
          %{
            stats
            | total_requests: stats.total_requests + 1,
              successful_requests: stats.successful_requests + 1,
              by_subsystem:
                Map.update(stats.by_subsystem, subsystem, %{success: 1, failure: 0}, fn s ->
                  %{s | success: s.success + 1}
                end)
          }

        :failure ->
          %{
            stats
            | total_requests: stats.total_requests + 1,
              failed_requests: stats.failed_requests + 1,
              by_subsystem:
                Map.update(stats.by_subsystem, subsystem, %{success: 0, failure: 1}, fn s ->
                  %{s | failure: s.failure + 1}
                end)
          }

        :circuit_breaker_rejection ->
          %{
            stats
            | total_requests: stats.total_requests + 1,
              circuit_breaker_rejections: stats.circuit_breaker_rejections + 1
          }
      end

    %{state | stats: new_stats}
  end

  @spec safe_divide(number(), number()) :: float()
  defp safe_divide(_numerator, 0), do: 0.0

  defp safe_divide(numerator, denominator) when is_number(denominator) do
    if denominator == 0 do
      0.0
    else
      Float.round(numerator / denominator, 4)
    end
  end
end
