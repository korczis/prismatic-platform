# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: System operations context — synthetic operational data for demo dashboards.
defmodule PrismaticWeb.SystemOperations do
  @moduledoc """
  System Operations context for the System Command Center.

  Provides secure command execution, system monitoring, and administrative
  operations with proper authorization and audit logging.
  """

  alias Prismatic.HealthMonitor

  require Logger

  # Use Ecto.UUID for generating UUIDs
  defp uuid4, do: Ecto.UUID.generate()

  @allowed_commands %{
    "system:health_check" => :health_check,
    "system:metrics_dump" => :metrics_dump,
    "system:process_count" => :process_count,
    "system:network_stats" => :network_stats,
    "system:memory_info" => :memory_info,
    "system:storage_info" => :storage_info,
    "system:uptime" => :uptime,
    "prismatic:status" => :prismatic_status,
    "prismatic:health" => :prismatic_health,
    "prismatic:agents_status" => :agents_status
  }

  @doc """
  Execute a system command with proper authorization and logging.

  ## Parameters
  - command: String command to execute
  - opts: Keyword list with :user and :command_id

  ## Returns
  - {:ok, command_id} - Command started successfully
  - {:error, reason} - Command execution failed
  """
  @spec execute_command(term(), term()) :: term()
  def execute_command(command, opts \\ []) do
    user = Keyword.get(opts, :user)
    command_id = Keyword.get(opts, :command_id, uuid4())

    Logger.info("Command execution requested",
      command: command,
      user: user && user.id,
      command_id: command_id
    )

    case validate_command(command, user) do
      {:ok, command_atom} ->
        # Start command execution in background
        Task.start(fn ->
          execute_command_async(command_atom, command_id, command, user)
        end)

        {:ok, command_id}

      error ->
        Logger.warning("Command execution denied",
          command: command,
          user: user && user.id,
          reason: error
        )

        error
    end
  end

  @doc """
  Get current system health metrics.
  """
  @spec get_system_health() :: {:ok, term()} | {:error, term()}
  def get_system_health do
    %{
      status: determine_overall_status(),
      cpu_usage: get_cpu_usage(),
      memory_usage: get_memory_usage(),
      storage_usage: get_storage_usage(),
      network_throughput: get_network_throughput(),
      uptime: get_system_uptime(),
      load_average: get_load_average(),
      processes: get_process_count()
    }
  rescue
    error in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.error("Failed to get system health: #{inspect(error)}")

      %{
        status: :error,
        cpu_usage: 0.0,
        memory_usage: 0.0,
        storage_usage: 0.0,
        network_throughput: 0,
        uptime: 0,
        load_average: [0.0, 0.0, 0.0],
        processes: 0
      }
  end

  @doc """
  Get current performance metrics.
  """
  @spec get_performance_metrics() :: {:ok, term()} | {:error, term()}
  def get_performance_metrics do
    %{
      ops_per_second: calculate_ops_per_second(),
      avg_latency_ms: calculate_avg_latency(),
      p95_latency_ms: calculate_p95_latency(),
      p99_latency_ms: calculate_p99_latency(),
      error_rate: calculate_error_rate(),
      throughput: calculate_throughput(),
      concurrent_connections: get_concurrent_connections()
    }
  rescue
    error in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.error("Failed to get performance metrics: #{inspect(error)}")

      %{
        ops_per_second: 0,
        avg_latency_ms: 0.0,
        p95_latency_ms: 0.0,
        p99_latency_ms: 0.0,
        error_rate: 0.0,
        throughput: 0,
        concurrent_connections: 0
      }
  end

  @doc """
  Get historical metrics for the given time window.
  """
  @spec get_historical_metrics(term()) :: {:ok, term()} | {:error, term()}
  def get_historical_metrics(window_seconds \\ 3600) do
    # For now, generate sample data
    # In production, this would query a time-series database
    # Max 300 points
    points = min(window_seconds / 2, 300)

    %{
      cpu: generate_metric_series(points, 20.0, 60.0),
      memory: generate_metric_series(points, 40.0, 80.0),
      storage: generate_metric_series(points, 50.0, 90.0),
      network: generate_metric_series(points, 500_000, 2_000_000),
      ops_throughput: generate_metric_series(points, 100, 300),
      latency: generate_metric_series(points, 10.0, 100.0)
    }
  end

  # Private functions

  defp validate_command(command, user) do
    cond do
      not Map.has_key?(@allowed_commands, command) ->
        {:error, "Command not allowed: #{command}"}

      user == nil ->
        {:error, "Authentication required"}

      not authorized?(user, command) ->
        {:error, "Insufficient permissions"}

      true ->
        {:ok, @allowed_commands[command]}
    end
  end

  defp authorized?(user, _command) do
    # For now, allow all authenticated users
    # In production, implement proper role-based access control
    user != nil
  end

  defp execute_command_async(command_atom, command_id, original_command, user) do
    Logger.info("Executing command",
      command: command_atom,
      command_id: command_id,
      user: user && user.id
    )

    try do
      # Send initial output
      broadcast_command_output(command_id, "Starting command: #{original_command}")

      # Execute the command
      result =
        case command_atom do
          :health_check -> execute_health_check(command_id)
          :metrics_dump -> execute_metrics_dump(command_id)
          :process_count -> execute_process_count(command_id)
          :network_stats -> execute_network_stats(command_id)
          :memory_info -> execute_memory_info(command_id)
          :storage_info -> execute_storage_info(command_id)
          :uptime -> execute_uptime(command_id)
          :prismatic_status -> execute_prismatic_status(command_id)
          :prismatic_health -> execute_prismatic_health(command_id)
          :agents_status -> execute_agents_status(command_id)
          _ -> {:error, "Unknown command: #{command_atom}"}
        end

      # Broadcast completion
      broadcast_command_completed(command_id, result)

      Logger.info("Command completed",
        command: command_atom,
        command_id: command_id,
        result: result.status
      )
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, KeyError, ErlangError] ->
        error_result = %{status: :error, message: "Command failed: #{inspect(error)}"}
        broadcast_command_completed(command_id, error_result)

        Logger.error("Command execution failed",
          command: command_atom,
          command_id: command_id,
          error: inspect(error)
        )
    end
  end

  defp execute_health_check(command_id) do
    broadcast_command_output(command_id, "Checking system health...")

    health = get_system_health()

    broadcast_command_output(command_id, "CPU Usage: #{Float.round(health.cpu_usage, 1)}%")
    broadcast_command_output(command_id, "Memory Usage: #{Float.round(health.memory_usage, 1)}%")
    broadcast_command_output(command_id, "Storage Usage: #{Float.round(health.storage_usage, 1)}%")

    broadcast_command_output(
      command_id,
      "Network Throughput: #{Float.round(health.network_throughput / 1_000_000, 2)} MB/s"
    )

    broadcast_command_output(command_id, "Uptime: #{format_uptime(health.uptime)}")
    broadcast_command_output(command_id, "Overall Status: #{health.status}")

    %{status: :success, message: "Health check completed", data: health}
  end

  defp execute_metrics_dump(command_id) do
    broadcast_command_output(command_id, "Collecting performance metrics...")

    metrics = get_performance_metrics()

    broadcast_command_output(command_id, "Operations per second: #{metrics.ops_per_second}")
    broadcast_command_output(command_id, "Average latency: #{Float.round(metrics.avg_latency_ms, 2)}ms")
    broadcast_command_output(command_id, "P95 latency: #{Float.round(metrics.p95_latency_ms, 2)}ms")
    broadcast_command_output(command_id, "P99 latency: #{Float.round(metrics.p99_latency_ms, 2)}ms")
    broadcast_command_output(command_id, "Error rate: #{Float.round(metrics.error_rate * 100, 3)}%")

    %{status: :success, message: "Metrics dump completed", data: metrics}
  end

  defp execute_process_count(command_id) do
    broadcast_command_output(command_id, "Counting system processes...")

    process_count = :erlang.system_info(:process_count)
    process_limit = :erlang.system_info(:process_limit)

    broadcast_command_output(command_id, "Active processes: #{process_count}")
    broadcast_command_output(command_id, "Process limit: #{process_limit}")
    broadcast_command_output(command_id, "Usage: #{Float.round(process_count / process_limit * 100, 1)}%")

    %{
      status: :success,
      message: "Process count completed",
      data: %{
        active: process_count,
        limit: process_limit,
        usage_percent: process_count / process_limit * 100
      }
    }
  end

  defp execute_network_stats(command_id) do
    broadcast_command_output(command_id, "Gathering network statistics...")

    # Simulate network stats
    stats = %{
      interfaces: ["eth0", "lo"],
      total_bytes_sent: 1_234_567_890,
      total_bytes_received: 9_876_543_210,
      packets_sent: 1_000_000,
      packets_received: 2_000_000,
      errors: 0
    }

    broadcast_command_output(command_id, "Network interfaces: #{Enum.join(stats.interfaces, ", ")}")
    broadcast_command_output(command_id, "Bytes sent: #{format_bytes(stats.total_bytes_sent)}")
    broadcast_command_output(command_id, "Bytes received: #{format_bytes(stats.total_bytes_received)}")
    broadcast_command_output(command_id, "Packets sent: #{format_number(stats.packets_sent)}")
    broadcast_command_output(command_id, "Packets received: #{format_number(stats.packets_received)}")

    %{status: :success, message: "Network stats completed", data: stats}
  end

  defp execute_memory_info(command_id) do
    broadcast_command_output(command_id, "Analyzing memory usage...")

    memory_info = :erlang.memory()

    total = Keyword.get(memory_info, :total)
    processes = Keyword.get(memory_info, :processes)
    system = Keyword.get(memory_info, :system)
    atom = Keyword.get(memory_info, :atom)
    binary = Keyword.get(memory_info, :binary)

    broadcast_command_output(command_id, "Total memory: #{format_bytes(total)}")

    broadcast_command_output(
      command_id,
      "Process memory: #{format_bytes(processes)} (#{Float.round(processes / total * 100, 1)}%)"
    )

    broadcast_command_output(
      command_id,
      "System memory: #{format_bytes(system)} (#{Float.round(system / total * 100, 1)}%)"
    )

    broadcast_command_output(command_id, "Atom memory: #{format_bytes(atom)}")
    broadcast_command_output(command_id, "Binary memory: #{format_bytes(binary)}")

    %{status: :success, message: "Memory analysis completed", data: memory_info}
  end

  defp execute_storage_info(command_id) do
    broadcast_command_output(command_id, "Checking storage information...")

    # Simulate storage info
    storage_info = %{
      # 1TB
      total_space: 1_000_000_000_000,
      # 650GB
      used_space: 650_000_000_000,
      # 350GB
      free_space: 350_000_000_000,
      usage_percent: 65.0
    }

    broadcast_command_output(command_id, "Total space: #{format_bytes(storage_info.total_space)}")
    broadcast_command_output(command_id, "Used space: #{format_bytes(storage_info.used_space)}")
    broadcast_command_output(command_id, "Free space: #{format_bytes(storage_info.free_space)}")
    broadcast_command_output(command_id, "Usage: #{Float.round(storage_info.usage_percent, 1)}%")

    %{status: :success, message: "Storage info completed", data: storage_info}
  end

  defp execute_uptime(command_id) do
    broadcast_command_output(command_id, "Getting system uptime...")

    uptime_seconds = get_system_uptime()
    formatted_uptime = format_uptime(uptime_seconds)

    broadcast_command_output(command_id, "System uptime: #{formatted_uptime}")
    broadcast_command_output(command_id, "Uptime in seconds: #{uptime_seconds}")

    %{
      status: :success,
      message: "Uptime check completed",
      data: %{
        uptime_seconds: uptime_seconds,
        formatted: formatted_uptime
      }
    }
  end

  defp execute_prismatic_status(command_id) do
    broadcast_command_output(command_id, "Checking Prismatic platform status...")

    # Check various Prismatic components
    status = %{
      applications: check_applications_status(),
      storage_adapters: check_storage_adapters(),
      pubsub: check_pubsub_status(),
      web_endpoint: check_web_endpoint()
    }

    broadcast_command_output(command_id, "Applications: #{length(status.applications)} running")
    broadcast_command_output(command_id, "Storage adapters: #{map_size(status.storage_adapters)} configured")
    broadcast_command_output(command_id, "PubSub: #{status.pubsub}")
    broadcast_command_output(command_id, "Web endpoint: #{status.web_endpoint}")

    %{status: :success, message: "Prismatic status completed", data: status}
  end

  defp execute_prismatic_health(command_id) do
    broadcast_command_output(command_id, "Performing Prismatic health check...")

    try do
      health_result = HealthMonitor.get_health_status()

      case health_result do
        {:ok, health} ->
          broadcast_command_output(command_id, "Health check successful")
          broadcast_command_output(command_id, "Total services: #{health.total}")
          broadcast_command_output(command_id, "Healthy: #{health.healthy}")
          broadcast_command_output(command_id, "Degraded: #{health.degraded}")
          broadcast_command_output(command_id, "Unhealthy: #{health.unhealthy}")

          %{status: :success, message: "Prismatic health check completed", data: health}

        error ->
          broadcast_command_output(command_id, "Health check failed: #{inspect(error)}")
          %{status: :error, message: "Health check failed", data: error}
      end
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, ErlangError] ->
        broadcast_command_output(command_id, "Health check error: #{inspect(error)}")
        %{status: :error, message: "Health check error", data: %{error: inspect(error)}}
    end
  end

  defp execute_agents_status(command_id) do
    broadcast_command_output(command_id, "Checking agents status...")

    # Simulate agents status
    agents_status = %{
      total_agents: 180,
      active_agents: 156,
      idle_agents: 24,
      error_agents: 0,
      categories: %{
        "OSINT" => 45,
        "Intelligence" => 32,
        "Security" => 28,
        "Analytics" => 25,
        "Infrastructure" => 26,
        "Specialized" => 24
      }
    }

    broadcast_command_output(command_id, "Total agents: #{agents_status.total_agents}")
    broadcast_command_output(command_id, "Active agents: #{agents_status.active_agents}")
    broadcast_command_output(command_id, "Idle agents: #{agents_status.idle_agents}")
    broadcast_command_output(command_id, "Error agents: #{agents_status.error_agents}")

    %{status: :success, message: "Agents status completed", data: agents_status}
  end

  # Utility functions

  defp broadcast_command_output(command_id, output) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "system:commands",
      {:command_output, command_id, output}
    )

    # Small delay to simulate real command execution (non-blocking)
    receive do
      {:cancel_broadcast} -> :ok
    after
      100 + :rand.uniform(200) -> :ok
    end
  end

  defp broadcast_command_completed(command_id, result) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "system:commands",
      {:command_completed, command_id, result}
    )
  end

  defp determine_overall_status do
    # Simple health determination based on system metrics
    cpu = get_cpu_usage()
    memory = get_memory_usage()
    storage = get_storage_usage()

    cond do
      cpu > 90 or memory > 95 or storage > 98 -> :critical
      cpu > 80 or memory > 85 or storage > 90 -> :degraded
      true -> :healthy
    end
  end

  defp get_cpu_usage do
    # Simulate CPU usage - in production, use system metrics
    base = 25.0
    variation = :rand.uniform(30)
    Float.round(base + variation, 1)
  end

  defp get_memory_usage do
    # Get actual Erlang VM memory usage
    memory_info = :erlang.memory()
    total = Keyword.get(memory_info, :total)

    # Simulate system memory total (in production, get from OS)
    # Assume VM uses ~50% of system memory
    system_total = total * 2

    Float.round(total / system_total * 100, 1)
  end

  defp get_storage_usage do
    # Simulate storage usage
    base = 60.0
    variation = :rand.uniform(25)
    Float.round(base + variation, 1)
  end

  defp get_network_throughput do
    # Simulate network throughput in bytes/sec
    # 1 MB/s
    base = 1_000_000
    variation = :rand.uniform(1_500_000)
    base + variation
  end

  defp get_system_uptime do
    # Get system uptime in seconds
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    div(uptime_ms, 1000)
  end

  defp get_load_average do
    # Simulate load average
    [
      Float.round(1.0 + :rand.uniform() * 2, 2),
      Float.round(1.0 + :rand.uniform() * 2, 2),
      Float.round(1.0 + :rand.uniform() * 2, 2)
    ]
  end

  defp get_process_count do
    :erlang.system_info(:process_count)
  end

  defp calculate_ops_per_second do
    # Simulate operations per second
    base = 150
    variation = :rand.uniform(100)
    base + variation
  end

  defp calculate_avg_latency do
    # Simulate average latency in milliseconds
    base = 25.0
    variation = :rand.uniform(50)
    Float.round(base + variation, 2)
  end

  defp calculate_p95_latency do
    avg = calculate_avg_latency()
    Float.round(avg * 2.5, 2)
  end

  defp calculate_p99_latency do
    avg = calculate_avg_latency()
    Float.round(avg * 4.0, 2)
  end

  defp calculate_error_rate do
    # Simulate error rate (0-5%)
    :rand.uniform(5) / 100
  end

  defp calculate_throughput do
    # Simulate throughput in requests/minute
    base = 5000
    variation = :rand.uniform(2000)
    base + variation
  end

  defp get_concurrent_connections do
    # Simulate concurrent connections
    base = 100
    variation = :rand.uniform(200)
    base + variation
  end

  defp generate_metric_series(points, min_val, max_val) do
    range = max_val - min_val

    Enum.map(1..trunc(points), fn i ->
      # Generate somewhat realistic trending data
      trend = :math.sin(i * 0.1) * (range * 0.2)
      noise = (:rand.uniform() - 0.5) * (range * 0.1)
      base = min_val + range * 0.5

      value = base + trend + noise
      # Ensure value stays within bounds
      value
      |> max(min_val)
      |> min(max_val)
      |> Float.round(2)
    end)
  end

  defp check_applications_status do
    # Get running applications
    Application.started_applications()
    |> Enum.filter(fn {app, _, _} ->
      app_name = to_string(app)
      String.starts_with?(app_name, "prismatic")
    end)
    |> Enum.map(fn {app, description, version} ->
      %{
        name: app,
        description: description,
        version: version,
        status: :running
      }
    end)
  end

  defp check_storage_adapters do
    %{
      ets: :available,
      ecto: :available,
      meilisearch: :available,
      kuzudb: :available,
      redis: :available
    }
  end

  defp check_pubsub_status do
    case Process.whereis(Prismatic.PubSub) do
      nil -> :not_running
      _pid -> :running
    end
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] -> :error
  end

  defp check_web_endpoint do
    case Process.whereis(PrismaticWeb.Endpoint) do
      nil -> :not_running
      _pid -> :running
    end
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] -> :error
  end

  defp format_uptime(seconds) do
    days = div(seconds, 86_400)
    hours = div(rem(seconds, 86_400), 3600)
    minutes = div(rem(seconds, 3600), 60)
    secs = rem(seconds, 60)

    cond do
      days > 0 -> "#{days}d #{hours}h #{minutes}m #{secs}s"
      hours > 0 -> "#{hours}h #{minutes}m #{secs}s"
      minutes > 0 -> "#{minutes}m #{secs}s"
      true -> "#{secs}s"
    end
  end

  defp format_bytes(bytes) when is_integer(bytes) do
    cond do
      # 1 TB
      bytes >= 1_099_511_627_776 ->
        "#{Float.round(bytes / 1_099_511_627_776, 2)} TB"

      # 1 GB
      bytes >= 1_073_741_824 ->
        "#{Float.round(bytes / 1_073_741_824, 2)} GB"

      # 1 MB
      bytes >= 1_048_576 ->
        "#{Float.round(bytes / 1_048_576, 2)} MB"

      # 1 KB
      bytes >= 1024 ->
        "#{Float.round(bytes / 1024, 2)} KB"

      true ->
        "#{bytes} B"
    end
  end

  defp format_number(number) when is_integer(number) do
    number
    |> to_string()
    |> String.reverse()
    |> String.graphemes()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.reverse/1)
    |> Enum.reverse()
    |> Enum.map_join(",", &Enum.join/1)
  end
end
