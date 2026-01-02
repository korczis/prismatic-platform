defmodule PrismaticClaude.RuntimeAdapter do
  @moduledoc """
  Runtime adapter abstraction for unified execution across different runtime environments.

  Provides a consistent interface for executing tasks regardless of the underlying
  runtime infrastructure, enabling seamless migration between local, distributed,
  and sandboxed execution environments.

  ## Supported Runtimes

  - `:local` - Direct Elixir/OTP execution (default)
  - `:mcp` - Model Context Protocol distributed runtime
  - `:launcher` - Via PrismaticClaude.Launcher for managed execution
  - `:task_supervisor` - Via Task.Supervisor for concurrent execution

  ## Features

  - Runtime discovery and selection
  - Health monitoring and automatic failover
  - Performance metrics collection
  - Telemetry integration

  ## Usage

      # Execute on local runtime (default)
      {:ok, result} = RuntimeAdapter.run(:local, %{
        function: &my_function/1,
        args: [arg1, arg2]
      })

      # Execute on MCP runtime
      {:ok, result} = RuntimeAdapter.run(:mcp, %{
        tool: "compile_scan",
        params: %{}
      })

      # Execute with launcher for managed lifecycle
      {:ok, result} = RuntimeAdapter.run(:launcher, %{
        agent_id: "agent-123",
        config: %{}
      })

      # Discover available runtimes
      runtimes = RuntimeAdapter.list_runtimes()

      # Check runtime health
      {:ok, :healthy} = RuntimeAdapter.health_check(:local)

      # Get performance metrics
      {:ok, metrics} = RuntimeAdapter.get_metrics(:mcp)
  """

  require Logger

  @type runtime :: :local | :mcp | :launcher | :task_supervisor
  @type task :: map()
  @type runtime_info :: %{
          name: runtime(),
          status: :healthy | :degraded | :unhealthy,
          latency_ms: non_neg_integer(),
          load: float(),
          available: boolean()
        }

  @doc """
  Executes a task on the specified runtime.

  ## Parameters
    - runtime: Runtime identifier (:local, :mcp, :launcher, :task_supervisor)
    - task: Task specification map with runtime-specific keys

  ## Task Specifications

  ### Local Runtime
      %{
        function: &Module.function/arity,
        args: [arg1, arg2, ...]
      }

  ### MCP Runtime
      %{
        tool: "tool_name",
        params: %{...}
      }

  ### Launcher Runtime
      %{
        agent_id: "agent-123",
        config: %{...}
      }

  ### Task Supervisor Runtime
      %{
        module: Module,
        function: :function_name,
        args: [arg1, arg2, ...]
      }

  ## Returns
    - {:ok, result} - Task executed successfully
    - {:error, :not_implemented} - Runtime not implemented
    - {:error, :runtime_unavailable} - Runtime not available
    - {:error, reason} - Execution failed
  """
  @spec run(runtime(), task()) ::
          {:ok, term()} | {:error, :not_implemented | :runtime_unavailable | term()}
  @spec run(term(), term()) :: term()
  @doc """
  Executes run.

    iex> PrismaticClaude.RuntimeAdapter.run(~T[12:00:01], arg_1)
    result

    iex> PrismaticClaude.RuntimeAdapter.run(~T[12:00:02], arg_2)
    result

    iex> PrismaticClaude.RuntimeAdapter.run(~T[12:00:03], arg_3)
    result
  """
  def run(runtime, task) do
    start_time = System.monotonic_time(:millisecond)

    result =
      case runtime do
        :local -> run_local(task)
        :mcp -> run_mcp(task)
        :launcher -> run_launcher(task)
        :task_supervisor -> run_task_supervisor(task)
        _ -> {:error, :unknown_runtime}
      end

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_claude, :runtime_adapter, :task, :executed],
      %{duration_ms: duration_ms},
      %{runtime: runtime, status: elem(result, 0)}
    )

    result
  end

  @doc """
  Lists all available runtimes with their current status.

  Returns a list of runtime information maps containing status, latency, and availability.
  """
  @spec list_runtimes() :: [runtime_info()]
  def list_runtimes do
    [
      %{
        name: :local,
        status: :healthy,
        latency_ms: 0,
        load: get_local_load(),
        available: true
      },
      %{
        name: :mcp,
        status: check_mcp_status(),
        latency_ms: measure_mcp_latency(),
        load: 0.0,
        available: mcp_available?()
      },
      %{
        name: :launcher,
        status: check_launcher_status(),
        latency_ms: 1,
        load: 0.0,
        available: launcher_available?()
      },
      %{
        name: :task_supervisor,
        status: :healthy,
        latency_ms: 0,
        load: get_task_supervisor_load(),
        available: true
      }
    ]
  end

  @doc """
  Performs a health check on the specified runtime.

  Returns the health status and diagnostic information.
  """
  @spec health_check(runtime()) :: {:ok, :healthy | :degraded | :unhealthy, map()} | {:error, term()}
  @doc """
  Executes health check.

    iex> PrismaticClaude.RuntimeAdapter.health_check(~T[12:00:01])
    result

    iex> PrismaticClaude.RuntimeAdapter.health_check(~T[12:00:02])
    result

    iex> PrismaticClaude.RuntimeAdapter.health_check(~T[12:00:03])
    result
  """
  def health_check(runtime) do
    case runtime do
      :local ->
        {:ok, :healthy, %{processes: :erlang.system_info(:process_count), memory: :erlang.memory(:total)}}

      :mcp ->
        status = check_mcp_status()
        details = %{connector_available: mcp_available?(), latency_ms: measure_mcp_latency()}
        {:ok, status, details}

      :launcher ->
        status = check_launcher_status()
        details = %{process_alive: launcher_available?()}
        {:ok, status, details}

      :task_supervisor ->
        {:ok, :healthy, %{load: get_task_supervisor_load()}}

      _ ->
        {:error, :unknown_runtime}
    end
  end

  @doc """
  Retrieves performance metrics for the specified runtime.

  Includes execution counts, latency percentiles, and error rates.
  """
  @spec get_metrics(runtime()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets metrics given runtime.

    iex> PrismaticClaude.RuntimeAdapter.get_metrics(~T[12:00:01])
    {:ok, result}

    iex> PrismaticClaude.RuntimeAdapter.get_metrics(~T[12:00:02])
    {:ok, result}

    iex> PrismaticClaude.RuntimeAdapter.get_metrics(~T[12:00:03])
    {:ok, result}
  """
  def get_metrics(runtime) do
    # In production, this would query telemetry metrics
    # For now, return stub metrics
    {:ok,
     %{
       runtime: runtime,
       total_executions: 0,
       successful_executions: 0,
       failed_executions: 0,
       avg_latency_ms: 0,
       p95_latency_ms: 0,
       p99_latency_ms: 0,
       error_rate: 0.0
     }}
  end

  # Private Runtime Implementations

  defp run_local(task) do
    # Execute function directly in local BEAM
    function = Map.get(task, :function)
    args = Map.get(task, :args, [])

    cond do
      is_function(function) && is_list(args) ->
        try do
          result = apply(function, args)
          {:ok, result}
        rescue
          e -> {:error, {:execution_failed, e}}
        end

      true ->
        {:error, :invalid_task_spec}
    end
  end

  defp run_mcp(task) do
    # Execute via MCP connector
    tool = Map.get(task, :tool)
    params = Map.get(task, :params, %{})

    if mcp_available?() do
      try do
        case PrismaticClaude.Bridges.McpConnector.exec_tool(tool, params) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, reason}
        end
      rescue
        e -> {:error, {:mcp_execution_failed, e}}
      end
    else
      {:error, :runtime_unavailable}
    end
  end

  defp run_launcher(task) do
    # Execute via Launcher for managed lifecycle
    agent_id = Map.get(task, :agent_id)
    config = Map.get(task, :config, %{})

    if launcher_available?() do
      try do
        case PrismaticClaude.Launcher.start_run(%{agent_id: agent_id, config: config}) do
          {:ok, run_id} -> {:ok, %{run_id: run_id, status: :started}}
          {:error, reason} -> {:error, reason}
        end
      rescue
        e -> {:error, {:launcher_execution_failed, e}}
      end
    else
      {:error, :runtime_unavailable}
    end
  end

  defp run_task_supervisor(task) do
    # Execute via Task.Supervisor for concurrent execution
    module = Map.get(task, :module)
    function = Map.get(task, :function)
    args = Map.get(task, :args, [])

    if is_atom(module) && is_atom(function) && is_list(args) do
      try do
        result =
          Task.Supervisor.async(PrismaticClaude.TaskSup, module, function, args)
          |> Task.await()

        {:ok, result}
      rescue
        e -> {:error, {:task_supervisor_failed, e}}
      end
    else
      {:error, :invalid_task_spec}
    end
  end

  # Health Check Helpers

  defp check_mcp_status do
    if mcp_available?() do
      latency = measure_mcp_latency()

      cond do
        latency < 100 -> :healthy
        latency < 500 -> :degraded
        true -> :unhealthy
      end
    else
      :unhealthy
    end
  end

  defp check_launcher_status do
    if launcher_available?(), do: :healthy, else: :unhealthy
  end

  defp mcp_available? do
    Process.whereis(PrismaticClaude.Bridges.McpConnector) != nil
  end

  defp launcher_available? do
    Process.whereis(PrismaticClaude.Launcher) != nil
  end

  defp measure_mcp_latency do
    if mcp_available?() do
      # Stub: In production, would measure actual round-trip time
      1
    else
      999
    end
  end

  defp get_local_load do
    # Calculate load based on schedulers utilization
    schedulers = :erlang.system_info(:schedulers_online)
    process_count = :erlang.system_info(:process_count)
    process_count / (schedulers * 1000)
  end

  defp get_task_supervisor_load do
    # Calculate load based on active tasks
    # Stub: In production, would query Task.Supervisor metrics
    0.0
  end
end
