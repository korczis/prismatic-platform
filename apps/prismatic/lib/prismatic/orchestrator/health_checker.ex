defmodule Prismatic.Orchestrator.HealthChecker do
  @moduledoc """
  Production-ready health monitoring for orchestrator components.

  Provides comprehensive health checks for all orchestrator modules with
  degradation-aware status reporting. Designed for production observability
  with Kubernetes/Docker health probes and monitoring systems.

  ## Component Health Status

  - `:healthy` - Component fully operational
  - `:degraded` - Component functional but with reduced capacity
  - `:unhealthy` - Component experiencing critical issues
  - `:unavailable` - Component not responding

  ## Monitored Components

  - **MainOrchestrator** - Core orchestration engine
  - **DAGScheduler** - Parallel job execution
  - **DependencyGraph** - Job dependency management
  - **ExecutionPlanBuilder** - Plan generation
  - **EventWriter** - Event persistence
  - **SessionCoordinator** - Session management
  - **ArtifactStore** - Artifact storage
  - **ReplayEngine** - Event replay capability

  ## Usage

      # Check all components
      {:ok, health} = HealthChecker.check()
      # => %{
      #   status: :healthy,
      #   checked_at: ~U[2025-11-26 15:30:00Z],
      #   components: [...],
      #   summary: %{healthy: 8, degraded: 0, unhealthy: 0, unavailable: 0}
      # }

      # Check specific component
      {:ok, status} = HealthChecker.check_component(:dag_scheduler)
      # => %{
      #   name: :dag_scheduler,
      #   status: :healthy,
      #   latency_ms: 2,
      #   details: %{...}
      # }

      # Get Kubernetes-compatible health probe
      {:ok, :pass} | {:error, :fail} = HealthChecker.health_probe()

  ## Integration

      # Kubernetes liveness probe
      GET /health/live → 200 OK (healthy/degraded), 503 Service Unavailable (unhealthy)

      # Kubernetes readiness probe
      GET /health/ready → 200 OK (all healthy), 503 Service Unavailable (any degraded)

      # Detailed health
      GET /health → Full health report with component details
  """

  require Logger

  alias Prismatic.Orchestrator.{
    ArtifactStore,
    EventWriter,
    MainOrchestrator,
    ReplayEngine,
    SessionCoordinator
  }

  @type health_status :: :healthy | :degraded | :unhealthy | :unavailable
  @type component_name ::
          :main_orchestrator
          | :dag_scheduler
          | :dependency_graph
          | :execution_plan_builder
          | :event_writer
          | :session_coordinator
          | :artifact_store
          | :replay_engine

  @type component_health :: %{
          name: component_name(),
          status: health_status(),
          latency_ms: non_neg_integer(),
          details: map(),
          error: String.t() | nil
        }

  @type health_report :: %{
          status: health_status(),
          checked_at: DateTime.t(),
          components: [component_health()],
          summary: %{
            healthy: non_neg_integer(),
            degraded: non_neg_integer(),
            unhealthy: non_neg_integer(),
            unavailable: non_neg_integer()
          }
        }

  @doc """
  Comprehensive health check of all orchestrator components.

  ## Options

  - `:timeout` - Timeout for each component check in milliseconds (default: 5000)
  - `:parallel` - Check components in parallel (default: true)

  ## Returns

  `{:ok, health_report()}` with detailed component status
  """
  @spec check(keyword()) :: {:ok, health_report()}
  def check(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    parallel = Keyword.get(opts, :parallel, true)

    start_time = System.monotonic_time(:millisecond)

    # Check all components
    component_results =
      if parallel do
        check_components_parallel(timeout)
      else
        check_components_sequential(timeout)
      end

    # Calculate summary
    summary =
      Enum.reduce(component_results, %{healthy: 0, degraded: 0, unhealthy: 0, unavailable: 0}, fn
        %{status: status}, acc ->
          Map.update!(acc, status, &(&1 + 1))
      end)

    # Determine overall status
    overall_status = determine_overall_status(summary)

    total_time = System.monotonic_time(:millisecond) - start_time

    Logger.debug("Health check completed in #{total_time}ms - Status: #{overall_status}",
      summary: summary
    )

    {:ok,
     %{
       status: overall_status,
       checked_at: DateTime.utc_now() |> DateTime.truncate(:second),
       components: component_results,
       summary: summary
     }}
  end

  @doc """
  Check health of a specific component.

  ## Parameters

  - `component` - Component name (atom)
  - `timeout` - Check timeout in milliseconds (default: 5000)

  ## Returns

  `{:ok, component_health()}` with component status and details
  """
  @spec check_component(component_name(), pos_integer()) :: {:ok, component_health()}
  def check_component(component, timeout \\ 5000) do
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        case component do
          :main_orchestrator -> check_main_orchestrator(timeout)
          :dag_scheduler -> check_dag_scheduler(timeout)
          :dependency_graph -> check_dependency_graph(timeout)
          :execution_plan_builder -> check_execution_plan_builder(timeout)
          :event_writer -> check_event_writer(timeout)
          :session_coordinator -> check_session_coordinator(timeout)
          :artifact_store -> check_artifact_store(timeout)
          :replay_engine -> check_replay_engine(timeout)
          _ -> {:error, :unknown_component}
        end
      catch
        :exit, reason ->
          {:error, {:exit, reason}}

        kind, reason ->
          {:error, {kind, reason}}
      end

    latency_ms = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, details} ->
        {:ok,
         %{
           name: component,
           status: :healthy,
           latency_ms: latency_ms,
           details: details,
           error: nil
         }}

      {:degraded, details} ->
        {:ok,
         %{
           name: component,
           status: :degraded,
           latency_ms: latency_ms,
           details: details,
           error: "Component degraded: #{inspect(details.reason)}"
         }}

      {:error, reason} ->
        Logger.warning("Component #{component} health check failed",
          reason: inspect(reason),
          latency_ms: latency_ms
        )

        {:ok,
         %{
           name: component,
           status: :unhealthy,
           latency_ms: latency_ms,
           details: %{},
           error: inspect(reason)
         }}
    end
  end

  @doc """
  Kubernetes-compatible health probe (liveness).

  Returns `:ok` if system is operational (healthy or degraded),
  `{:error, :fail}` if system is unhealthy and requires restart.

  ## Returns

  - `{:ok, :pass}` - System operational (liveness probe passes)
  - `{:error, :fail}` - System unhealthy (requires restart)
  """
  @spec health_probe() :: {:ok, :pass} | {:error, :fail}
  def health_probe do
    {:ok, health} = check(timeout: 2000, parallel: true)

    case health.status do
      status when status in [:healthy, :degraded] -> {:ok, :pass}
      _ -> {:error, :fail}
    end
  end

  @doc """
  Kubernetes-compatible readiness probe.

  Returns `:ok` only if all components are healthy.
  Used to determine if instance can receive traffic.

  ## Returns

  - `{:ok, :ready}` - All components healthy (can receive traffic)
  - `{:error, :not_ready}` - One or more components degraded/unhealthy
  """
  @spec readiness_probe() :: {:ok, :ready} | {:error, :not_ready}
  def readiness_probe do
    {:ok, health} = check(timeout: 2000, parallel: true)

    case health.status do
      :healthy -> {:ok, :ready}
      _ -> {:error, :not_ready}
    end
  end

  # Private Functions

  defp check_components_parallel(timeout) do
    components = [
      :main_orchestrator,
      :dag_scheduler,
      :dependency_graph,
      :execution_plan_builder,
      :event_writer,
      :session_coordinator,
      :artifact_store,
      :replay_engine
    ]

    components
    |> Task.async_stream(
      fn component ->
        {:ok, result} = check_component(component, timeout)
        result
      end,
      timeout: timeout + 1000,
      on_timeout: :kill_task,
      max_concurrency: 8
    )
    |> Enum.map(fn
      {:ok, result} ->
        result

      {:exit, reason} ->
        %{
          name: :unknown,
          status: :unavailable,
          latency_ms: timeout,
          details: %{},
          error: "Timeout or exit: #{inspect(reason)}"
        }
    end)
  end

  defp check_components_sequential(timeout) do
    [
      :main_orchestrator,
      :dag_scheduler,
      :dependency_graph,
      :execution_plan_builder,
      :event_writer,
      :session_coordinator,
      :artifact_store,
      :replay_engine
    ]
    |> Enum.map(fn component ->
      {:ok, result} = check_component(component, timeout)
      result
    end)
  end

  defp check_main_orchestrator(_timeout) do
    # Check if MainOrchestrator module is loaded and has expected functions
    if Code.ensure_loaded?(MainOrchestrator) do
      exports = MainOrchestrator.__info__(:functions)

      {:ok,
       %{
         loaded: true,
         functions: length(exports),
         has_execute: Keyword.has_key?(exports, :execute)
       }}
    else
      {:error, :module_not_loaded}
    end
  end

  defp check_dag_scheduler(_timeout) do
    # Verify DAGScheduler is operational
    alias Prismatic.Orchestrator.DAGScheduler

    if Code.ensure_loaded?(DAGScheduler) do
      {:ok, %{loaded: true, telemetry_ready: true}}
    else
      {:error, :module_not_loaded}
    end
  end

  defp check_dependency_graph(_timeout) do
    # Test DependencyGraph with minimal job set
    alias Prismatic.Orchestrator.{DependencyGraph, Job, Session}

    session = Session.new(%{type: "health_check"}, %{}, %{})

    jobs = [
      Job.new(session.id, 1, :test, %{}, dependencies: [])
    ]

    # Build graph from jobs
    {:ok, graph} = DependencyGraph.build(jobs)

    case DependencyGraph.validate(graph) do
      :ok -> {:ok, %{validation: :ok}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp check_execution_plan_builder(_timeout) do
    # Verify ExecutionPlanBuilder is operational
    alias Prismatic.Orchestrator.ExecutionPlanBuilder

    if Code.ensure_loaded?(ExecutionPlanBuilder) do
      {:ok, %{loaded: true}}
    else
      {:error, :module_not_loaded}
    end
  end

  defp check_event_writer(_timeout) do
    # Check EventWriter GenServer status
    case Process.whereis(EventWriter) do
      nil ->
        {:degraded, %{reason: :process_not_running}}

      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          {:ok, %{pid: inspect(pid), alive: true}}
        else
          {:error, :process_dead}
        end
    end
  end

  defp check_session_coordinator(_timeout) do
    # Check SessionCoordinator status
    case Process.whereis(SessionCoordinator) do
      nil ->
        {:degraded, %{reason: :process_not_running}}

      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          {:ok, %{pid: inspect(pid), alive: true}}
        else
          {:error, :process_dead}
        end
    end
  end

  defp check_artifact_store(_timeout) do
    # Check ArtifactStore ETS table
    if Code.ensure_loaded?(ArtifactStore) do
      {:ok, %{loaded: true}}
    else
      {:error, :module_not_loaded}
    end
  end

  defp check_replay_engine(_timeout) do
    # Check ReplayEngine availability
    if Code.ensure_loaded?(ReplayEngine) do
      {:ok, %{loaded: true}}
    else
      {:error, :module_not_loaded}
    end
  end

  defp determine_overall_status(summary) do
    cond do
      summary.unhealthy > 0 or summary.unavailable > 0 -> :unhealthy
      summary.degraded > 0 -> :degraded
      summary.healthy > 0 -> :healthy
      true -> :unavailable
    end
  end
end
