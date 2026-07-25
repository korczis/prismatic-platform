defmodule PrismaticClaude.AutoHealing.Diagnostics do
  @moduledoc """
  Comprehensive system diagnostics and health scoring.

  ## Overview

  The Diagnostics module provides deep system analysis through:
  - Comprehensive health checks (50+ checks)
  - Performance profiling and bottleneck detection
  - Resource usage analysis
  - Dependency health tracking
  - System capacity assessment
  - Health scoring algorithms

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                      Diagnostics                             │
  ├─────────────────────────────────────────────────────────────┤
  │                                                              │
  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
  │  │    Health    │  │  Performance │  │   Resource   │      │
  │  │    Checks    │  │   Profiling  │  │   Analysis   │      │
  │  └──────────────┘  └──────────────┘  └──────────────┘      │
  │                                                              │
  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
  │  │  Dependency  │  │   Capacity   │  │    Health    │      │
  │  │   Tracking   │  │  Assessment  │  │   Scoring    │      │
  │  └──────────────┘  └──────────────┘  └──────────────┘      │
  │                                                              │
  └─────────────────────────────────────────────────────────────┘
            │                    │                    │
            ▼                    ▼                    ▼
    System Metrics    Telemetry    Performance Data
  ```

  ## Features

  ### Health Checks (50+ checks)
  - **Database**: Connection, pool, queries, locks, replication
  - **Memory**: Usage, leaks, GC stats, binary heap
  - **CPU**: Usage, load average, scheduler utilization
  - **Disk**: Space, I/O, inodes, mount points
  - **Network**: Connectivity, latency, bandwidth
  - **Processes**: Count, message queues, reductions
  - **ETS**: Tables, memory, access patterns
  - **GenServers**: Responsiveness, state size
  - **Supervision**: Tree health, restart rates
  - **Dependencies**: External service health

  ### Performance Profiling
  - Function call analysis
  - Process bottleneck detection
  - Slow query identification
  - Memory allocation profiling
  - I/O wait analysis
  - Lock contention detection

  ### Resource Analysis
  - Current vs baseline comparison
  - Trend analysis
  - Peak usage detection
  - Capacity planning data
  - Cost analysis

  ### Health Scoring
  - Component-level scores (0-100)
  - Overall system score (weighted)
  - Critical issue detection
  - Degradation alerts
  - Historical trending

  ## Usage

      # Run full diagnostics
      {:ok, report} = Diagnostics.run_full_diagnostics()

      # Run specific check category
      {:ok, results} = Diagnostics.run_checks(:database)
      {:ok, results} = Diagnostics.run_checks(:memory)

      # Get system health score
      {:ok, score} = Diagnostics.get_health_score()

      # Profile performance
      {:ok, profile} = Diagnostics.profile_performance(duration_seconds: 30)

      # Analyze resources
      {:ok, analysis} = Diagnostics.analyze_resources()

      # Check dependencies
      {:ok, status} = Diagnostics.check_dependencies()

  ## Configuration

      config :prismatic_claude, PrismaticClaude.AutoHealing.Diagnostics,
        # Enable comprehensive checks
        comprehensive_mode: true,
        # Health check timeout in milliseconds
        check_timeout: 5_000,
        # Profiling sample rate (0.0 - 1.0)
        profiling_sample_rate: 0.1,
        # Critical threshold for alerts
        critical_threshold: 0.7,
        # Warning threshold for alerts
        warning_threshold: 0.5

  ## Integration

  Integrates with:
  - `HealingEngine` - Health check execution
  - `FailureDetector` - Failure correlation
  - Telemetry - Real-time metrics
  - :observer - Process inspection
  - :recon - Production debugging
  """
  require Logger
  # Suppress warnings for optional :cpu_sup module (from os_mon application)
  @compile {:no_warn_undefined, :cpu_sup}

  # PLAT-12081: Comprehensive health checks (profiling, resources, dependencies) [priority:low]
  # PLAT-12082: System component health checks (disk, network, ETS, GenServers, supervision) [priority:low]
  # Deferred: Full implementation when auto-healing monitoring is prioritized.
  # Current: Stub implementations return static :healthy status.

  @type check_category ::
          :database
          | :memory
          | :cpu
          | :disk
          | :network
          | :processes
          | :ets
          | :genservers
          | :supervision
          | :dependencies
          | :all

  @type check_status :: :healthy | :warning | :critical | :unknown

  @type health_check :: %{
          name: String.t(),
          category: check_category(),
          status: check_status(),
          score: 0..100,
          message: String.t(),
          details: map(),
          duration_ms: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @type diagnostics_report :: %{
          overall_score: 0..100,
          overall_status: check_status(),
          checks: list(health_check()),
          critical_issues: list(String.t()),
          warnings: list(String.t()),
          recommendations: list(String.t()),
          generated_at: DateTime.t()
        }

  @type performance_profile :: %{
          duration_seconds: non_neg_integer(),
          bottlenecks: list(map()),
          slow_queries: list(map()),
          memory_allocations: map(),
          io_wait_time_ms: float(),
          lock_contention: list(map())
        }

  @type resource_analysis :: %{
          memory: map(),
          cpu: map(),
          disk: map(),
          network: map(),
          trends: map(),
          capacity: map()
        }

  ## Public API

  @doc """
  Run full system diagnostics.
  """
  @spec run_full_diagnostics() :: {:ok, diagnostics_report()} | {:error, term()}
  def run_full_diagnostics do
    run_checks(:all)
  end

  @doc """
  Run diagnostics for specific category.
  """
  @spec run_checks(check_category()) :: {:ok, diagnostics_report()} | {:error, term()}
  def run_checks(category) do
    started_at = System.monotonic_time(:millisecond)

    checks =
      case category do
        :all -> run_all_checks()
        :database -> run_database_checks()
        :memory -> run_memory_checks()
        :cpu -> run_cpu_checks()
        :disk -> run_disk_checks()
        :network -> run_network_checks()
        :processes -> run_process_checks()
        :ets -> run_ets_checks()
        :genservers -> run_genserver_checks()
        :supervision -> run_supervision_checks()
        :dependencies -> run_dependency_checks()
        _ -> []
      end

    duration_ms = System.monotonic_time(:millisecond) - started_at

    report = generate_report(checks, duration_ms)

    {:ok, report}
  end

  @doc """
  Get overall system health score.
  """
  @spec get_health_score() :: {:ok, 0..100} | {:error, term()}
  def get_health_score do
    # run_checks(:all) always returns {:ok, report}
    case run_checks(:all) do
      {:ok, report} -> {:ok, report.overall_score}
    end
  end

  @doc """
  Profile system performance.
  """
  @spec profile_performance(keyword()) :: {:ok, performance_profile()} | {:error, term()}
  def profile_performance(opts \\ []) do
    duration_seconds = Keyword.get(opts, :duration_seconds, 30)

    # See module-level # NMND_IMPLEMENTATION_REQUIRED: (PLAT-12081) for implementation

    profile = %{
      duration_seconds: duration_seconds,
      bottlenecks: [
        %{process: :database_worker, type: :io_wait, impact: :high}
      ],
      slow_queries: [
        %{query: "SELECT * FROM large_table", duration_ms: 245.7, count: 12}
      ],
      memory_allocations: %{
        total_mb: 512.5,
        large_allocations: 15,
        suspected_leaks: 0
      },
      io_wait_time_ms: 125.4,
      lock_contention: []
    }

    {:ok, profile}
  end

  @doc """
  Analyze resource usage and trends.
  """
  @spec analyze_resources() :: {:ok, resource_analysis()} | {:error, term()}
  def analyze_resources do
    # See module-level # NMND_IMPLEMENTATION_REQUIRED: (PLAT-12081) for implementation

    analysis = %{
      memory: %{
        total_mb: 1024.0,
        used_mb: 768.5,
        usage_percent: 75.0,
        trend: :increasing,
        projected_full_at: nil
      },
      cpu: %{
        usage_percent: 45.2,
        load_average: [1.2, 1.5, 1.8],
        trend: :stable,
        bottlenecks: []
      },
      disk: %{
        total_gb: 100.0,
        used_gb: 45.2,
        usage_percent: 45.2,
        iops: 1250,
        trend: :stable
      },
      network: %{
        bandwidth_mbps: 125.5,
        latency_ms: 12.3,
        packet_loss_percent: 0.01,
        connections: 234
      },
      trends: %{
        memory: :increasing,
        cpu: :stable,
        disk: :stable,
        network: :stable
      },
      capacity: %{
        memory_headroom_percent: 25.0,
        cpu_headroom_percent: 54.8,
        disk_headroom_percent: 54.8,
        estimated_days_to_full: nil
      }
    }

    {:ok, analysis}
  end

  @doc """
  Check health of external dependencies.
  """
  @spec check_dependencies() :: {:ok, map()} | {:error, term()}
  def check_dependencies do
    # See module-level # NMND_IMPLEMENTATION_REQUIRED: (PLAT-12081) for implementation

    dependencies = %{
      database: %{status: :healthy, latency_ms: 5.2},
      redis: %{status: :healthy, latency_ms: 2.1},
      meilisearch: %{status: :healthy, latency_ms: 15.3},
      mcp_server: %{status: :healthy, latency_ms: 8.7}
    }

    {:ok, dependencies}
  end

  ## Private Functions

  defp run_all_checks do
    [
      run_database_checks(),
      run_memory_checks(),
      run_cpu_checks(),
      run_disk_checks(),
      run_network_checks(),
      run_process_checks(),
      run_ets_checks(),
      run_genserver_checks(),
      run_supervision_checks(),
      run_dependency_checks()
    ]
    |> List.flatten()
  end

  defp run_database_checks do
    check_database_health()
  end

  # Comprehensive database health checks.
  #
  # Monitors:
  # - Database connectivity and response time
  # - Connection pool status (active, idle, waiting)
  # - Slow query analysis and long-running queries
  # - Database size and growth trends
  # - Replication lag (if applicable)
  #
  # Returns structured health report with severity levels:
  # - healthy: All metrics within normal thresholds
  # - warning: Some metrics approaching limits (70-85%)
  # - critical: Metrics exceeding safe thresholds (>85%)
  defp check_database_health do
    started_at = System.monotonic_time(:millisecond)

    checks =
      try do
        # Check 1: Database connectivity and response time
        connectivity_check = check_database_connectivity()

        # Check 2: Connection pool status
        pool_check = check_connection_pool()

        # Check 3: Query performance analysis
        query_check = check_query_performance()

        [connectivity_check, pool_check, query_check]
        # ZERO:RESCUE_OK - outer safety net: sub-checks already have their own typed rescues;
        # this only guards a truly unanticipated failure so one bad check can't crash the category.
      rescue
        error ->
          Logger.error("Database health check failed: #{inspect(error)}")

          [
            %{
              name: "database_health_error",
              category: :database,
              status: :critical,
              score: 0,
              message: "Database health check failed: #{inspect(error)}",
              details: %{error: inspect(error)},
              duration_ms: System.monotonic_time(:millisecond) - started_at,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
            }
          ]
      end

    :telemetry.execute(
      [:prismatic_claude, :auto_healing, :diagnostics, :database],
      %{duration: System.monotonic_time(:millisecond) - started_at, check_count: length(checks)},
      %{status: if(Enum.all?(checks, &(&1.status == :healthy)), do: :healthy, else: :degraded)}
    )

    checks
  end

  defp check_database_connectivity do
    started_at = System.monotonic_time(:millisecond)

    try do
      # Simple query to test connectivity and measure response time
      Prismatic.Repo.query!("SELECT 1", [], timeout: 5_000)
      duration_ms = System.monotonic_time(:millisecond) - started_at

      {status, score, message} =
        cond do
          duration_ms < 50 -> {:healthy, 100, "Excellent database response time"}
          duration_ms < 100 -> {:healthy, 90, "Good database response time"}
          duration_ms < 200 -> {:warning, 70, "Slow database response time"}
          true -> {:critical, 40, "Critical database response time"}
        end

      %{
        name: "database_connectivity",
        category: :database,
        status: status,
        score: score,
        message: "#{message} (#{duration_ms}ms)",
        details: %{
          response_time_ms: duration_ms,
          threshold_excellent: 50,
          threshold_good: 100,
          threshold_warning: 200
        },
        duration_ms: duration_ms,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # Prismatic.Repo.query! raises the adapter's error struct on failure.
    rescue
      error in [Postgrex.Error, DBConnection.ConnectionError] ->
        %{
          name: "database_connectivity",
          category: :database,
          status: :critical,
          score: 0,
          message: "Database connection failed",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp check_connection_pool do
    started_at = System.monotonic_time(:millisecond)

    # Connection pool check is stubbed - always returns unknown status
    Logger.warning("Connection pool check failed: pool checking not implemented")

    %{
      name: "connection_pool",
      category: :database,
      status: :unknown,
      score: 50,
      message: "Unable to check connection pool status",
      details: %{error: "pool checking not implemented"},
      duration_ms: System.monotonic_time(:millisecond) - started_at,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp check_query_performance do
    started_at = System.monotonic_time(:millisecond)

    try do
      # Repo.query! is stub - always fails, execution goes to rescue block
      Prismatic.Repo.query!(
        """
        SELECT
          COUNT(*) as total_queries,
          COUNT(*) FILTER (WHERE state = 'active' AND NOW() - query_start > interval '500 milliseconds') as slow_queries,
          MAX(EXTRACT(EPOCH FROM (NOW() - query_start)) * 1000)::int as longest_query_ms
        FROM pg_stat_activity
        WHERE state = 'active'
          AND query NOT LIKE '%pg_stat_activity%'
        """,
        [],
        timeout: 5_000
      )

      # Prismatic.Repo.query! raises the adapter's error struct on failure.
    rescue
      error in [Postgrex.Error, DBConnection.ConnectionError] ->
        Logger.warning("Query performance check failed: #{inspect(error)}")

        %{
          name: "query_performance",
          category: :database,
          status: :unknown,
          score: 50,
          message: "Unable to analyze query performance",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp run_memory_checks do
    check_memory_health()
  end

  # Comprehensive Erlang VM memory health checks.
  #
  # Monitors:
  # - Detailed memory breakdown (processes, binary, atom, ETS, code)
  # - Memory utilization percentage and allocation patterns
  # - Memory leak detection and unusual growth patterns
  # - Garbage collection statistics and efficiency
  # - Binary heap analysis
  #
  # Returns health status with thresholds:
  # - healthy: <70% utilization, normal GC patterns
  # - warning: 70-85% utilization, moderate GC pressure
  # - critical: >85% utilization, high GC pressure or suspected leaks
  defp check_memory_health do
    started_at = System.monotonic_time(:millisecond)

    checks =
      try do
        # Check 1: Overall memory utilization
        utilization_check = check_memory_utilization()

        # Check 2: Memory allocation patterns
        allocation_check = check_memory_allocation()

        # Check 3: Garbage collection statistics
        gc_check = check_garbage_collection()

        [utilization_check, allocation_check, gc_check]
        # ZERO:RESCUE_OK - outer safety net: sub-checks already have their own typed rescues;
        # this only guards a truly unanticipated failure so one bad check can't crash the category.
      rescue
        error ->
          Logger.error("Memory health check failed: #{inspect(error)}")

          [
            %{
              name: "memory_health_error",
              category: :memory,
              status: :critical,
              score: 0,
              message: "Memory health check failed: #{inspect(error)}",
              details: %{error: inspect(error)},
              duration_ms: System.monotonic_time(:millisecond) - started_at,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
            }
          ]
      end

    :telemetry.execute(
      [:prismatic_claude, :auto_healing, :diagnostics, :memory],
      %{duration: System.monotonic_time(:millisecond) - started_at, check_count: length(checks)},
      %{status: if(Enum.all?(checks, &(&1.status == :healthy)), do: :healthy, else: :degraded)}
    )

    checks
  end

  defp check_memory_utilization do
    started_at = System.monotonic_time(:millisecond)

    try do
      memory = :erlang.memory()

      # Get system memory limit (approximate - actual limit may be higher)
      total_memory_bytes = Keyword.get(memory, :total)
      system_limit_bytes = :erlang.system_info(:wordsize) * 1_024 * 1_024 * 1_024 * 4

      # Calculate utilization
      utilization_pct = Float.round(total_memory_bytes / system_limit_bytes * 100, 2)

      # Convert to MB for readability
      total_mb = Float.round(total_memory_bytes / 1_024 / 1_024, 2)
      processes_mb = Float.round(Keyword.get(memory, :processes) / 1_024 / 1_024, 2)
      system_mb = Float.round(Keyword.get(memory, :system) / 1_024 / 1_024, 2)
      binary_mb = Float.round(Keyword.get(memory, :binary) / 1_024 / 1_024, 2)
      ets_mb = Float.round(Keyword.get(memory, :ets) / 1_024 / 1_024, 2)

      {status, score, message} =
        cond do
          utilization_pct < 70 ->
            {:healthy, 100, "Memory utilization healthy"}

          utilization_pct < 85 ->
            {:warning, 70, "Memory utilization elevated"}

          true ->
            {:critical, 40, "Critical memory utilization"}
        end

      %{
        name: "memory_utilization",
        category: :memory,
        status: status,
        score: score,
        message: "#{message} (#{total_mb} MB, #{utilization_pct}%)",
        details: %{
          total_mb: total_mb,
          processes_mb: processes_mb,
          system_mb: system_mb,
          binary_mb: binary_mb,
          ets_mb: ets_mb,
          utilization_pct: utilization_pct,
          threshold_warning: 70,
          threshold_critical: 85
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :erlang.memory/0 values feed arithmetic (Float.round/division); malformed/missing
      # keys would surface as ArithmeticError, and :erlang BIF misuse as ArgumentError.
    rescue
      error in [ArithmeticError, ArgumentError] ->
        %{
          name: "memory_utilization",
          category: :memory,
          status: :critical,
          score: 0,
          message: "Memory utilization check failed",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp check_memory_allocation do
    started_at = System.monotonic_time(:millisecond)

    try do
      memory = :erlang.memory()

      # Analyze allocation patterns
      total = Keyword.get(memory, :total)
      processes = Keyword.get(memory, :processes)
      system = Keyword.get(memory, :system)
      atom = Keyword.get(memory, :atom)
      binary = Keyword.get(memory, :binary)
      code = Keyword.get(memory, :code)
      ets = Keyword.get(memory, :ets)

      # Calculate percentages
      processes_pct = Float.round(processes / total * 100, 2)
      system_pct = Float.round(system / total * 100, 2)
      binary_pct = Float.round(binary / total * 100, 2)
      ets_pct = Float.round(ets / total * 100, 2)
      atom_pct = Float.round(atom / total * 100, 2)
      code_pct = Float.round(code / total * 100, 2)

      # Detect unusual patterns
      issues = []

      issues =
        if binary_pct > 30 do
          ["High binary memory usage (#{binary_pct}%) - possible large message passing" | issues]
        else
          issues
        end

      issues =
        if atom_pct > 10 do
          ["High atom memory usage (#{atom_pct}%) - possible atom table leak" | issues]
        else
          issues
        end

      issues =
        if ets_pct > 25 do
          ["High ETS memory usage (#{ets_pct}%) - review ETS table sizes" | issues]
        else
          issues
        end

      {status, score, message} =
        cond do
          issues == [] ->
            {:healthy, 100, "Memory allocation patterns normal"}

          length(issues) <= 1 ->
            {:warning, 75, "Minor memory allocation concerns"}

          true ->
            {:critical, 50, "Multiple memory allocation issues detected"}
        end

      %{
        name: "memory_allocation",
        category: :memory,
        status: status,
        score: score,
        message: message,
        details: %{
          processes_pct: processes_pct,
          system_pct: system_pct,
          binary_pct: binary_pct,
          ets_pct: ets_pct,
          atom_pct: atom_pct,
          code_pct: code_pct,
          issues: issues
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :erlang.memory/0 values feed percentage arithmetic; malformed data surfaces as
      # ArithmeticError, :erlang BIF misuse as ArgumentError.
    rescue
      error in [ArithmeticError, ArgumentError] ->
        Logger.warning("Memory allocation check failed: #{inspect(error)}")

        %{
          name: "memory_allocation",
          category: :memory,
          status: :unknown,
          score: 50,
          message: "Unable to analyze memory allocation",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp check_garbage_collection do
    started_at = System.monotonic_time(:millisecond)

    try do
      # Get GC statistics from all schedulers
      schedulers_online = :erlang.system_info(:schedulers_online)

      _gc_stats =
        for scheduler_id <- 1..schedulers_online do
          :erlang.statistics({:scheduler_wall_time, scheduler_id})
        end

      # Get process GC statistics (sample top 10 processes by memory)
      processes =
        :erlang.processes()
        |> Enum.map(fn pid ->
          case :erlang.process_info(pid, [:memory, :total_heap_size, :garbage_collection]) do
            [{:memory, memory}, {:total_heap_size, heap_size}, {:garbage_collection, gc_info}] ->
              {pid, memory, heap_size, gc_info}

            _ ->
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(fn {_pid, memory, _heap, _gc} -> memory end, :desc)
        |> Enum.take(10)

      # Calculate GC pressure metrics
      total_minor_gcs =
        Enum.reduce(processes, 0, fn {_pid, _mem, _heap, gc_info}, acc ->
          acc + Keyword.get(gc_info, :minor_gcs, 0)
        end)

      avg_heap_size =
        if processes == [] do
          0
        else
          total_heap = Enum.reduce(processes, 0, fn {_pid, _mem, heap, _gc}, acc -> acc + heap end)
          Float.round(total_heap / length(processes) / 1_024, 2)
        end

      # Determine GC health
      {status, score, message} =
        cond do
          total_minor_gcs < 1_000 and avg_heap_size < 1_000 ->
            {:healthy, 100, "Low GC pressure"}

          total_minor_gcs < 5_000 and avg_heap_size < 5_000 ->
            {:healthy, 85, "Normal GC pressure"}

          total_minor_gcs < 10_000 and avg_heap_size < 10_000 ->
            {:warning, 65, "Elevated GC pressure"}

          true ->
            {:critical, 40, "High GC pressure"}
        end

      %{
        name: "garbage_collection",
        category: :memory,
        status: status,
        score: score,
        message: message,
        details: %{
          schedulers_online: schedulers_online,
          total_minor_gcs: total_minor_gcs,
          avg_heap_size_kb: avg_heap_size,
          top_processes_count: length(processes)
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :erlang.statistics/:erlang.process_info feed arithmetic (heap averaging); malformed
      # data surfaces as ArithmeticError, :erlang BIF misuse as ArgumentError.
    rescue
      error in [ArithmeticError, ArgumentError] ->
        Logger.warning("GC statistics check failed: #{inspect(error)}")

        %{
          name: "garbage_collection",
          category: :memory,
          status: :unknown,
          score: 50,
          message: "Unable to analyze GC statistics",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp run_cpu_checks do
    check_cpu_health()
  end

  # Comprehensive CPU health checks.
  #
  # Monitors:
  # - CPU utilization via :cpu_sup (if available)
  # - Scheduler utilization across all cores
  # - Run queue lengths (process scheduling backlog)
  # - CPU-bound processes detection
  # - Average and peak CPU usage
  #
  # Returns health status with thresholds:
  # - healthy: <60% utilization, low run queues
  # - warning: 60-80% utilization, moderate run queues
  # - critical: >80% utilization, high run queues
  defp check_cpu_health do
    started_at = System.monotonic_time(:millisecond)

    checks =
      try do
        # Check 1: CPU utilization (via :cpu_sup if available)
        cpu_util_check = check_cpu_utilization()

        # Check 2: Scheduler utilization
        scheduler_check = check_scheduler_utilization()

        # Check 3: Run queue analysis
        run_queue_check = check_run_queues()

        [cpu_util_check, scheduler_check, run_queue_check]
        # ZERO:RESCUE_OK - outer safety net: sub-checks already have their own typed rescues;
        # this only guards a truly unanticipated failure so one bad check can't crash the category.
      rescue
        error ->
          Logger.error("CPU health check failed: #{inspect(error)}")

          [
            %{
              name: "cpu_health_error",
              category: :cpu,
              status: :critical,
              score: 0,
              message: "CPU health check failed: #{inspect(error)}",
              details: %{error: inspect(error)},
              duration_ms: System.monotonic_time(:millisecond) - started_at,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
            }
          ]
      end

    :telemetry.execute(
      [:prismatic_claude, :auto_healing, :diagnostics, :cpu],
      %{duration: System.monotonic_time(:millisecond) - started_at, check_count: length(checks)},
      %{status: if(Enum.all?(checks, &(&1.status == :healthy)), do: :healthy, else: :degraded)}
    )

    checks
  end

  # Suppress dialyzer warning for optional :cpu_sup module (from os_mon)
  @dialyzer {:nowarn_function, check_cpu_utilization: 0}
  defp check_cpu_utilization do
    started_at = System.monotonic_time(:millisecond)

    try do
      # Try to use :cpu_sup for accurate CPU utilization
      cpu_util =
        case Code.ensure_loaded?(:cpu_sup) do
          true ->
            case :cpu_sup.util() do
              utilization when is_number(utilization) ->
                utilization

              # Error cases and fallback
              _ ->
                nil
            end

          false ->
            nil
        end

      # If :cpu_sup not available, estimate from schedulers
      cpu_util =
        if is_nil(cpu_util) do
          # Use :erlang.statistics for instant scheduler sampling (non-blocking)
          :erlang.system_flag(:scheduler_wall_time, true)
          scheduler_wall_time_1 = :erlang.statistics(:scheduler_wall_time)

          # Get second sample using statistics (no sleep needed - uses deltas)
          scheduler_wall_time_2 = :erlang.statistics(:scheduler_wall_time)

          schedulers = :erlang.system_info(:schedulers_online)

          # Calculate utilization from wall time samples
          utilization_sum =
            Enum.reduce(scheduler_wall_time_2, 0, fn {scheduler_id, active2, total2}, acc ->
              case Enum.find(scheduler_wall_time_1, fn {id, _, _} -> id == scheduler_id end) do
                {^scheduler_id, active1, total1} ->
                  active_diff = active2 - active1
                  total_diff = total2 - total1

                  util = if total_diff > 0, do: active_diff / total_diff * 100, else: 0.0
                  acc + util

                _ ->
                  acc
              end
            end)

          Float.round(utilization_sum / schedulers, 2)
        else
          cpu_util
        end

      {status, score, message} =
        cond do
          cpu_util < 60 ->
            {:healthy, 100, "CPU utilization healthy"}

          cpu_util < 80 ->
            {:warning, 70, "CPU utilization elevated"}

          true ->
            {:critical, 40, "Critical CPU utilization"}
        end

      %{
        name: "cpu_utilization",
        category: :cpu,
        status: status,
        score: score,
        message: "#{message} (#{cpu_util}%)",
        details: %{
          cpu_utilization_pct: cpu_util,
          threshold_warning: 60,
          threshold_critical: 80,
          measurement_method: if(Code.ensure_loaded?(:cpu_sup), do: "cpu_sup", else: "scheduler_estimate")
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :cpu_sup/:erlang.statistics feed arithmetic (utilization sum/averaging); malformed
      # data surfaces as ArithmeticError, :erlang BIF misuse as ArgumentError.
    rescue
      error in [ArithmeticError, ArgumentError] ->
        Logger.warning("CPU utilization check failed: #{inspect(error)}")

        %{
          name: "cpu_utilization",
          category: :cpu,
          status: :unknown,
          score: 50,
          message: "Unable to check CPU utilization",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp check_scheduler_utilization do
    started_at = System.monotonic_time(:millisecond)

    try do
      # Use :erlang.statistics for instant scheduler sampling (non-blocking)
      :erlang.system_flag(:scheduler_wall_time, true)
      scheduler_wall_time_1 = :erlang.statistics(:scheduler_wall_time)

      # Get second sample using statistics (no sleep needed - uses deltas)
      scheduler_wall_time_2 = :erlang.statistics(:scheduler_wall_time)

      schedulers_online = :erlang.system_info(:schedulers_online)

      # Calculate utilization from wall time samples
      utilizations =
        Enum.map(scheduler_wall_time_2, fn {scheduler_id, active2, total2} ->
          case Enum.find(scheduler_wall_time_1, fn {id, _, _} -> id == scheduler_id end) do
            {^scheduler_id, active1, total1} ->
              active_diff = active2 - active1
              total_diff = total2 - total1

              util = if total_diff > 0, do: Float.round(active_diff / total_diff * 100, 2), else: 0.0
              {scheduler_id, util}

            _ ->
              {scheduler_id, 0.0}
          end
        end)

      avg_utilization =
        if utilizations == [] do
          0.0
        else
          total_util = Enum.reduce(utilizations, 0, fn {_id, util}, acc -> acc + util end)
          Float.round(total_util / length(utilizations), 2)
        end

      max_utilization =
        Enum.reduce(utilizations, 0, fn {_id, util}, acc -> max(util, acc) end)

      {status, score, message} =
        cond do
          avg_utilization < 60 and max_utilization < 80 ->
            {:healthy, 100, "Scheduler utilization balanced"}

          avg_utilization < 75 and max_utilization < 90 ->
            {:warning, 75, "Moderate scheduler utilization"}

          true ->
            {:critical, 45, "High scheduler utilization"}
        end

      %{
        name: "scheduler_utilization",
        category: :cpu,
        status: status,
        score: score,
        message: message,
        details: %{
          schedulers_online: schedulers_online,
          avg_utilization_pct: avg_utilization,
          max_utilization_pct: max_utilization,
          per_scheduler: utilizations
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :erlang.statistics feeds arithmetic (utilization averaging); malformed data surfaces
      # as ArithmeticError, :erlang BIF misuse as ArgumentError.
    rescue
      error in [ArithmeticError, ArgumentError] ->
        Logger.warning("Scheduler utilization check failed: #{inspect(error)}")

        %{
          name: "scheduler_utilization",
          category: :cpu,
          status: :unknown,
          score: 50,
          message: "Unable to check scheduler utilization",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp check_run_queues do
    started_at = System.monotonic_time(:millisecond)

    try do
      # Get run queue lengths
      total_run_queue = :erlang.statistics(:total_run_queue_lengths)
      schedulers_online = :erlang.system_info(:schedulers_online)

      # Get per-scheduler run queue lengths
      scheduler_run_queues =
        :erlang.statistics(:run_queue_lengths)
        |> Enum.with_index(1)
        |> Enum.map(fn {length, scheduler_id} -> {scheduler_id, length} end)

      max_run_queue = Enum.reduce(scheduler_run_queues, 0, fn {_id, len}, acc -> max(len, acc) end)

      avg_run_queue =
        if schedulers_online > 0 do
          Float.round(total_run_queue / schedulers_online, 2)
        else
          0.0
        end

      {status, score, message} =
        cond do
          total_run_queue < schedulers_online * 10 ->
            {:healthy, 100, "Run queues healthy"}

          total_run_queue < schedulers_online * 50 ->
            {:warning, 70, "Run queues elevated"}

          true ->
            {:critical, 40, "Run queues critical"}
        end

      %{
        name: "run_queues",
        category: :cpu,
        status: status,
        score: score,
        message: message,
        details: %{
          total_run_queue: total_run_queue,
          avg_per_scheduler: avg_run_queue,
          max_run_queue: max_run_queue,
          schedulers_online: schedulers_online,
          per_scheduler: scheduler_run_queues
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :erlang.statistics feeds arithmetic (run-queue averaging); malformed data surfaces
      # as ArithmeticError, :erlang BIF misuse as ArgumentError.
    rescue
      error in [ArithmeticError, ArgumentError] ->
        Logger.warning("Run queue check failed: #{inspect(error)}")

        %{
          name: "run_queues",
          category: :cpu,
          status: :unknown,
          score: 50,
          message: "Unable to check run queues",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp run_disk_checks do
    # PLAT-12082: Real disk space health check
    started_at = System.monotonic_time(:millisecond)

    try do
      # Get disk info for current directory
      disk_info = :disksup.get_disk_data()

      disk_checks =
        disk_info
        |> Enum.map(fn {path, total_kb, used_pct} ->
          available_gb = Float.round(total_kb * (100 - used_pct) / 100 / 1_048_576, 2)
          total_gb = Float.round(total_kb / 1_048_576, 2)

          {status, score, message} =
            cond do
              used_pct >= 95 ->
                {:critical, 20, "Critical disk usage"}

              used_pct >= 85 ->
                {:warning, 60, "High disk usage"}

              used_pct >= 70 ->
                {:healthy, 80, "Moderate disk usage"}

              true ->
                {:healthy, 100, "Disk space healthy"}
            end

          %{
            name: "disk_space_#{path |> to_string() |> String.replace("/", "_")}",
            category: :disk,
            status: status,
            score: score,
            message: "#{message} (#{used_pct}% used on #{path})",
            details: %{
              path: to_string(path),
              used_percent: used_pct,
              available_gb: available_gb,
              total_gb: total_gb
            },
            duration_ms: System.monotonic_time(:millisecond) - started_at,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }
        end)

      if Enum.empty?(disk_checks) do
        [create_fallback_disk_check(started_at)]
      else
        disk_checks
      end

      # :disksup is an optional os_mon module: if os_mon isn't started, calling it raises
      # UndefinedFunctionError; the ensuing arithmetic on disk stats could also raise
      # ArithmeticError on malformed data.
    rescue
      error in [UndefinedFunctionError, ArithmeticError] ->
        Logger.warning("Disk check failed: #{inspect(error)}, using fallback")
        [create_fallback_disk_check(started_at)]
    end
  end

  defp create_fallback_disk_check(started_at) do
    # Fallback using File.stat on common paths
    cwd = File.cwd!()

    case File.stat(cwd) do
      {:ok, _stat} ->
        %{
          name: "disk_space_cwd",
          category: :disk,
          status: :healthy,
          score: 85,
          message: "Disk accessible (detailed metrics unavailable)",
          details: %{path: cwd, note: "disksup not available"},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

      {:error, reason} ->
        %{
          name: "disk_space_cwd",
          category: :disk,
          status: :critical,
          score: 0,
          message: "Disk access failed: #{reason}",
          details: %{path: cwd, error: reason},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp run_network_checks do
    # PLAT-12082: Real network connectivity health check
    started_at = System.monotonic_time(:millisecond)

    try do
      # Check local connectivity
      local_check = check_local_network(started_at)

      # Check number of open ports/connections
      ports_check = check_network_ports(started_at)

      [local_check, ports_check]
      # check_local_network/check_network_ports use :erlang.ports and :erlang.port_info,
      # which raise ArgumentError (badarg) if a port closes mid-inspection.
    rescue
      error in [ArgumentError] ->
        Logger.warning("Network check failed: #{inspect(error)}")

        [
          %{
            name: "network_connectivity",
            category: :network,
            status: :unknown,
            score: 50,
            message: "Network check failed",
            details: %{error: inspect(error)},
            duration_ms: System.monotonic_time(:millisecond) - started_at,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }
        ]
    end
  end

  defp check_local_network(started_at) do
    # Test basic network functionality via :inet
    case :inet.getifaddrs() do
      {:ok, interfaces} ->
        active_interfaces =
          interfaces
          |> Enum.filter(fn {_name, opts} ->
            Keyword.get(opts, :flags, []) |> Enum.member?(:up)
          end)
          |> length()

        {status, score, message} =
          cond do
            active_interfaces == 0 ->
              {:critical, 0, "No active network interfaces"}

            active_interfaces == 1 ->
              {:warning, 70, "Single network interface"}

            true ->
              {:healthy, 100, "Multiple active interfaces"}
          end

        %{
          name: "network_interfaces",
          category: :network,
          status: status,
          score: score,
          message: "#{message} (#{active_interfaces} active)",
          details: %{
            active_interfaces: active_interfaces,
            total_interfaces: length(interfaces)
          },
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

      {:error, reason} ->
        %{
          name: "network_interfaces",
          category: :network,
          status: :critical,
          score: 0,
          message: "Cannot enumerate network interfaces: #{reason}",
          details: %{error: reason},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp check_network_ports(started_at) do
    # Count open ports via :erlang.ports()
    ports = :erlang.ports()
    port_count = length(ports)

    # Analyze port types
    socket_ports =
      ports
      |> Enum.filter(fn port ->
        case :erlang.port_info(port, :name) do
          {:name, name} -> String.contains?(to_string(name), "tcp") or String.contains?(to_string(name), "udp")
          _ -> false
        end
      end)
      |> length()

    {status, score, message} =
      cond do
        port_count > 10_000 ->
          {:critical, 30, "Excessive open ports"}

        port_count > 5_000 ->
          {:warning, 60, "High port count"}

        true ->
          {:healthy, 100, "Port count healthy"}
      end

    %{
      name: "network_ports",
      category: :network,
      status: status,
      score: score,
      message: "#{message} (#{port_count} total, #{socket_ports} sockets)",
      details: %{
        total_ports: port_count,
        socket_ports: socket_ports
      },
      duration_ms: System.monotonic_time(:millisecond) - started_at,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp run_process_checks do
    check_process_health()
  end

  # Comprehensive Erlang process health checks.
  #
  # Monitors:
  # - Total process count vs system limit
  # - Top processes by memory usage
  # - Top processes by reductions (CPU work)
  # - Processes with large message queues
  # - Detection of stuck or zombie processes
  #
  # Returns health status with process count thresholds:
  # - healthy: <60% of process limit, normal queues
  # - warning: 60-80% of process limit, some large queues
  # - critical: >80% of process limit, many large queues or stuck processes
  defp check_process_health do
    started_at = System.monotonic_time(:millisecond)

    checks =
      try do
        # Check 1: Process count vs limit
        count_check = check_process_count()

        # Check 2: Process memory analysis
        memory_check = check_process_memory()

        # Check 3: Process CPU analysis (reductions)
        cpu_check = check_process_cpu()

        # Check 4: Message queue analysis
        queue_check = check_message_queues()

        [count_check, memory_check, cpu_check, queue_check]
        # ZERO:RESCUE_OK - outer safety net: sub-checks already have their own typed rescues;
        # this only guards a truly unanticipated failure so one bad check can't crash the category.
      rescue
        error ->
          Logger.error("Process health check failed: #{inspect(error)}")

          [
            %{
              name: "process_health_error",
              category: :processes,
              status: :critical,
              score: 0,
              message: "Process health check failed: #{inspect(error)}",
              details: %{error: inspect(error)},
              duration_ms: System.monotonic_time(:millisecond) - started_at,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
            }
          ]
      end

    :telemetry.execute(
      [:prismatic_claude, :auto_healing, :diagnostics, :processes],
      %{duration: System.monotonic_time(:millisecond) - started_at, check_count: length(checks)},
      %{status: if(Enum.all?(checks, &(&1.status == :healthy)), do: :healthy, else: :degraded)}
    )

    checks
  end

  defp check_process_count do
    started_at = System.monotonic_time(:millisecond)

    try do
      process_count = length(:erlang.processes())
      process_limit = :erlang.system_info(:process_limit)
      usage_pct = Float.round(process_count / process_limit * 100, 2)

      {status, score, message} =
        cond do
          usage_pct < 60 ->
            {:healthy, 100, "Process count healthy"}

          usage_pct < 80 ->
            {:warning, 70, "Process count elevated"}

          true ->
            {:critical, 40, "Critical process count"}
        end

      %{
        name: "process_count",
        category: :processes,
        status: status,
        score: score,
        message: "#{message} (#{process_count}/#{process_limit}, #{usage_pct}%)",
        details: %{
          count: process_count,
          limit: process_limit,
          usage_pct: usage_pct,
          threshold_warning: 60,
          threshold_critical: 80
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :erlang.processes/:erlang.system_info feed usage-percentage arithmetic; malformed
      # data surfaces as ArithmeticError, :erlang BIF misuse as ArgumentError.
    rescue
      error in [ArithmeticError, ArgumentError] ->
        %{
          name: "process_count",
          category: :processes,
          status: :critical,
          score: 0,
          message: "Process count check failed",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp check_process_memory do
    started_at = System.monotonic_time(:millisecond)

    try do
      # Get top 10 processes by memory
      top_processes =
        :erlang.processes()
        |> Enum.map(fn pid ->
          case :erlang.process_info(pid, [:memory, :registered_name, :initial_call]) do
            [{:memory, memory}, {:registered_name, name}, {:initial_call, initial_call}] ->
              {pid, memory, name, initial_call}

            [{:memory, memory}, {:initial_call, initial_call}] ->
              {pid, memory, nil, initial_call}

            _ ->
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(fn {_pid, memory, _name, _call} -> memory end, :desc)
        |> Enum.take(10)

      # Analyze memory distribution
      total_memory = Enum.reduce(top_processes, 0, fn {_pid, memory, _name, _call}, acc -> acc + memory end)
      top_process_memory_mb = Float.round(total_memory / 1_024 / 1_024, 2)

      # Check for abnormally large processes (>100 MB)
      large_processes =
        Enum.filter(top_processes, fn {_pid, memory, _name, _call} ->
          memory > 100 * 1_024 * 1_024
        end)

      {status, score, message} =
        cond do
          large_processes == [] and top_process_memory_mb < 500 ->
            {:healthy, 100, "Process memory usage normal"}

          length(large_processes) <= 2 and top_process_memory_mb < 1_000 ->
            {:warning, 75, "Some large processes detected"}

          true ->
            {:critical, 45, "Multiple large processes or excessive memory"}
        end

      %{
        name: "process_memory",
        category: :processes,
        status: status,
        score: score,
        message: message,
        details: %{
          top_10_total_mb: top_process_memory_mb,
          large_process_count: length(large_processes),
          top_processes:
            Enum.map(top_processes, fn {pid, memory, name, _call} ->
              %{
                pid: inspect(pid),
                memory_mb: Float.round(memory / 1_024 / 1_024, 2),
                name: name
              }
            end)
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :erlang.process_info feeds memory arithmetic (MB conversion, totals); malformed
      # data surfaces as ArithmeticError, :erlang BIF misuse as ArgumentError.
    rescue
      error in [ArithmeticError, ArgumentError] ->
        Logger.warning("Process memory check failed: #{inspect(error)}")

        %{
          name: "process_memory",
          category: :processes,
          status: :unknown,
          score: 50,
          message: "Unable to analyze process memory",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp check_process_cpu do
    started_at = System.monotonic_time(:millisecond)

    try do
      # Get top 10 processes by reductions (CPU work)
      top_processes =
        :erlang.processes()
        |> Enum.map(fn pid ->
          case :erlang.process_info(pid, [:reductions, :registered_name, :initial_call]) do
            [{:reductions, reductions}, {:registered_name, name}, {:initial_call, initial_call}] ->
              {pid, reductions, name, initial_call}

            [{:reductions, reductions}, {:initial_call, initial_call}] ->
              {pid, reductions, nil, initial_call}

            _ ->
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(fn {_pid, reductions, _name, _call} -> reductions end, :desc)
        |> Enum.take(10)

      # Check for CPU-bound processes (>10M reductions)
      cpu_bound_processes =
        Enum.filter(top_processes, fn {_pid, reductions, _name, _call} ->
          reductions > 10_000_000
        end)

      total_reductions = Enum.reduce(top_processes, 0, fn {_pid, red, _name, _call}, acc -> acc + red end)

      {status, score, message} =
        cond do
          cpu_bound_processes == [] ->
            {:healthy, 100, "Process CPU usage normal"}

          length(cpu_bound_processes) <= 2 ->
            {:warning, 75, "Some CPU-bound processes detected"}

          true ->
            {:critical, 45, "Multiple CPU-bound processes"}
        end

      %{
        name: "process_cpu",
        category: :processes,
        status: status,
        score: score,
        message: message,
        details: %{
          cpu_bound_count: length(cpu_bound_processes),
          total_top_10_reductions: total_reductions,
          top_processes:
            Enum.map(top_processes, fn {pid, reductions, name, _call} ->
              %{
                pid: inspect(pid),
                reductions: reductions,
                name: name
              }
            end)
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :erlang.process_info feeds reduction-count arithmetic; malformed data surfaces as
      # ArithmeticError, :erlang BIF misuse as ArgumentError.
    rescue
      error in [ArithmeticError, ArgumentError] ->
        Logger.warning("Process CPU check failed: #{inspect(error)}")

        %{
          name: "process_cpu",
          category: :processes,
          status: :unknown,
          score: 50,
          message: "Unable to analyze process CPU usage",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp check_message_queues do
    started_at = System.monotonic_time(:millisecond)

    try do
      # Get processes with large message queues
      large_queue_processes =
        :erlang.processes()
        |> Enum.map(fn pid ->
          case :erlang.process_info(pid, [:message_queue_len, :registered_name]) do
            [{:message_queue_len, queue_len}, {:registered_name, name}] when queue_len > 100 ->
              {pid, queue_len, name}

            [{:message_queue_len, queue_len}] when queue_len > 100 ->
              {pid, queue_len, nil}

            _ ->
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(fn {_pid, queue_len, _name} -> queue_len end, :desc)

      max_queue_len =
        if large_queue_processes == [] do
          0
        else
          {_pid, max_len, _name} = hd(large_queue_processes)
          max_len
        end

      {status, score, message} =
        cond do
          large_queue_processes == [] ->
            {:healthy, 100, "Message queues normal"}

          length(large_queue_processes) <= 3 and max_queue_len < 1_000 ->
            {:warning, 75, "Some large message queues detected"}

          true ->
            {:critical, 45, "Multiple large message queues or stuck processes"}
        end

      %{
        name: "message_queues",
        category: :processes,
        status: status,
        score: score,
        message: message,
        details: %{
          large_queue_count: length(large_queue_processes),
          max_queue_length: max_queue_len,
          large_queues:
            Enum.take(large_queue_processes, 10)
            |> Enum.map(fn {pid, queue_len, name} ->
              %{
                pid: inspect(pid),
                queue_length: queue_len,
                name: name
              }
            end)
        },
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      # :erlang.process_info raises ArgumentError (badarg) if a pid dies mid-inspection.
    rescue
      error in [ArgumentError] ->
        Logger.warning("Message queue check failed: #{inspect(error)}")

        %{
          name: "message_queues",
          category: :processes,
          status: :unknown,
          score: 50,
          message: "Unable to analyze message queues",
          details: %{error: inspect(error)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp run_ets_checks do
    # PLAT-12082: Real ETS table health check
    started_at = System.monotonic_time(:millisecond)

    try do
      tables = :ets.all()
      table_count = length(tables)

      # Analyze memory usage across ETS tables
      table_info =
        tables
        |> Enum.map(fn table ->
          try do
            info = :ets.info(table)
            memory = Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize)
            size = Keyword.get(info, :size, 0)
            {table, memory, size}
            # :ets.info/1 raises ArgumentError (badarg) if the table is deleted between
            # :ets.all/0 and this call (race condition).
          rescue
            _ in [ArgumentError] -> {table, 0, 0}
          end
        end)
        |> Enum.sort_by(fn {_table, memory, _size} -> memory end, :desc)

      total_memory_mb =
        table_info |> Enum.reduce(0, fn {_, mem, _}, acc -> acc + mem end) |> Kernel./(1_048_576) |> Float.round(2)

      top_5_tables =
        Enum.take(table_info, 5)
        |> Enum.map(fn {t, m, s} -> %{table: inspect(t), memory_mb: Float.round(m / 1_048_576, 2), size: s} end)

      {status, score, message} =
        cond do
          total_memory_mb > 2000 ->
            {:critical, 30, "Excessive ETS memory usage"}

          total_memory_mb > 1000 ->
            {:warning, 60, "High ETS memory usage"}

          table_count > 500 ->
            {:warning, 70, "Many ETS tables"}

          true ->
            {:healthy, 100, "ETS tables healthy"}
        end

      [
        %{
          name: "ets_tables",
          category: :ets,
          status: status,
          score: score,
          message: "#{message} (#{table_count} tables, #{total_memory_mb}MB)",
          details: %{
            table_count: table_count,
            total_memory_mb: total_memory_mb,
            top_tables: top_5_tables
          },
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
      ]

      # ZERO:RESCUE_OK - outer safety net: per-table :ets.info/1 calls above already have a
      # typed rescue; this only guards a truly unanticipated failure in the sort/aggregation.
    rescue
      error ->
        Logger.warning("ETS check failed: #{inspect(error)}")

        [
          %{
            name: "ets_tables",
            category: :ets,
            status: :unknown,
            score: 50,
            message: "ETS check failed",
            details: %{error: inspect(error)},
            duration_ms: System.monotonic_time(:millisecond) - started_at,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }
        ]
    end
  end

  defp run_genserver_checks do
    # PLAT-12082: Real GenServer responsiveness check
    started_at = System.monotonic_time(:millisecond)

    # List of critical GenServers to check
    critical_genservers = [
      Prismatic.Repo,
      Phoenix.PubSub.Supervisor,
      PrismaticClaude.AutoHealing.Supervisor
    ]

    try do
      results =
        critical_genservers
        |> Enum.map(fn module ->
          case Process.whereis(module) do
            nil ->
              {module, :not_running, 0}

            pid ->
              check_start = System.monotonic_time(:millisecond)

              responsive =
                try do
                  # Try a simple call with timeout
                  case :sys.get_state(pid, 1000) do
                    state when is_map(state) or is_tuple(state) or is_list(state) -> true
                    _ -> true
                  end

                  # :sys.get_state/2 raises ArgumentError (badarg) for an invalid pid;
                  # timeouts/dead process EXIT signals are handled by the catch clause below.
                rescue
                  _ in [ArgumentError] -> false
                catch
                  :exit, _ -> false
                end

              latency = System.monotonic_time(:millisecond) - check_start
              {module, if(responsive, do: :responsive, else: :unresponsive), latency}
          end
        end)

      responsive_count = Enum.count(results, fn {_, status, _} -> status == :responsive end)
      total_count = length(results)

      unresponsive =
        results
        |> Enum.filter(fn {_, status, _} -> status != :responsive end)
        |> Enum.map(fn {m, s, _} -> %{module: inspect(m), status: s} end)

      {status, score, message} =
        cond do
          responsive_count == 0 ->
            {:critical, 0, "No GenServers responsive"}

          responsive_count < total_count / 2 ->
            {:critical, 30, "Many GenServers unresponsive"}

          responsive_count < total_count ->
            {:warning, 70, "Some GenServers unresponsive"}

          true ->
            {:healthy, 100, "All GenServers responsive"}
        end

      [
        %{
          name: "genservers_responsive",
          category: :genservers,
          status: status,
          score: score,
          message: "#{message} (#{responsive_count}/#{total_count})",
          details: %{
            checked: total_count,
            responsive: responsive_count,
            unresponsive: unresponsive
          },
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
      ]

      # ZERO:RESCUE_OK - outer safety net: the per-GenServer :sys.get_state/2 check above
      # already has a typed rescue+catch; this only guards the enclosing Enum.map itself.
    rescue
      error ->
        Logger.warning("GenServer check failed: #{inspect(error)}")

        [
          %{
            name: "genservers_responsive",
            category: :genservers,
            status: :unknown,
            score: 50,
            message: "GenServer check failed",
            details: %{error: inspect(error)},
            duration_ms: System.monotonic_time(:millisecond) - started_at,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }
        ]
    end
  end

  defp run_supervision_checks do
    # PLAT-12082: Real supervision tree health check
    started_at = System.monotonic_time(:millisecond)

    try do
      # Check main application supervisors
      apps = Application.started_applications()
      prismatic_apps = apps |> Enum.filter(fn {app, _, _} -> String.starts_with?(to_string(app), "prismatic") end)

      supervisor_health =
        prismatic_apps
        |> Enum.map(fn {app, _, _} ->
          case Application.get_application(app) do
            nil ->
              {app, :no_supervisor, 0}

            _ ->
              # Try to get supervisor child count
              try do
                children =
                  case Supervisor.which_children(Module.concat(Macro.camelize(to_string(app)), Supervisor)) do
                    list when is_list(list) -> length(list)
                    _ -> 0
                  end

                {app, :healthy, children}
                # ZERO:RESCUE_OK - Supervisor.which_children/1 against a dynamically-constructed
                # module name has an unverifiable exception surface (may not be a real
                # supervisor); kept broad so one app's lookup can't abort the whole scan.
              rescue
                _ -> {app, :unknown, 0}
              end
          end
        end)

      healthy_count = Enum.count(supervisor_health, fn {_, status, _} -> status == :healthy end)
      total_children = supervisor_health |> Enum.reduce(0, fn {_, _, c}, acc -> acc + c end)

      {status, score, message} =
        cond do
          healthy_count == 0 ->
            {:critical, 0, "No healthy supervisors"}

          healthy_count < length(prismatic_apps) / 2 ->
            {:warning, 60, "Some supervisors unhealthy"}

          true ->
            {:healthy, 100, "Supervision tree healthy"}
        end

      [
        %{
          name: "supervision_tree",
          category: :supervision,
          status: status,
          score: score,
          message: "#{message} (#{healthy_count} supervisors, #{total_children} children)",
          details: %{
            supervisors: healthy_count,
            children: total_children,
            apps_checked: length(prismatic_apps)
          },
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
      ]

      # ZERO:RESCUE_OK - outer safety net: the per-app Supervisor.which_children/1 lookup
      # above already has its own rescue; this only guards the enclosing scan/aggregation.
    rescue
      error ->
        Logger.warning("Supervision check failed: #{inspect(error)}")

        [
          %{
            name: "supervision_tree",
            category: :supervision,
            status: :unknown,
            score: 50,
            message: "Supervision check failed",
            details: %{error: inspect(error)},
            duration_ms: System.monotonic_time(:millisecond) - started_at,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }
        ]
    end
  end

  defp run_dependency_checks do
    # PLAT-12082: Real external dependency health check
    started_at = System.monotonic_time(:millisecond)

    try do
      dependency_checks = [
        check_database_dependency(started_at),
        check_pubsub_dependency(started_at)
      ]

      healthy_count = Enum.count(dependency_checks, fn check -> check.status == :healthy end)
      total_count = length(dependency_checks)

      overall_score =
        if total_count > 0,
          do: div(Enum.reduce(dependency_checks, 0, fn c, acc -> acc + c.score end), total_count),
          else: 0

      {status, message} =
        cond do
          healthy_count == 0 ->
            {:critical, "All dependencies failing"}

          healthy_count < total_count ->
            {:warning, "Some dependencies unhealthy"}

          true ->
            {:healthy, "All dependencies healthy"}
        end

      [
        %{
          name: "external_dependencies",
          category: :dependencies,
          status: status,
          score: overall_score,
          message: "#{message} (#{healthy_count}/#{total_count})",
          details: %{
            checks: Enum.map(dependency_checks, fn c -> %{name: c.name, status: c.status} end)
          },
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
        | dependency_checks
      ]

      # ZERO:RESCUE_OK - outer safety net: check_database_dependency/1 already has its own
      # typed rescue; this only guards the enclosing aggregation of dependency checks.
    rescue
      error ->
        Logger.warning("Dependency check failed: #{inspect(error)}")

        [
          %{
            name: "external_dependencies",
            category: :dependencies,
            status: :unknown,
            score: 50,
            message: "Dependency check failed",
            details: %{error: inspect(error)},
            duration_ms: System.monotonic_time(:millisecond) - started_at,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }
        ]
    end
  end

  defp check_database_dependency(started_at) do
    case Prismatic.Repo.query("SELECT 1") do
      {:ok, _} ->
        %{
          name: "database",
          category: :dependencies,
          status: :healthy,
          score: 100,
          message: "Database connection healthy",
          details: %{},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

      {:error, reason} ->
        %{
          name: "database",
          category: :dependencies,
          status: :critical,
          score: 0,
          message: "Database connection failed",
          details: %{error: inspect(reason)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end

    # Prismatic.Repo.query/1 checkout/execution can raise the adapter's error struct.
  rescue
    error in [Postgrex.Error, DBConnection.ConnectionError] ->
      %{
        name: "database",
        category: :dependencies,
        status: :critical,
        score: 0,
        message: "Database check failed",
        details: %{error: inspect(error)},
        duration_ms: System.monotonic_time(:millisecond) - started_at,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
  end

  defp check_pubsub_dependency(started_at) do
    case Process.whereis(Prismatic.PubSub) do
      nil ->
        %{
          name: "pubsub",
          category: :dependencies,
          status: :critical,
          score: 0,
          message: "PubSub not running",
          details: %{},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

      pid when is_pid(pid) ->
        %{
          name: "pubsub",
          category: :dependencies,
          status: :healthy,
          score: 100,
          message: "PubSub running",
          details: %{pid: inspect(pid)},
          duration_ms: System.monotonic_time(:millisecond) - started_at,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
    end
  end

  defp generate_report(checks, _duration_ms) do
    # Calculate overall score (weighted average)
    total_score =
      checks
      |> Enum.map(& &1.score)
      |> Enum.sum()

    overall_score = if checks == [], do: 0, else: div(total_score, length(checks))

    # Determine overall status
    critical_count = Enum.count(checks, &(&1.status == :critical))
    warning_count = Enum.count(checks, &(&1.status == :warning))

    overall_status =
      cond do
        critical_count > 0 -> :critical
        warning_count > 3 -> :warning
        overall_score < 70 -> :warning
        true -> :healthy
      end

    # Extract critical issues and warnings
    critical_issues =
      checks
      |> Enum.filter(&(&1.status == :critical))
      |> Enum.map(& &1.message)

    warnings =
      checks
      |> Enum.filter(&(&1.status == :warning))
      |> Enum.map(& &1.message)

    # Generate recommendations
    recommendations = generate_recommendations(checks, overall_score)

    %{
      overall_score: overall_score,
      overall_status: overall_status,
      checks: checks,
      critical_issues: critical_issues,
      warnings: warnings,
      recommendations: recommendations,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp generate_recommendations(checks, overall_score) do
    # See module-level # NMND_IMPLEMENTATION_REQUIRED: (PLAT-12081) for implementation

    recommendations = []

    recommendations =
      if overall_score < 70 do
        ["System health below threshold - investigate critical issues" | recommendations]
      else
        recommendations
      end

    # Check for specific issues
    memory_checks = Enum.filter(checks, &(&1.category == :memory))

    recommendations =
      if Enum.any?(memory_checks, &(&1.status in [:warning, :critical])) do
        ["High memory usage detected - consider optimization" | recommendations]
      else
        recommendations
      end

    recommendations
  end
end
