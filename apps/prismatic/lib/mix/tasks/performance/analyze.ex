defmodule Mix.Tasks.Performance.Analyze do
  @moduledoc """
  Comprehensive performance analysis and optimization report generation.

  Analyzes platform performance across multiple domains:
  - Query performance and slow query detection
  - Cache efficiency and hit rates
  - Memory usage and ETS statistics
  - Connection pool utilization
  - Agent execution metrics

  ## Usage

      # Full analysis
      mix performance.analyze

      # Quick analysis (skip slow tests)
      mix performance.analyze --quick

      # Specific domain analysis
      mix performance.analyze --domain query
      mix performance.analyze --domain cache
      mix performance.analyze --domain memory
      mix performance.analyze --domain pool

      # Export to JSON
      mix performance.analyze --format json --output report.json

      # Verbose output with recommendations
      mix performance.analyze --verbose

  ## Options

  - `--quick` - Skip time-consuming benchmarks
  - `--domain` - Analyze specific domain (query, cache, memory, pool, all)
  - `--format` - Output format (text, json, markdown)
  - `--output` - Output file path
  - `--verbose` - Include detailed recommendations
  - `--threshold` - Custom slow query threshold in ms (default: 50)

  ## Examples

      # Generate comprehensive report
      mix performance.analyze --verbose --format markdown --output docs/performance-report.md

      # Quick check for CI/CD
      mix performance.analyze --quick --format json
  """

  use Mix.Task

  require Logger

  @shortdoc "Analyze platform performance and generate optimization report"

  @default_threshold 50

  @impl Mix.Task
  def run(args) do
    # Start application
    Mix.Task.run("app.start", ["--preload-modules"])

    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          quick: :boolean,
          domain: :string,
          format: :string,
          output: :string,
          verbose: :boolean,
          threshold: :integer
        ]
      )

    quick = Keyword.get(opts, :quick, false)
    domain = Keyword.get(opts, :domain, "all")
    format = Keyword.get(opts, :format, "text")
    output = Keyword.get(opts, :output)
    verbose = Keyword.get(opts, :verbose, false)
    threshold = Keyword.get(opts, :threshold, @default_threshold)

    IO.puts("\n========================================")
    IO.puts("PRISMATIC PERFORMANCE ANALYSIS")
    IO.puts("========================================\n")
    IO.puts("Mode: #{if quick, do: "Quick", else: "Full"}")
    IO.puts("Domain: #{domain}")
    IO.puts("Threshold: #{threshold}ms\n")

    # Collect metrics
    metrics = collect_metrics(domain, quick, threshold)

    # Generate recommendations if verbose
    recommendations =
      if verbose do
        generate_recommendations(metrics)
      else
        []
      end

    # Format report
    report = format_report(metrics, recommendations, format, verbose)

    # Output report
    if output do
      File.write!(output, report)
      IO.puts("Report written to: #{output}")
    else
      IO.puts(report)
    end

    # Return exit code based on health
    exit_code = determine_exit_code(metrics)

    if exit_code != 0 do
      IO.puts("\n[WARNING] Performance issues detected!")
    else
      IO.puts("\n[OK] Performance analysis complete")
    end

    System.at_exit(fn _ -> :ok end)

    exit_code
  end

  defp collect_metrics(domain, quick, threshold) do
    IO.puts("Collecting metrics...")

    metrics = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      system: collect_system_metrics(),
      config: collect_config_metrics()
    }

    metrics =
      if domain in ["all", "memory"] do
        IO.puts("  - Memory metrics...")
        Map.put(metrics, :memory, collect_memory_metrics())
      else
        metrics
      end

    metrics =
      if domain in ["all", "query"] do
        IO.puts("  - Query metrics...")
        Map.put(metrics, :query, collect_query_metrics(threshold))
      else
        metrics
      end

    metrics =
      if domain in ["all", "cache"] do
        IO.puts("  - Cache metrics...")
        Map.put(metrics, :cache, collect_cache_metrics())
      else
        metrics
      end

    metrics =
      if domain in ["all", "pool"] do
        IO.puts("  - Connection pool metrics...")
        Map.put(metrics, :pool, collect_pool_metrics())
      else
        metrics
      end

    metrics =
      if not quick and domain in ["all", "benchmark"] do
        IO.puts("  - Running benchmarks...")
        Map.put(metrics, :benchmark, run_benchmarks())
      else
        metrics
      end

    IO.puts("Metrics collection complete.\n")
    metrics
  end

  defp collect_system_metrics do
    %{
      otp_version: :erlang.system_info(:otp_release) |> to_string(),
      schedulers_online: System.schedulers_online(),
      process_count: :erlang.system_info(:process_count),
      process_limit: :erlang.system_info(:process_limit),
      port_count: :erlang.system_info(:port_count),
      port_limit: :erlang.system_info(:port_limit),
      run_queue: :erlang.statistics(:run_queue),
      uptime_seconds: :erlang.statistics(:wall_clock) |> elem(0) |> div(1000)
    }
  end

  defp collect_memory_metrics do
    memory = :erlang.memory()

    ets_tables = :ets.all()
    ets_count = length(ets_tables)

    ets_memory =
      Enum.reduce(ets_tables, 0, fn table, acc ->
        try do
          acc + :ets.info(table, :memory) * :erlang.system_info(:wordsize)
        rescue
          # :ets.info/2 returns :undefined (not a number) for a table that has
          # been concurrently deleted since :ets.all/0 was snapshotted, so the
          # multiplication above raises ArithmeticError (badarith).
          _e in [ArithmeticError] -> acc
        end
      end)

    ets_objects =
      Enum.reduce(ets_tables, 0, fn table, acc ->
        try do
          acc + :ets.info(table, :size)
        rescue
          # Same race as above: :ets.info/2 on a deleted table returns
          # :undefined, and `acc + :undefined` raises ArithmeticError.
          _e in [ArithmeticError] -> acc
        end
      end)

    %{
      total_bytes: Keyword.get(memory, :total),
      total_mb: Float.round(Keyword.get(memory, :total) / 1_048_576, 2),
      processes_mb: Float.round(Keyword.get(memory, :processes) / 1_048_576, 2),
      ets_mb: Float.round(Keyword.get(memory, :ets) / 1_048_576, 2),
      binary_mb: Float.round(Keyword.get(memory, :binary) / 1_048_576, 2),
      code_mb: Float.round(Keyword.get(memory, :code) / 1_048_576, 2),
      atom_mb: Float.round(Keyword.get(memory, :atom) / 1_048_576, 2),
      ets_table_count: ets_count,
      ets_calculated_mb: Float.round(ets_memory / 1_048_576, 2),
      ets_total_objects: ets_objects
    }
  end

  defp collect_query_metrics(threshold) do
    # Get query optimizer stats if available
    query_stats =
      try do
        case Prismatic.Performance.QueryOptimizer.stats() do
          {:ok, stats} -> stats
          _ -> %{}
        end
      rescue
        # ZERO:BARE_RESCUE_OK - stats/0 is GenServer.call(__MODULE__, ...);
        # a not-running server manifests as an exit signal (:noproc), a
        # failure mode this rescue clause structurally cannot intercept.
        # No evidenced :error-class exception exists for this call.
        _ -> %{}
      end

    # Get database performance monitor stats if available
    db_stats =
      try do
        Prismatic.Database.PerformanceMonitor.current_metrics()
      rescue
        # ZERO:BARE_RESCUE_OK - same GenServer.call(__MODULE__, ...) shape as
        # QueryOptimizer.stats/0 above; a down server exits, it doesn't raise.
        _ -> %{}
      end

    %{
      slow_query_threshold_ms: threshold,
      optimizer_stats: query_stats,
      database_stats: db_stats
    }
  end

  defp collect_cache_metrics do
    # Get query cache stats if available
    query_cache_stats =
      try do
        Prismatic.Database.QueryCache.stats()
      rescue
        # ZERO:BARE_RESCUE_OK - same GenServer.call(__MODULE__, ...) shape as
        # the query-metric rescues above; a down server exits, it doesn't raise.
        _ -> %{hits: 0, misses: 0, hit_rate: 0.0, size: 0}
      end

    # Get Redis cache stats if available
    redis_stats =
      try do
        case Prismatic.Cache.Redis.health_check() do
          :ok -> %{status: :healthy}
          {:error, reason} -> %{status: :unhealthy, error: reason}
        end
      rescue
        # Redis.health_check/0 -> get_connection/1 computes
        # :erlang.phash2(self(), pool_size) where pool_size comes from
        # Keyword.get(config, :pool_size); a missing :pool_size config value
        # (nil) makes phash2/2 raise ArgumentError (badarg).
        _e in [ArgumentError] -> %{status: :unavailable}
      end

    %{
      query_cache: query_cache_stats,
      redis: redis_stats
    }
  end

  defp collect_pool_metrics do
    # Check Redis pool
    redis_status =
      try do
        case Prismatic.Cache.Redis.health_check() do
          :ok -> :healthy
          _ -> :unhealthy
        end
      rescue
        # Same phash2/2-on-nil-pool_size ArgumentError as collect_cache_metrics/0.
        _e in [ArgumentError] -> :unavailable
      end

    # Check Ecto pool
    ecto_status =
      try do
        pool_size = Prismatic.Repo.config()[:pool_size] || 10
        %{pool_size: pool_size, status: :healthy}
      rescue
        # Ecto.Repo.Supervisor.init_config/4 (invoked by Repo.config/0) calls
        # parse_url/1, which raises Ecto.InvalidURLError for a malformed
        # :url config value (e.g. a bad DATABASE_URL).
        _e in [Ecto.InvalidURLError] -> %{status: :unavailable}
      end

    %{
      redis: %{status: redis_status},
      ecto: ecto_status
    }
  end

  defp collect_config_metrics do
    Prismatic.Performance.Config.all()
  rescue
    # ZERO:BARE_RESCUE_OK - all/0 is GenServer.call(__MODULE__, ...); a
    # not-running server manifests as an :exit signal (:noproc), which
    # `rescue` cannot catch. No evidenced :error-class exception exists here.
    _ -> %{error: "Performance.Config not available"}
  end

  defp run_benchmarks do
    # Run quick benchmarks
    IO.puts("    Running lightweight benchmarks...")

    ets_read = benchmark_ets_read()
    ets_write = benchmark_ets_write()

    %{
      ets_read_ops_per_sec: ets_read,
      ets_write_ops_per_sec: ets_write
    }
  end

  defp benchmark_ets_read do
    table = :ets.new(:bench_read, [:set, :public])

    # Populate table
    Enum.each(1..1000, fn i -> :ets.insert(table, {i, "value_#{i}"}) end)

    # Benchmark reads
    {time_us, _} =
      :timer.tc(fn ->
        Enum.each(1..10_000, fn i ->
          :ets.lookup(table, rem(i, 1000) + 1)
        end)
      end)

    :ets.delete(table)

    Float.round(10_000 / (time_us / 1_000_000), 0)
  end

  defp benchmark_ets_write do
    table = :ets.new(:bench_write, [:set, :public])

    # Benchmark writes
    {time_us, _} =
      :timer.tc(fn ->
        Enum.each(1..10_000, fn i ->
          :ets.insert(table, {i, "value_#{i}"})
        end)
      end)

    :ets.delete(table)

    Float.round(10_000 / (time_us / 1_000_000), 0)
  end

  defp generate_recommendations(metrics) do
    recommendations = []

    # Memory recommendations
    recommendations =
      if Map.has_key?(metrics, :memory) do
        mem = metrics.memory

        recs =
          cond do
            mem.total_mb > 2000 ->
              [
                "High memory usage (#{mem.total_mb}MB). Consider increasing heap limits or investigating leaks."
                | recommendations
              ]

            mem.ets_mb > 500 ->
              [
                "ETS memory usage high (#{mem.ets_mb}MB). Consider implementing LRU eviction."
                | recommendations
              ]

            true ->
              recommendations
          end

        if mem.ets_table_count > 50 do
          [
            "Many ETS tables (#{mem.ets_table_count}). Consider consolidating or cleaning up unused tables."
            | recs
          ]
        else
          recs
        end
      else
        recommendations
      end

    # System recommendations
    recommendations =
      if metrics.system.run_queue > 10 do
        [
          "High run queue (#{metrics.system.run_queue}). System may be CPU-bound."
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if metrics.system.process_count > metrics.system.process_limit * 0.8 do
        ["Process count near limit. Consider increasing process limit." | recommendations]
      else
        recommendations
      end

    # Cache recommendations
    recommendations =
      if Map.has_key?(metrics, :cache) do
        cache = metrics.cache

        case cache.query_cache do
          %{hit_rate: hit_rate} when is_number(hit_rate) and hit_rate < 0.5 ->
            [
              "Low cache hit rate (#{Float.round(hit_rate * 100, 1)}%). Consider warming cache or increasing TTL."
              | recommendations
            ]

          _ ->
            recommendations
        end
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp format_report(metrics, recommendations, format, verbose) do
    case format do
      "json" -> format_json(metrics, recommendations)
      "markdown" -> format_markdown(metrics, recommendations, verbose)
      _ -> format_text(metrics, recommendations, verbose)
    end
  end

  defp format_json(metrics, recommendations) do
    Jason.encode!(%{metrics: metrics, recommendations: recommendations}, pretty: true)
  end

  defp format_text(metrics, recommendations, verbose) do
    lines = [
      "PERFORMANCE ANALYSIS REPORT",
      "===========================",
      "",
      "Timestamp: #{metrics.timestamp}",
      "",
      "SYSTEM METRICS",
      "--------------",
      "  OTP Version: #{metrics.system.otp_version}",
      "  Schedulers: #{metrics.system.schedulers_online}",
      "  Processes: #{metrics.system.process_count} / #{metrics.system.process_limit}",
      "  Run Queue: #{metrics.system.run_queue}",
      "  Uptime: #{metrics.system.uptime_seconds} seconds",
      ""
    ]

    lines =
      if Map.has_key?(metrics, :memory) do
        mem = metrics.memory

        lines ++
          [
            "MEMORY METRICS",
            "--------------",
            "  Total: #{mem.total_mb} MB",
            "  Processes: #{mem.processes_mb} MB",
            "  ETS: #{mem.ets_mb} MB",
            "  Binary: #{mem.binary_mb} MB",
            "  ETS Tables: #{mem.ets_table_count}",
            "  ETS Objects: #{mem.ets_total_objects}",
            ""
          ]
      else
        lines
      end

    lines =
      if Map.has_key?(metrics, :cache) do
        cache = metrics.cache

        lines ++
          [
            "CACHE METRICS",
            "-------------",
            "  Query Cache: #{inspect(cache.query_cache)}",
            "  Redis: #{inspect(cache.redis)}",
            ""
          ]
      else
        lines
      end

    lines =
      if Map.has_key?(metrics, :benchmark) do
        bench = metrics.benchmark

        lines ++
          [
            "BENCHMARK RESULTS",
            "-----------------",
            "  ETS Read: #{bench.ets_read_ops_per_sec} ops/sec",
            "  ETS Write: #{bench.ets_write_ops_per_sec} ops/sec",
            ""
          ]
      else
        lines
      end

    lines =
      if verbose and recommendations != [] do
        rec_lines =
          Enum.map(recommendations, fn rec ->
            "  - #{rec}"
          end)

        lines ++ ["RECOMMENDATIONS", "---------------"] ++ rec_lines ++ [""]
      else
        lines
      end

    Enum.join(lines, "\n")
  end

  defp format_markdown(metrics, recommendations, verbose) do
    lines = [
      "# Performance Analysis Report",
      "",
      "**Generated**: #{metrics.timestamp}",
      "",
      "## System Metrics",
      "",
      "| Metric | Value |",
      "|--------|-------|",
      "| OTP Version | #{metrics.system.otp_version} |",
      "| Schedulers | #{metrics.system.schedulers_online} |",
      "| Processes | #{metrics.system.process_count} / #{metrics.system.process_limit} |",
      "| Run Queue | #{metrics.system.run_queue} |",
      "| Uptime | #{metrics.system.uptime_seconds} seconds |",
      ""
    ]

    lines =
      if Map.has_key?(metrics, :memory) do
        mem = metrics.memory

        lines ++
          [
            "## Memory Metrics",
            "",
            "| Metric | Value |",
            "|--------|-------|",
            "| Total Memory | #{mem.total_mb} MB |",
            "| Process Memory | #{mem.processes_mb} MB |",
            "| ETS Memory | #{mem.ets_mb} MB |",
            "| Binary Memory | #{mem.binary_mb} MB |",
            "| ETS Tables | #{mem.ets_table_count} |",
            "| ETS Objects | #{mem.ets_total_objects} |",
            ""
          ]
      else
        lines
      end

    lines =
      if Map.has_key?(metrics, :benchmark) do
        bench = metrics.benchmark

        lines ++
          [
            "## Benchmark Results",
            "",
            "| Operation | Performance |",
            "|-----------|-------------|",
            "| ETS Read | #{bench.ets_read_ops_per_sec} ops/sec |",
            "| ETS Write | #{bench.ets_write_ops_per_sec} ops/sec |",
            ""
          ]
      else
        lines
      end

    lines =
      if verbose and recommendations != [] do
        rec_lines =
          Enum.map(recommendations, fn rec ->
            "- #{rec}"
          end)

        lines ++ ["## Recommendations", ""] ++ rec_lines ++ [""]
      else
        lines
      end

    Enum.join(lines, "\n")
  end

  defp determine_exit_code(metrics) do
    # Check for critical issues
    cond do
      metrics.system.run_queue > 100 -> 2
      metrics.system.process_count > metrics.system.process_limit * 0.9 -> 2
      Map.get(metrics, :memory, %{}) |> Map.get(:total_mb, 0) > 4000 -> 1
      true -> 0
    end
  end
end
