defmodule PrismaticKernel.Health.Monitor do
  @moduledoc """
  Health Monitor for the Prismatic Self-Healing Kernel.

  ## Error Handling and Timeout Strategy (v1.8+)

  - **Per-check timeouts:** Each health check is executed in its own Task with a 10s timeout. If a check exceeds this, it is logged and reported as an error result, but does not affect other checks.
  - **Slow check logging:** Any check taking longer than 5s is logged as "slow" for further investigation.
  - **Global timeout:** The GenServer call timeout for `run_health_check/0` is increased to 60s to accommodate slow/parallel checks.
  - **Error isolation:** A single slow or failing check cannot crash the monitor or block all results. All errors and timeouts are logged and returned in the check results.
  - **Documentation:** This strategy ensures robust, observable, and fault-tolerant health monitoring.

  See `run_diagnostic_checks/1` for implementation details.

  This GenServer continuously monitors the health of the entire Prismatic platform,
  running diagnostic checks across all apps and components. It detects issues,
  broadcasts health status updates via PubSub, and triggers kernel operations
  when problems are found.

  ## Responsibilities

  - Run periodic health checks across all platform components
  - Execute diagnostic checks (build, test, dependencies, performance)
  - Broadcast health status updates via PubSub
  - Store diagnostic results in the database
  - Trigger kernel operations when issues are detected
  - Provide API for manual health checks and status queries

  ## Health Check Types

  - **Build**: Compile all apps and check for compilation errors
  - **Test**: Run test suites and check for failures
  - **Dependencies**: Check for outdated, vulnerable, or conflicting dependencies
  - **Performance**: Monitor system performance metrics
  - **Quality**: Run code quality checks (Credo, Dialyzer)
  - **Security**: Run security audits (Sobelow, mix audit)

  ## Configuration

      config :prismatic_kernel, PrismaticKernel.Health.Monitor,
        health_check_interval: 60_000,  # milliseconds
        enabled_checks: [:build, :test, :dependencies, :performance, :quality],
        auto_trigger_operations: false

  """

  use GenServer

  alias PrismaticKernel.Health.Diagnostics
  alias PrismaticKernel.Operations.Manager
  alias PrismaticKernel.Schemas.DiagnosticResult

  require Logger

  @type health_status :: :healthy | :warning | :critical | :error
  @type check_type :: :build | :test | :dependencies | :performance | :quality | :security
  @type health_result :: %{
          status: health_status(),
          score: float(),
          checks: [DiagnosticResult.t()],
          timestamp: DateTime.t(),
          duration_ms: non_neg_integer()
        }

  defstruct [
    :timer_ref,
    :last_check,
    :current_status,
    :check_history,
    :enabled_checks
  ]

  @type t :: %__MODULE__{
          timer_ref: reference() | nil,
          last_check: DateTime.t() | nil,
          current_status: health_status() | nil,
          check_history: [health_result()],
          enabled_checks: [check_type()]
        }

  ## Public API

  @doc """
  Starts the Health Monitor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Runs a comprehensive health check immediately.
  """
  @spec run_health_check() :: {:ok, health_result()} | {:error, term()}
  def run_health_check do
    # Increased to 60s to allow for per-check timeouts and slow checks
    GenServer.call(__MODULE__, :run_health_check, 60_000)
  end

  @doc """
  Gets the current health status.
  """
  @spec get_status() :: {:ok, health_result()} | {:error, :no_recent_check}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 30_000)
  end

  @doc """
  Gets the health check history.
  """
  @spec get_history(pos_integer()) :: [health_result()]
  def get_history(limit \\ 10) do
    GenServer.call(__MODULE__, {:get_history, limit}, 30_000)
  end

  @doc """
  Enables or disables automatic health checks.
  """
  @spec set_auto_check(boolean()) :: :ok
  def set_auto_check(enabled) do
    GenServer.cast(__MODULE__, {:set_auto_check, enabled})
  end

  @doc """
  Updates the enabled check types.
  """
  @spec set_enabled_checks([check_type()]) :: :ok
  def set_enabled_checks(checks) do
    GenServer.cast(__MODULE__, {:set_enabled_checks, checks})
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting PrismaticKernel Health Monitor")

    enabled_checks = Keyword.get(opts, :enabled_checks, default_enabled_checks())
    _interval = health_check_interval()

    state = %__MODULE__{
      timer_ref: nil,
      last_check: nil,
      current_status: nil,
      check_history: [],
      enabled_checks: enabled_checks
    }

    # Schedule first health check
    timer_ref = Process.send_after(self(), :health_check, 5_000)
    state = %{state | timer_ref: timer_ref}

    Logger.info("Health Monitor started with checks: #{inspect(enabled_checks)}")
    {:ok, state}
  end

  @impl true
  def handle_call(:run_health_check, _from, state) do
    case perform_health_check(state) do
      {:ok, result, new_state} ->
        {:reply, {:ok, result}, new_state}

      {:error, reason} ->
        Logger.error("Health check failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    case state.check_history do
      [latest | _] -> {:reply, {:ok, latest}, state}
      [] -> {:reply, {:error, :no_recent_check}, state}
    end
  end

  @impl true
  def handle_call({:get_history, limit}, _from, state) do
    history = Enum.take(state.check_history, limit)
    {:reply, history, state}
  end

  @impl true
  def handle_cast({:set_auto_check, enabled}, state) do
    new_state =
      if enabled do
        schedule_next_check(state)
      else
        cancel_timer(state)
      end

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:set_enabled_checks, checks}, state) do
    Logger.info("Updated enabled health checks: #{inspect(checks)}")
    {:noreply, %{state | enabled_checks: checks}}
  end

  # Catch-all: any cast other than the two above would raise
  # FunctionClauseError and restart the monitor, dropping its check history.
  @impl true
  def handle_cast(request, state) do
    summary = inspect(request, limit: 10, printable_limit: 200)
    Logger.warning("[Kernel.Health.Monitor] Unexpected cast ignored: #{summary}")

    {:noreply, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    Logger.debug("Running scheduled health check")

    case perform_health_check(state) do
      {:ok, _result, new_state} ->
        scheduled_state = schedule_next_check(new_state)
        {:noreply, scheduled_state}

      {:error, reason} ->
        Logger.error("Scheduled health check failed: #{inspect(reason)}")
        scheduled_state = schedule_next_check(state)
        {:noreply, scheduled_state}
    end
  end

  # Catch-all: the server is registered by name, so any process can send it a
  # message. Without this clause anything other than :health_check (a stray
  # monitor :DOWN, a message from a misconfigured caller) raises
  # FunctionClauseError and restarts the monitor, dropping its check history.
  @impl true
  def handle_info(message, state) do
    summary = inspect(message, limit: 10, printable_limit: 200)
    Logger.warning("[Kernel.Health.Monitor] Unexpected message ignored: #{summary}")

    {:noreply, state}
  end

  ## Private Functions

  defp perform_health_check(state) do
    start_time = System.monotonic_time(:millisecond)
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    Logger.debug("Starting comprehensive health check")

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic_kernel, :health_check, :start],
      %{timestamp: timestamp},
      %{enabled_checks: state.enabled_checks}
    )

    try do
      # Run all enabled diagnostic checks
      check_results = run_diagnostic_checks(state.enabled_checks)

      # Calculate overall health status and score
      {overall_status, overall_score} = calculate_overall_health(check_results)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      result = %{
        status: overall_status,
        score: overall_score,
        checks: check_results,
        timestamp: timestamp,
        duration_ms: duration_ms
      }

      # Update state with new result
      new_history = [result | Enum.take(state.check_history, 9)]

      new_state = %{
        state
        | last_check: timestamp,
          current_status: overall_status,
          check_history: new_history
      }

      # Broadcast health status update
      broadcast_health_update(result)

      # Trigger kernel operation if issues detected
      maybe_trigger_operation(result)

      # Emit telemetry completion event
      :telemetry.execute(
        [:prismatic_kernel, :health_check, :stop],
        %{duration: duration_ms, score: overall_score},
        %{status: overall_status, checks_count: length(check_results)}
      )

      Logger.debug("Health check completed: #{overall_status} (score: #{overall_score}) in #{duration_ms}ms")

      {:ok, result, new_state}
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_kernel, :health_check, :exception],
          %{duration: duration_ms},
          %{error: error, enabled_checks: state.enabled_checks}
        )

        {:error, error}
    end
  end

  # Cold BEAM mix-driven health checks (test, dependencies, quality, build) take
  # 8–60s on first run; tighter timeouts produce false-positive "timed out" /
  # "is slow" warnings during boot. Bumped per-check budget to 60s.
  @per_check_timeout 60_000
  @slow_check_threshold 30_000

  defp run_diagnostic_checks(enabled_checks) do
    enabled_checks
    |> Enum.map(fn check_type ->
      task = Task.async(fn -> run_single_diagnostic(check_type) end)
      start_time = System.monotonic_time(:millisecond)

      result =
        try do
          Task.await(task, @per_check_timeout)
        catch
          :exit, {:timeout, _} ->
            Logger.warning("Health check #{inspect(check_type)} timed out after #{@per_check_timeout}ms")
            create_error_result(check_type, "Check timed out after #{@per_check_timeout}ms", @per_check_timeout)

          type, reason ->
            Logger.error("Health check #{inspect(check_type)} failed: #{inspect({type, reason})}")

            create_error_result(
              check_type,
              "Check failed: #{inspect({type, reason})}",
              System.monotonic_time(:millisecond) - start_time
            )
        end

      duration = Map.get(result, :duration_ms, System.monotonic_time(:millisecond) - start_time)

      if duration > @slow_check_threshold do
        Logger.warning("Health check #{inspect(check_type)} is slow (#{duration}ms)")
      end

      result
    end)
  end

  defp run_single_diagnostic(check_type) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result =
        case check_type do
          :build -> Diagnostics.check_build()
          :test -> Diagnostics.check_tests()
          :dependencies -> Diagnostics.check_dependencies()
          :performance -> Diagnostics.check_performance()
          :quality -> Diagnostics.check_quality()
          :security -> Diagnostics.check_security()
        end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      Map.put(result, :duration_ms, duration_ms)
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        create_error_result(
          check_type,
          "Diagnostic check failed: #{inspect(error)}",
          duration_ms
        )
    end
  end

  defp create_error_result(check_type, message, duration_ms) do
    %{
      diagnostic_type: to_string(check_type),
      component: "system",
      status: "error",
      score: 0.0,
      details: %{error: message},
      recommendations: %{},
      executed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      duration_ms: duration_ms
    }
  end

  defp calculate_overall_health(check_results) do
    if Enum.empty?(check_results) do
      {:error, 0.0}
    else
      scores = Enum.map(check_results, & &1.score)
      avg_score = Enum.sum(scores) / length(scores)

      status =
        cond do
          avg_score >= 90.0 -> :healthy
          avg_score >= 70.0 -> :warning
          avg_score >= 50.0 -> :critical
          true -> :error
        end

      {status, avg_score}
    end
  end

  defp broadcast_health_update(result) do
    Phoenix.PubSub.broadcast(
      PrismaticKernel.PubSub,
      "kernel:health",
      {:health_update, result}
    )
  end

  defp maybe_trigger_operation(result) do
    if result.status in [:critical, :error] and auto_trigger_enabled?() do
      Logger.info("Triggering kernel operation due to health status: #{result.status}")

      Manager.start_operation(%{
        operation_type: "health_check",
        mode: PrismaticKernel.mode(),
        issue_type: "health_degradation",
        issue_description: "System health check detected issues",
        diagnostic_results: result.checks
      })
    end
  end

  defp schedule_next_check(state) do
    timer_ref = Process.send_after(self(), :health_check, health_check_interval())
    %{state | timer_ref: timer_ref}
  end

  defp cancel_timer(state) do
    if state.timer_ref do
      Process.cancel_timer(state.timer_ref)
    end

    %{state | timer_ref: nil}
  end

  defp health_check_interval do
    Application.get_env(:prismatic_kernel, :health_check_interval, 60_000)
  end

  defp auto_trigger_enabled? do
    Application.get_env(:prismatic_kernel, :auto_trigger_operations, false)
  end

  defp default_enabled_checks do
    [:build, :test, :dependencies, :performance, :quality]
  end
end
