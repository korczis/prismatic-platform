# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Quality benchmark gate task — synthetic load data.
defmodule Mix.Tasks.Quality.Benchmark do
  @moduledoc """
  Comprehensive Benchee benchmarking for critical platform components.

  Integrates performance benchmarks into the quality gate pipeline with
  automatic regression detection and threshold enforcement.

  ## Usage

      # Run all benchmarks
      mix quality.benchmark

      # Run specific category
      mix quality.benchmark --category quality_gates
      mix quality.benchmark --category storage
      mix quality.benchmark --category pattern_matching

      # Run with regression check against baseline
      mix quality.benchmark --check-regression

      # Generate detailed HTML report
      mix quality.benchmark --format html --output benchmark_report.html

      # JSON output for CI/CD
      mix quality.benchmark --format json --output benchmark_report.json

      # Quick mode (fewer iterations, faster feedback)
      mix quality.benchmark --quick

      # Full mode (more iterations, higher accuracy)
      mix quality.benchmark --full

      # List available benchmarks
      mix quality.benchmark --list

  ## Benchmark Categories

  - **quality_gates** - Quality gate processing performance
  - **pattern_matching** - UnsafeMapAccess, DateTime precision pattern matching
  - **memory_safety** - Memory safety validation performance
  - **storage** - ETS, Ecto storage operations
  - **compilation** - Build and compilation metrics
  - **agent_coordination** - Agent orchestration performance

  ## Performance Thresholds

  Each benchmark has defined thresholds:
  - **critical**: Fails CI if exceeded (blocker)
  - **warning**: Reports warning but doesn't fail
  - **target**: Ideal performance goal

  ## CI/CD Integration

  The task generates reports compatible with GitLab CI/CD code quality:

      quality:benchmark:
        stage: quality
        script:
          - mix quality.benchmark --format json --check-regression
        artifacts:
          paths:
            - .claude/reports/performance/
  """

  use Mix.Task

  require Logger

  @shortdoc "Run comprehensive performance benchmarks"

  # Performance thresholds (in microseconds for precision)
  @thresholds %{
    # Quality Gate Operations
    quality_gate_full_scan: %{target: 5_000_000, warning: 10_000_000, critical: 30_000_000},
    memory_safety_scan: %{target: 500_000, warning: 1_000_000, critical: 3_000_000},
    unsafe_map_access_scan: %{target: 800_000, warning: 1_500_000, critical: 5_000_000},
    datetime_precision_scan: %{target: 300_000, warning: 600_000, critical: 2_000_000},
    timing_patterns_scan: %{target: 400_000, warning: 800_000, critical: 2_500_000},
    todo_triage_scan: %{target: 200_000, warning: 500_000, critical: 1_500_000},
    # Pattern Matching Operations (per 1000 lines)
    pattern_match_1k_lines: %{target: 10_000, warning: 25_000, critical: 100_000},
    regex_compilation: %{target: 1_000, warning: 5_000, critical: 20_000},
    # Storage Operations
    ets_put: %{target: 1, warning: 5, critical: 50},
    ets_get: %{target: 1, warning: 3, critical: 25},
    ets_batch_100: %{target: 50, warning: 150, critical: 500},
    ets_stream_1k: %{target: 5_000, warning: 15_000, critical: 50_000},
    # Compilation Metrics
    single_file_compile: %{target: 50_000, warning: 150_000, critical: 500_000}
  }

  # Benchmark configurations for each mode
  @benchmark_configs %{
    quick: %{time: 1, warmup: 0.5, memory_time: 0.5, reduction_time: 0},
    standard: %{time: 3, warmup: 1, memory_time: 1, reduction_time: 0.5},
    full: %{time: 10, warmup: 2, memory_time: 2, reduction_time: 1}
  }

  @impl Mix.Task
  @spec run(term()) :: :ok | {:error, term()}
  def run(args) do
    # Check if Benchee is available
    unless Code.ensure_loaded?(Benchee) do
      Mix.shell().error("""
      Benchee is not available. Please ensure you're running in dev or test environment.

      The benchee dependencies are configured with `only: [:dev, :test]` in mix.exs.

      To run benchmarks, use:
        MIX_ENV=dev mix quality.benchmark
      """)

      Mix.raise("Benchee not available in current environment")
    end

    # Start necessary applications
    Application.ensure_all_started(:benchee)
    Application.ensure_all_started(:benchee_json)
    Application.ensure_all_started(:benchee_html)

    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          category: :string,
          format: :string,
          output: :string,
          check_regression: :boolean,
          quick: :boolean,
          full: :boolean,
          list: :boolean,
          verbose: :boolean,
          baseline: :string
        ],
        aliases: [
          c: :category,
          f: :format,
          o: :output,
          q: :quick,
          v: :verbose,
          l: :list
        ]
      )

    cond do
      Keyword.get(opts, :list, false) ->
        list_benchmarks()

      true ->
        run_benchmarks(opts)
    end
  end

  @spec list_benchmarks() :: :ok
  defp list_benchmarks do
    Mix.shell().info("""
    Available Benchmark Categories:
    ===============================

    quality_gates      - Quality gate processing (full scan, individual checks)
    pattern_matching   - Regex and pattern matching operations
    memory_safety      - Memory safety validation
    storage            - ETS storage operations (put, get, batch, stream)
    compilation        - Compilation performance metrics
    agent_coordination - Agent orchestration benchmarks

    Performance Thresholds (microseconds):
    ======================================
    """)

    @thresholds
    |> Enum.sort_by(fn {k, _} -> to_string(k) end)
    |> Enum.each(fn {name, %{target: t, warning: w, critical: c}} ->
      Mix.shell().info(
        "  #{String.pad_trailing(to_string(name), 25)} Target: #{format_us(t)}, Warning: #{format_us(w)}, Critical: #{format_us(c)}"
      )
    end)

    :ok
  end

  @spec run_benchmarks(keyword()) :: :ok | {:error, term()}
  defp run_benchmarks(opts) do
    mode = determine_mode(opts)
    category = Keyword.get(opts, :category)
    format = Keyword.get(opts, :format, "console")
    output = Keyword.get(opts, :output)
    check_regression = Keyword.get(opts, :check_regression, false)
    baseline_path = Keyword.get(opts, :baseline, default_baseline_path())
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("""

    ===============================================================================
    PRISMATIC PLATFORM - COMPREHENSIVE BENCHMARKING
    ===============================================================================
    Mode: #{mode}
    Category: #{category || "all"}
    Format: #{format}
    Regression Check: #{check_regression}
    ===============================================================================

    """)

    # Ensure reports directory exists
    ensure_reports_dir()

    # Run benchmarks based on category
    results =
      case category do
        nil -> run_all_categories(mode, verbose)
        cat -> run_category(cat, mode, verbose)
      end

    # Process results
    summary = summarize_results(results)

    # Generate report
    report_path = generate_report(summary, format, output)

    # Check thresholds
    threshold_violations = check_thresholds(summary)

    # Check regression if requested
    regression_violations =
      if check_regression do
        check_regression_against_baseline(summary, baseline_path)
      else
        []
      end

    # Update baseline with current results
    update_baseline(summary, baseline_path)

    # Print summary
    print_summary(summary, threshold_violations, regression_violations, report_path)

    # Return appropriate status
    cond do
      threshold_violations != [] and
          Enum.any?(threshold_violations, fn {_, _, level} -> level == :critical end) ->
        Mix.raise("Benchmark failed: Critical threshold violations detected")

      regression_violations != [] ->
        Mix.shell().error("Warning: Performance regressions detected")
        :ok

      true ->
        :ok
    end
  end

  @spec determine_mode(keyword()) :: :quick | :standard | :full
  defp determine_mode(opts) do
    cond do
      Keyword.get(opts, :quick, false) -> :quick
      Keyword.get(opts, :full, false) -> :full
      true -> :standard
    end
  end

  @spec run_all_categories(atom(), boolean()) :: map()
  defp run_all_categories(mode, verbose) do
    categories = [:quality_gates, :pattern_matching, :storage]

    Enum.reduce(categories, %{}, fn category, acc ->
      if verbose do
        Mix.shell().info("Running #{category} benchmarks...")
      end

      category_results = run_category(to_string(category), mode, verbose)
      Map.merge(acc, category_results)
    end)
  end

  @spec run_category(String.t(), atom(), boolean()) :: map()
  defp run_category(category, mode, verbose) do
    config = Map.get(@benchmark_configs, mode)

    case category do
      "quality_gates" ->
        benchmark_quality_gates(config, verbose)

      "pattern_matching" ->
        benchmark_pattern_matching(config, verbose)

      "storage" ->
        benchmark_storage(config, verbose)

      "memory_safety" ->
        benchmark_memory_safety(config, verbose)

      "compilation" ->
        benchmark_compilation(config, verbose)

      "agent_coordination" ->
        benchmark_agent_coordination(config, verbose)

      _ ->
        Mix.shell().error("Unknown category: #{category}")
        %{}
    end
  end

  @spec benchmark_quality_gates(map(), boolean()) :: map()
  defp benchmark_quality_gates(config, _verbose) do
    Mix.shell().info("Benchmarking Quality Gate Operations...")

    # Prepare test data
    test_files = prepare_test_files()

    benchmarks = %{
      "quality_gate_memory_safety_scan" => fn ->
        scan_for_string_to_atom(test_files)
      end,
      "quality_gate_unsafe_map_access_scan" => fn ->
        scan_for_unsafe_map_access(test_files)
      end,
      "quality_gate_datetime_precision_scan" => fn ->
        scan_for_datetime_precision(test_files)
      end,
      "quality_gate_timing_patterns_scan" => fn ->
        scan_for_timing_patterns(test_files)
      end,
      "quality_gate_todo_triage_scan" => fn ->
        scan_for_todos(test_files)
      end
    }

    run_benchee(benchmarks, config, "quality_gates")
  end

  @spec benchmark_pattern_matching(map(), boolean()) :: map()
  defp benchmark_pattern_matching(config, _verbose) do
    Mix.shell().info("Benchmarking Pattern Matching Operations...")

    # Generate test content
    test_content = generate_test_content(1000)

    # Phoenix safe patterns (from unsafe_map_access)
    phoenix_patterns = [
      ~r/\.assigns\[:/,
      ~r/\bassigns\[:/,
      ~r/@changeset\[:/,
      ~r/\bchangeset\[:/,
      ~r/@form\[:/,
      ~r/\bform\[:/,
      ~r/@socket\.assigns\[:/,
      ~r/socket\.assigns\[:/,
      ~r/conn\.assigns\[:/
    ]

    # DateTime patterns
    datetime_patterns = [
      ~r/DateTime\.utc_now\(\)/,
      ~r/DateTime\.truncate/,
      ~r/\|> DateTime\.truncate/
    ]

    benchmarks = %{
      "pattern_phoenix_safe_match" => fn ->
        Enum.each(test_content, fn line ->
          Enum.any?(phoenix_patterns, &Regex.match?(&1, line))
        end)
      end,
      "pattern_datetime_match" => fn ->
        Enum.each(test_content, fn line ->
          Enum.any?(datetime_patterns, &Regex.match?(&1, line))
        end)
      end,
      "pattern_string_to_atom_match" => fn ->
        Enum.each(test_content, fn line ->
          String.contains?(line, "String.to_atom(")
        end)
      end,
      "pattern_todo_match" => fn ->
        Enum.each(test_content, fn line ->
          Regex.match?(~r/#\s*TODO/, line)
        end)
      end,
      "regex_compilation" => fn ->
        Regex.compile!("\\w\\[:[a-z_][a-z0-9_]*\\]")
      end
    }

    run_benchee(benchmarks, config, "pattern_matching")
  end

  @spec benchmark_storage(map(), boolean()) :: map()
  defp benchmark_storage(config, _verbose) do
    Mix.shell().info("Benchmarking Storage Operations...")

    # Create ETS adapter
    adapter = PrismaticStorageEts.new(table_name: :benchmark_test)

    # Pre-populate for read tests
    for i <- 1..1000 do
      PrismaticStorageEts.put(adapter, "preload_key_#{i}", %{data: "value_#{i}", index: i})
    end

    benchmarks = %{
      "ets_put_single" => fn ->
        key = "bench_#{:rand.uniform(1_000_000)}"
        PrismaticStorageEts.put(adapter, key, %{test: "data"})
      end,
      "ets_get_single" => fn ->
        key = "preload_key_#{:rand.uniform(1000)}"
        PrismaticStorageEts.get(adapter, key)
      end,
      "ets_put_batch_100" => fn ->
        items =
          for i <- 1..100 do
            {"batch_key_#{i}_#{:rand.uniform(1000)}", %{index: i}}
          end

        PrismaticStorageEts.put_batch(adapter, items)
      end,
      "ets_get_batch_100" => fn ->
        keys = for i <- 1..100, do: "preload_key_#{rem(i, 1000) + 1}"
        PrismaticStorageEts.get_batch(adapter, keys)
      end,
      "ets_stream_100" => fn ->
        adapter
        |> PrismaticStorageEts.stream()
        |> Enum.take(100)
      end,
      "ets_query_all" => fn ->
        PrismaticStorageEts.query(adapter, :all)
      end
    }

    run_benchee(benchmarks, config, "storage")
  end

  @spec benchmark_memory_safety(map(), boolean()) :: map()
  defp benchmark_memory_safety(config, _verbose) do
    Mix.shell().info("Benchmarking Memory Safety Operations...")

    test_strings = for i <- 1..100, do: "test_atom_#{i}"
    existing_atoms = [:ok, :error, :test, :benchmark, :quality]

    benchmarks = %{
      "string_to_existing_atom_valid" => fn ->
        Enum.each(existing_atoms, fn atom ->
          atom_string = Atom.to_string(atom)

          try do
            String.to_existing_atom(atom_string)
          rescue
            ArgumentError -> :not_found
          end
        end)
      end,
      "atom_whitelist_check" => fn ->
        whitelist = MapSet.new([:ok, :error, :test, :benchmark, :quality])

        Enum.each(test_strings, fn str ->
          atom =
            try do
              String.to_existing_atom(str)
            rescue
              ArgumentError -> nil
            end

          if atom, do: MapSet.member?(whitelist, atom), else: false
        end)
      end,
      "map_string_key_access" => fn ->
        map = %{"key1" => 1, "key2" => 2, "key3" => 3}
        Enum.each(["key1", "key2", "key3", "key4"], &Map.get(map, &1))
      end
    }

    run_benchee(benchmarks, config, "memory_safety")
  end

  @spec benchmark_compilation(map(), boolean()) :: map()
  defp benchmark_compilation(config, _verbose) do
    Mix.shell().info("Benchmarking Compilation Operations...")

    benchmarks = %{
      "elixir_code_parse" => fn ->
        code = """
        defmodule BenchmarkTest do
          def hello(name) do
            "Hello, " <> name
          end
        end
        """

        Code.string_to_quoted(code)
      end,
      "macro_expansion" => fn ->
        quote do
          defmodule BenchmarkExpand do
            @moduledoc false
            use GenServer

            def start_link(opts) do
              GenServer.start_link(__MODULE__, opts)
            end
          end
        end
        |> Macro.expand(__ENV__)
      end
    }

    run_benchee(benchmarks, config, "compilation")
  end

  @spec benchmark_agent_coordination(map(), boolean()) :: map()
  defp benchmark_agent_coordination(config, _verbose) do
    Mix.shell().info("Benchmarking Agent Coordination Operations...")

    benchmarks = %{
      "agent_message_creation" => fn ->
        %{
          id: generate_uuid(),
          type: :task_request,
          sender: "coordinator",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          payload: %{action: :analyze, target: "benchmark"}
        }
      end,
      "agent_selection_logic" => fn ->
        agents = [
          %{id: "agent1", capabilities: [:analysis, :search], load: 0.3},
          %{id: "agent2", capabilities: [:analysis, :transform], load: 0.7},
          %{id: "agent3", capabilities: [:search, :export], load: 0.2}
        ]

        required = [:analysis]

        agents
        |> Enum.filter(fn a ->
          Enum.all?(required, &(&1 in a.capabilities))
        end)
        |> Enum.min_by(& &1.load, fn -> nil end)
      end
    }

    run_benchee(benchmarks, config, "agent_coordination")
  end

  @spec run_benchee(map(), map(), String.t()) :: map()
  defp run_benchee(benchmarks, config, category) do
    # Use apply/3 to avoid compile-time warning when Benchee is not available
    # The runtime check in run/1 ensures Benchee is loaded before this point
    benchee_opts = [
      time: config.time,
      warmup: config.warmup,
      memory_time: config.memory_time,
      reduction_time: config.reduction_time,
      print: [configuration: false, benchmarking: false],
      formatters: []
    ]

    results = apply(Benchee, :run, [benchmarks, benchee_opts])

    # Transform results to our format
    results.scenarios
    |> Enum.reduce(%{}, fn scenario, acc ->
      key = "#{category}_#{scenario.name}"

      stats = %{
        name: scenario.name,
        category: category,
        iterations: scenario.run_time_data.statistics.sample_size,
        avg_us: scenario.run_time_data.statistics.average,
        min_us: scenario.run_time_data.statistics.minimum,
        max_us: scenario.run_time_data.statistics.maximum,
        median_us: scenario.run_time_data.statistics.median,
        p99_us: scenario.run_time_data.statistics.percentiles[99],
        std_dev_us: scenario.run_time_data.statistics.std_dev,
        memory_bytes: get_memory_usage(scenario),
        ips: scenario.run_time_data.statistics.ips
      }

      Map.put(acc, key, stats)
    end)
  end

  @spec get_memory_usage(map()) :: non_neg_integer()
  defp get_memory_usage(scenario) do
    case scenario.memory_usage_data do
      nil -> 0
      data when is_map(data) -> Map.get(data, :average, 0) || 0
      _ -> 0
    end
  end

  # Test file preparation helpers

  @spec prepare_test_files() :: [String.t()]
  defp prepare_test_files do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.take(50)
  end

  @spec generate_test_content(non_neg_integer()) :: [String.t()]
  defp generate_test_content(lines) do
    sample_lines = [
      "def process(data), do: Map.get(data, :key)",
      "socket.assigns[:current_user]",
      "String.to_atom(input)",
      "DateTime.utc_now() |> DateTime.truncate(:second)",
      # TODO(PLAT-1000): "# TODO: Fix this later", [priority:medium]
      "Process.sleep(100)",
      "Map.get(map, :key)",
      "conn.assigns[:flash]",
      "@changeset[:field]",
      "defmodule Test do"
    ]

    Stream.repeatedly(fn -> Enum.random(sample_lines) end)
    |> Enum.take(lines)
  end

  # Scanning functions (simplified versions for benchmarking)

  @spec scan_for_string_to_atom([String.t()]) :: non_neg_integer()
  defp scan_for_string_to_atom(files) do
    files
    |> Enum.map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          content
          |> String.split("\n")
          |> Enum.count(&String.contains?(&1, "String.to_atom("))

        _ ->
          0
      end
    end)
    |> Enum.sum()
  end

  @spec scan_for_unsafe_map_access([String.t()]) :: non_neg_integer()
  defp scan_for_unsafe_map_access(files) do
    pattern = ~r/\w\[:[a-z_][a-z0-9_]*\]/

    files
    |> Enum.map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          length(Regex.scan(pattern, content))

        _ ->
          0
      end
    end)
    |> Enum.sum()
  end

  @spec scan_for_datetime_precision([String.t()]) :: non_neg_integer()
  defp scan_for_datetime_precision(files) do
    files
    |> Enum.map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          lines = String.split(content, "\n")

          Enum.count(lines, fn line ->
            String.contains?(line, "DateTime.utc_now() |> DateTime.truncate(:second)") and
              not String.contains?(line, "DateTime.truncate")
          end)

        _ ->
          0
      end
    end)
    |> Enum.sum()
  end

  @spec scan_for_timing_patterns([String.t()]) :: non_neg_integer()
  defp scan_for_timing_patterns(files) do
    files
    |> Enum.filter(&String.contains?(&1, "/lib/"))
    |> Enum.map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          content
          |> String.split("\n")
          |> Enum.count(&String.contains?(&1, "Process.sleep"))

        _ ->
          0
      end
    end)
    |> Enum.sum()
  end

  @spec scan_for_todos([String.t()]) :: non_neg_integer()
  defp scan_for_todos(files) do
    pattern = ~r/#\s*TODO/i

    files
    |> Enum.map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          length(Regex.scan(pattern, content))

        _ ->
          0
      end
    end)
    |> Enum.sum()
  end

  # Result processing

  @spec summarize_results(map()) :: map()
  defp summarize_results(results) do
    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      benchmarks: results,
      total_benchmarks: map_size(results),
      categories:
        results
        |> Enum.map(fn {_, v} -> v.category end)
        |> Enum.uniq()
    }
  end

  @spec check_thresholds(map()) :: [{String.t(), float(), :warning | :critical}]
  defp check_thresholds(%{benchmarks: benchmarks}) do
    benchmarks
    |> Enum.flat_map(fn {key, stats} ->
      # Extract threshold key from benchmark key
      threshold_key = extract_threshold_key(key)

      case Map.get(@thresholds, threshold_key) do
        nil ->
          []

        %{warning: warning, critical: critical} ->
          avg = stats.avg_us

          cond do
            avg > critical -> [{key, avg, :critical}]
            avg > warning -> [{key, avg, :warning}]
            true -> []
          end
      end
    end)
  end

  # Memory Safety: Known quality gate threshold keys
  @known_threshold_keys %{
    "memory_safety" => :memory_safety,
    "timing_patterns" => :timing_patterns,
    "guard_functions" => :guard_functions,
    "todo_management" => :todo_management,
    "regression_prevention" => :regression_prevention,
    "compilation" => :compilation,
    "credo" => :credo,
    "dialyzer" => :dialyzer,
    "datetime_precision" => :datetime_precision,
    "unsafe_map_access" => :unsafe_map_access,
    "impl_coverage" => :impl_coverage,
    "performance" => :performance,
    "typespec_coverage" => :typespec_coverage
  }

  @spec extract_threshold_key(String.t()) :: atom()
  defp extract_threshold_key(key) do
    normalized =
      key
      |> String.replace(~r/^[a-z_]+_quality_gate_/, "")
      |> String.replace(~r/^[a-z_]+_/, "")

    # Memory Safety: Use whitelist instead of String.to_atom
    Map.get(@known_threshold_keys, normalized, :unknown)
  end

  @spec check_regression_against_baseline(map(), String.t()) :: [{String.t(), float(), float()}]
  defp check_regression_against_baseline(summary, baseline_path) do
    case File.read(baseline_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, baseline} ->
            compare_with_baseline(summary, baseline)

          _ ->
            []
        end

      _ ->
        []
    end
  end

  @spec compare_with_baseline(map(), map()) :: [{String.t(), float(), float()}]
  defp compare_with_baseline(%{benchmarks: current}, baseline) do
    baseline_benchmarks = Map.get(baseline, "benchmarks", %{})

    current
    |> Enum.flat_map(fn {key, stats} ->
      case Map.get(baseline_benchmarks, key) do
        nil ->
          []

        baseline_stats ->
          baseline_avg = baseline_stats["avg_us"] || 0
          current_avg = stats.avg_us

          # Detect regression if 20% slower
          if baseline_avg > 0 and current_avg > baseline_avg * 1.2 do
            [{key, current_avg, baseline_avg}]
          else
            []
          end
      end
    end)
  end

  @spec update_baseline(map(), String.t()) :: :ok
  defp update_baseline(summary, baseline_path) do
    # Ensure directory exists
    baseline_path |> Path.dirname() |> File.mkdir_p!()

    # Prepare baseline data
    baseline_data = %{
      timestamp: DateTime.to_iso8601(summary.timestamp),
      benchmarks:
        summary.benchmarks
        |> Enum.into(%{}, fn {k, v} ->
          {k,
           %{
             avg_us: v.avg_us,
             min_us: v.min_us,
             max_us: v.max_us,
             p99_us: v.p99_us,
             memory_bytes: v.memory_bytes
           }}
        end)
    }

    File.write!(baseline_path, Jason.encode!(baseline_data, pretty: true))
    :ok
  end

  # Report generation

  @spec generate_report(map(), String.t(), String.t() | nil) :: String.t()
  defp generate_report(summary, format, output) do
    report_content =
      case format do
        "json" -> generate_json_report(summary)
        "html" -> generate_html_report(summary)
        "markdown" -> generate_markdown_report(summary)
        _ -> generate_console_report(summary)
      end

    output_path = output || default_report_path(format)

    if output || format in ["json", "html", "markdown"] do
      File.write!(output_path, report_content)
    end

    output_path
  end

  @spec generate_json_report(map()) :: String.t()
  defp generate_json_report(summary) do
    report = %{
      metadata: %{
        timestamp: DateTime.to_iso8601(summary.timestamp),
        total_benchmarks: summary.total_benchmarks,
        categories: summary.categories,
        platform: %{
          elixir_version: System.version(),
          otp_release: :erlang.system_info(:otp_release) |> to_string()
        }
      },
      thresholds: @thresholds,
      results:
        summary.benchmarks
        |> Enum.into(%{}, fn {k, v} ->
          {k,
           %{
             category: v.category,
             iterations: v.iterations,
             avg_us: v.avg_us,
             min_us: v.min_us,
             max_us: v.max_us,
             median_us: v.median_us,
             p99_us: v.p99_us,
             std_dev_us: v.std_dev_us,
             memory_bytes: v.memory_bytes,
             ips: v.ips,
             status: get_status(k, v.avg_us)
           }}
        end)
    }

    Jason.encode!(report, pretty: true)
  end

  @spec generate_html_report(map()) :: String.t()
  defp generate_html_report(summary) do
    """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Prismatic Platform - Benchmark Report</title>
      <style>
        body { font-family: system-ui, -apple-system, sans-serif; margin: 40px; background: #f5f5f5; }
        .container { max-width: 1200px; margin: 0 auto; background: white; padding: 30px; border-radius: 8px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }
        h1 { color: #333; border-bottom: 2px solid #4f46e5; padding-bottom: 10px; }
        h2 { color: #555; margin-top: 30px; }
        table { width: 100%; border-collapse: collapse; margin: 20px 0; }
        th, td { padding: 12px; text-align: left; border-bottom: 1px solid #ddd; }
        th { background: #4f46e5; color: white; }
        tr:hover { background: #f8f9fa; }
        .status-ok { color: #22c55e; font-weight: bold; }
        .status-warning { color: #f59e0b; font-weight: bold; }
        .status-critical { color: #ef4444; font-weight: bold; }
        .timestamp { color: #666; font-size: 14px; }
        .stats { display: grid; grid-template-columns: repeat(4, 1fr); gap: 20px; margin: 20px 0; }
        .stat-card { background: #f8f9fa; padding: 20px; border-radius: 6px; text-align: center; }
        .stat-value { font-size: 24px; font-weight: bold; color: #4f46e5; }
        .stat-label { color: #666; font-size: 14px; }
      </style>
    </head>
    <body>
      <div class="container">
        <h1>Prismatic Platform - Benchmark Report</h1>
        <p class="timestamp">Generated: #{DateTime.to_iso8601(summary.timestamp)}</p>

        <div class="stats">
          <div class="stat-card">
            <div class="stat-value">#{summary.total_benchmarks}</div>
            <div class="stat-label">Total Benchmarks</div>
          </div>
          <div class="stat-card">
            <div class="stat-value">#{length(summary.categories)}</div>
            <div class="stat-label">Categories</div>
          </div>
          <div class="stat-card">
            <div class="stat-value">#{count_status(summary, :ok)}</div>
            <div class="stat-label">Passing</div>
          </div>
          <div class="stat-card">
            <div class="stat-value">#{count_status(summary, :warning) + count_status(summary, :critical)}</div>
            <div class="stat-label">Violations</div>
          </div>
        </div>

        #{generate_category_tables(summary)}
      </div>
    </body>
    </html>
    """
  end

  @spec generate_category_tables(map()) :: String.t()
  defp generate_category_tables(summary) do
    summary.benchmarks
    |> Enum.group_by(fn {_, v} -> v.category end)
    |> Enum.map(fn {category, benchmarks} ->
      rows =
        benchmarks
        |> Enum.map(fn {key, stats} ->
          status = get_status(key, stats.avg_us)
          status_class = "status-#{status}"

          """
          <tr>
            <td>#{stats.name}</td>
            <td>#{format_us(stats.avg_us)}</td>
            <td>#{format_us(stats.min_us)}</td>
            <td>#{format_us(stats.max_us)}</td>
            <td>#{format_us(stats.p99_us)}</td>
            <td>#{format_bytes(stats.memory_bytes)}</td>
            <td>#{Float.round(stats.ips, 2)}</td>
            <td class="#{status_class}">#{String.upcase(to_string(status))}</td>
          </tr>
          """
        end)
        |> Enum.join("\n")

      """
      <h2>#{String.capitalize(category)}</h2>
      <table>
        <thead>
          <tr>
            <th>Benchmark</th>
            <th>Avg</th>
            <th>Min</th>
            <th>Max</th>
            <th>P99</th>
            <th>Memory</th>
            <th>IPS</th>
            <th>Status</th>
          </tr>
        </thead>
        <tbody>
          #{rows}
        </tbody>
      </table>
      """
    end)
    |> Enum.join("\n")
  end

  @spec generate_markdown_report(map()) :: String.t()
  defp generate_markdown_report(summary) do
    """
    # Prismatic Platform - Benchmark Report

    **Generated**: #{DateTime.to_iso8601(summary.timestamp)}
    **Total Benchmarks**: #{summary.total_benchmarks}
    **Categories**: #{Enum.join(summary.categories, ", ")}

    ## Summary

    | Metric | Value |
    |--------|-------|
    | Total Benchmarks | #{summary.total_benchmarks} |
    | Passing | #{count_status(summary, :ok)} |
    | Warnings | #{count_status(summary, :warning)} |
    | Critical | #{count_status(summary, :critical)} |

    ## Results by Category

    #{generate_markdown_tables(summary)}

    ---
    *Generated by Prismatic Platform Quality Benchmarking System*
    """
  end

  @spec generate_markdown_tables(map()) :: String.t()
  defp generate_markdown_tables(summary) do
    summary.benchmarks
    |> Enum.group_by(fn {_, v} -> v.category end)
    |> Enum.map(fn {category, benchmarks} ->
      rows =
        benchmarks
        |> Enum.map(fn {key, stats} ->
          status = get_status(key, stats.avg_us)
          status_icon = status_to_icon(status)

          "| #{stats.name} | #{format_us(stats.avg_us)} | #{format_us(stats.p99_us)} | #{format_bytes(stats.memory_bytes)} | #{status_icon} |"
        end)
        |> Enum.join("\n")

      """
      ### #{String.capitalize(category)}

      | Benchmark | Avg | P99 | Memory | Status |
      |-----------|-----|-----|--------|--------|
      #{rows}
      """
    end)
    |> Enum.join("\n\n")
  end

  @spec generate_console_report(map()) :: String.t()
  defp generate_console_report(_summary) do
    "Console output printed above"
  end

  @spec print_summary(
          map(),
          [{String.t(), float(), atom()}],
          [{String.t(), float(), float()}],
          String.t()
        ) :: :ok
  defp print_summary(summary, threshold_violations, regression_violations, report_path) do
    Mix.shell().info("""

    ===============================================================================
    BENCHMARK SUMMARY
    ===============================================================================
    Timestamp: #{DateTime.to_iso8601(summary.timestamp)}
    Total Benchmarks: #{summary.total_benchmarks}
    Categories: #{Enum.join(summary.categories, ", ")}

    Results:
    """)

    summary.benchmarks
    |> Enum.group_by(fn {_, v} -> v.category end)
    |> Enum.each(fn {category, benchmarks} ->
      Mix.shell().info("\n  #{String.capitalize(category)}:")

      benchmarks
      |> Enum.sort_by(fn {_, v} -> v.avg_us end)
      |> Enum.each(fn {key, stats} ->
        status = get_status(key, stats.avg_us)
        icon = status_to_icon(status)

        Mix.shell().info(
          "    #{icon} #{String.pad_trailing(stats.name, 40)} #{String.pad_leading(format_us(stats.avg_us), 12)} avg, #{String.pad_leading(format_us(stats.p99_us), 12)} p99"
        )
      end)
    end)

    if threshold_violations != [] do
      Mix.shell().info("""

      Threshold Violations:
      """)

      Enum.each(threshold_violations, fn {name, value, level} ->
        icon = if level == :critical, do: "[CRITICAL]", else: "[WARNING]"
        Mix.shell().error("  #{icon} #{name}: #{format_us(value)}")
      end)
    end

    if regression_violations != [] do
      Mix.shell().info("""

      Performance Regressions:
      """)

      Enum.each(regression_violations, fn {name, current, baseline} ->
        pct = Float.round((current - baseline) / baseline * 100, 1)

        Mix.shell().error(
          "  [REGRESSION] #{name}: #{format_us(current)} (was #{format_us(baseline)}, +#{pct}%)"
        )
      end)
    end

    Mix.shell().info("""

    Report saved to: #{report_path}
    ===============================================================================
    """)

    :ok
  end

  # Utility functions

  @spec get_status(String.t(), float()) :: :ok | :warning | :critical
  defp get_status(key, avg_us) do
    threshold_key = extract_threshold_key(key)

    case Map.get(@thresholds, threshold_key) do
      nil ->
        :ok

      %{warning: warning, critical: critical} ->
        cond do
          avg_us > critical -> :critical
          avg_us > warning -> :warning
          true -> :ok
        end
    end
  end

  @spec count_status(map(), atom()) :: non_neg_integer()
  defp count_status(summary, status) do
    summary.benchmarks
    |> Enum.count(fn {key, stats} ->
      get_status(key, stats.avg_us) == status
    end)
  end

  @spec status_to_icon(atom()) :: String.t()
  defp status_to_icon(:ok), do: "[OK]"
  defp status_to_icon(:warning), do: "[WARN]"
  defp status_to_icon(:critical), do: "[CRIT]"

  @spec format_us(float() | nil) :: String.t()
  defp format_us(nil), do: "N/A"

  defp format_us(us) when is_float(us) or is_integer(us) do
    cond do
      us >= 1_000_000 -> "#{Float.round(us / 1_000_000, 2)}s"
      us >= 1_000 -> "#{Float.round(us / 1_000, 2)}ms"
      true -> "#{Float.round(us * 1.0, 2)}us"
    end
  end

  @spec format_bytes(non_neg_integer()) :: String.t()
  defp format_bytes(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 2)} GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 2)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_bytes(_), do: "N/A"

  @spec generate_uuid() :: String.t()
  defp generate_uuid do
    <<u0::48, _::4, u1::12, _::2, u2::62>> = :crypto.strong_rand_bytes(16)

    <<u0::48, 4::4, u1::12, 2::2, u2::62>>
    |> Base.encode16(case: :lower)
    |> String.replace(~r/(.{8})(.{4})(.{4})(.{4})(.{12})/, "\\1-\\2-\\3-\\4-\\5")
  end

  @spec ensure_reports_dir() :: :ok
  defp ensure_reports_dir do
    File.mkdir_p!(".claude/reports/performance")
    :ok
  end

  @spec default_baseline_path() :: String.t()
  defp default_baseline_path do
    ".claude/reports/performance/.benchmark_baseline.json"
  end

  @spec default_report_path(String.t()) :: String.t()
  defp default_report_path(format) do
    timestamp =
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_date() |> Date.to_iso8601()

    ext =
      case format do
        "json" -> "json"
        "html" -> "html"
        "markdown" -> "md"
        _ -> "txt"
      end

    ".claude/reports/performance/#{timestamp}-benchmark-report.#{ext}"
  end
end
