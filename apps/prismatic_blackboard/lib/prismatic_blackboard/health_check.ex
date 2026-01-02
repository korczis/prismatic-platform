defmodule PrismaticBlackboard.HealthCheck do
  @moduledoc """
  Comprehensive Health Check for Blackboard System.

  Provides real-time health monitoring for the Prismatic Blackboard biological
  memory architecture, including:

  - ETS table health and memory usage
  - Memory tier status (hot/warm/cold/pattern/stats)
  - Query system performance
  - Circuit breaker status
  - Overall system health scoring

  ## Usage

      # Check overall health
      health = PrismaticBlackboard.HealthCheck.comprehensive_health_check(pid)
      # %{status: :healthy, score: 95, checks: [...]}

      # Perform startup checks
      :ok = PrismaticBlackboard.HealthCheck.perform_startup_checks()
  """

  require Logger

  @type health_status :: :healthy | :degraded | :unhealthy
  @type health_result :: %{
          status: health_status(),
          score: non_neg_integer(),
          checks: list(map()),
          timestamp: DateTime.t()
        }

  # Health score thresholds
  @healthy_threshold 80
  @degraded_threshold 50

  # Check weights for scoring
  @check_weights %{
    ets_tables: 25,
    memory_usage: 25,
    process_alive: 20,
    query_system: 15,
    circuit_breaker: 15
  }

  @doc """
  Perform comprehensive health check on the Blackboard system.

  ## Parameters
  - `pid` - Blackboard PID or registered name

  ## Returns
  - Health status map with score, status, and detailed check results

  ## Examples

      health = PrismaticBlackboard.HealthCheck.comprehensive_health_check(:blackboard)
      # %{
      #   status: :healthy,
      #   score: 95,
      #   checks: [
      #     %{name: :ets_tables, status: :pass, details: %{count: 5, total_memory: 1024}},
      #     %{name: :memory_usage, status: :pass, details: %{percent: 45}},
      #     ...
      #   ],
      #   timestamp: ~U[2025-12-08 10:00:00Z]
      # }
  """
  @spec comprehensive_health_check(pid() | atom()) :: health_result()
  @doc """
  Executes comprehensive health check.

    iex> PrismaticBlackboard.HealthCheck.comprehensive_health_check("id_1")
    result

    iex> PrismaticBlackboard.HealthCheck.comprehensive_health_check("id_2")
    result

    iex> PrismaticBlackboard.HealthCheck.comprehensive_health_check("id_3")
    result
  """
  def comprehensive_health_check(pid) do
    checks = [
      check_process_alive(pid),
      check_ets_tables(pid),
      check_memory_usage(),
      check_query_system(pid),
      check_circuit_breaker(pid)
    ]

    score = calculate_health_score(checks)
    status = determine_status(score)

    result = %{
      status: status,
      score: score,
      checks: checks,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    # Log health status if degraded or unhealthy
    if status != :healthy do
      Logger.warning("PrismaticBlackboard health check: #{status} (score: #{score})")
    end

    result
  end

  @doc """
  Perform startup health checks.

  Validates that the Blackboard system is ready for operation:
  - ETS tables can be created
  - Memory is available
  - Required modules are loaded

  ## Returns
  - `:ok` if all checks pass
  - `{:error, reason}` if any check fails
  """
  @spec perform_startup_checks() :: :ok | {:error, term()}
  def perform_startup_checks do
    Logger.info("PrismaticBlackboard.HealthCheck: Starting startup checks...")

    checks = [
      {:ets_available, check_ets_available()},
      {:memory_available, check_memory_available()},
      {:modules_loaded, check_modules_loaded()}
    ]

    failed_checks =
      checks
      |> Enum.filter(fn {_name, result} -> result != :ok end)

    case failed_checks do
      [] ->
        Logger.info("PrismaticBlackboard.HealthCheck: All startup checks passed")
        :ok

      failures ->
        reasons = Enum.map(failures, fn {name, {:error, reason}} -> {name, reason} end)

        Logger.error(
          "PrismaticBlackboard.HealthCheck: Startup checks failed: #{inspect(reasons)}"
        )

        {:error, {:startup_checks_failed, reasons}}
    end
  end

  @doc """
  Quick health check - returns simple status without detailed information.

  ## Parameters
  - `pid` - Blackboard PID or registered name

  ## Returns
  - Health status atom: `:healthy`, `:degraded`, or `:unhealthy`
  """
  @spec quick_check(pid() | atom()) :: health_status()
  @doc """
  Executes quick check.

    iex> PrismaticBlackboard.HealthCheck.quick_check("id_1")
    result

    iex> PrismaticBlackboard.HealthCheck.quick_check("id_2")
    result

    iex> PrismaticBlackboard.HealthCheck.quick_check("id_3")
    result
  """
  def quick_check(pid) do
    comprehensive_health_check(pid).status
  end

  # Private check implementations

  defp check_process_alive(pid) when is_atom(pid) do
    case Process.whereis(pid) do
      nil ->
        %{name: :process_alive, status: :fail, details: %{reason: :not_registered}}

      actual_pid ->
        check_process_alive(actual_pid)
    end
  end

  defp check_process_alive(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      %{name: :process_alive, status: :pass, details: %{pid: inspect(pid)}}
    else
      %{name: :process_alive, status: :fail, details: %{reason: :process_dead}}
    end
  end

  defp check_ets_tables(_pid) do
    try do
      # Get all ETS tables and filter for blackboard-related ones
      blackboard_tables =
        :ets.all()
        |> Enum.filter(fn table ->
          table_name = :ets.info(table, :name)
          is_atom(table_name) and String.contains?(Atom.to_string(table_name), "blackboard")
        end)

      table_count = length(blackboard_tables)

      total_memory =
        blackboard_tables
        |> Enum.map(fn table -> :ets.info(table, :memory) * :erlang.system_info(:wordsize) end)
        |> Enum.sum()

      status = if table_count > 0, do: :pass, else: :warn

      %{
        name: :ets_tables,
        status: status,
        details: %{
          table_count: table_count,
          total_memory_bytes: total_memory,
          tables: Enum.map(blackboard_tables, fn t -> :ets.info(t, :name) end)
        }
      }
    rescue
      _ ->
        %{name: :ets_tables, status: :fail, details: %{reason: :ets_error}}
    end
  end

  defp check_memory_usage do
    memory_info = :erlang.memory()
    total = Keyword.get(memory_info, :total, 0)
    processes = Keyword.get(memory_info, :processes, 0)
    ets = Keyword.get(memory_info, :ets, 0)

    # Calculate memory usage percentage (rough estimate based on system limits)
    # Approximate limit
    system_limit = :erlang.system_info(:wordsize) * 1_000_000_000
    usage_percent = Float.round(total / system_limit * 100, 2)

    status =
      cond do
        usage_percent > 90 -> :fail
        usage_percent > 70 -> :warn
        true -> :pass
      end

    %{
      name: :memory_usage,
      status: status,
      details: %{
        total_bytes: total,
        processes_bytes: processes,
        ets_bytes: ets,
        usage_percent: usage_percent
      }
    }
  end

  defp check_query_system(pid) do
    try do
      # Check if query supervisor is running
      query_supervisor_name = :"#{inspect(pid)}_query_supervisor"

      supervisor_status =
        case Process.whereis(query_supervisor_name) do
          nil -> :not_running
          sup_pid when is_pid(sup_pid) -> if Process.alive?(sup_pid), do: :running, else: :dead
        end

      status =
        case supervisor_status do
          :running -> :pass
          # Query system not running is a warning, not failure
          _ -> :warn
        end

      %{
        name: :query_system,
        status: status,
        details: %{
          supervisor_status: supervisor_status
        }
      }
    rescue
      _ ->
        %{name: :query_system, status: :warn, details: %{reason: :check_error}}
    end
  end

  defp check_circuit_breaker(_pid) do
    # Check if circuit breaker module is available and functional
    try do
      # Simple check - verify the module exists
      if Code.ensure_loaded?(PrismaticBlackboard.ProductionErrorHandling) do
        %{
          name: :circuit_breaker,
          status: :pass,
          details: %{module_loaded: true}
        }
      else
        %{
          name: :circuit_breaker,
          status: :warn,
          details: %{module_loaded: false}
        }
      end
    rescue
      _ ->
        %{name: :circuit_breaker, status: :warn, details: %{reason: :check_error}}
    end
  end

  # Startup check helpers

  defp check_ets_available do
    try do
      # Try to create and delete a temporary ETS table
      table = :ets.new(:health_check_test, [:set, :private])
      :ets.delete(table)
      :ok
    rescue
      _ -> {:error, :ets_unavailable}
    end
  end

  defp check_memory_available do
    memory = :erlang.memory(:total)

    # Require at least 50MB available
    if memory > 50_000_000 do
      :ok
    else
      {:error, :insufficient_memory}
    end
  end

  defp check_modules_loaded do
    required_modules = [
      PrismaticBlackboard,
      PrismaticBlackboard.Memory,
      PrismaticBlackboard.Query,
      PrismaticBlackboard.Query.Builder,
      PrismaticBlackboard.ProductionErrorHandling,
      PrismaticBlackboard.Telemetry
    ]

    missing =
      required_modules
      |> Enum.reject(&Code.ensure_loaded?/1)

    case missing do
      [] -> :ok
      _ -> {:error, {:missing_modules, missing}}
    end
  end

  # Score calculation

  defp calculate_health_score(checks) do
    checks
    |> Enum.map(fn check ->
      weight = Map.get(@check_weights, check.name, 10)

      score =
        case check.status do
          :pass -> weight
          :warn -> weight * 0.5
          :fail -> 0
        end

      {weight, score}
    end)
    |> Enum.reduce({0, 0}, fn {weight, score}, {total_weight, total_score} ->
      {total_weight + weight, total_score + score}
    end)
    |> then(fn {total_weight, total_score} ->
      if total_weight > 0 do
        round(total_score / total_weight * 100)
      else
        0
      end
    end)
  end

  defp determine_status(score) do
    cond do
      score >= @healthy_threshold -> :healthy
      score >= @degraded_threshold -> :degraded
      true -> :unhealthy
    end
  end
end
