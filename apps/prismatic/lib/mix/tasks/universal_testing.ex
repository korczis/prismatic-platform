defmodule Mix.Tasks.UniversalTesting do
  use Mix.Task

  @shortdoc "Universal testing enforcement for ANY platform component"

  @moduledoc """
  Universal Testing Enforcement Framework.

  Auto-discovers, classifies, and enforces comprehensive testing
  for ANY platform component without hardcoded limitations.

  ## Commands

      mix universal_testing discover [--auto-scan] [--verbose]
      mix universal_testing enforce [component] [--all] [--strict]
      mix universal_testing generate [component] [--all]
      mix universal_testing evolve [--force]
      mix universal_testing audit [--report] [--format=json|markdown]
      mix universal_testing status [--summary]

  ## Authority

  META-CONSTITUTIONAL (overrides all other testing policies).
  Policy: .aiad/policies/universal-testing-enforcement-metaframework.policy.md
  Agent: .aiad/agents/universal-testing-enforcer.agent.md
  """

  @switches [
    auto_scan: :boolean,
    verbose: :boolean,
    all: :boolean,
    strict: :boolean,
    force: :boolean,
    report: :boolean,
    format: :string,
    summary: :boolean,
    help: :boolean
  ]

  @aliases [
    h: :help,
    v: :verbose,
    a: :all,
    s: :strict,
    f: :force,
    r: :report
  ]

  @impl Mix.Task
  def run(args) do
    {opts, remaining_args, _} = OptionParser.parse(args, strict: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
    else
      execute_command(remaining_args, opts)
    end
  end

  defp execute_command(["discover" | _], opts), do: run_discovery(opts)
  defp execute_command(["enforce" | rest], opts), do: run_enforcement(rest, opts)
  defp execute_command(["generate" | rest], opts), do: run_generation(rest, opts)
  defp execute_command(["evolve" | _], opts), do: run_evolution(opts)
  defp execute_command(["audit" | _], opts), do: run_audit(opts)
  defp execute_command(["status" | rest], opts), do: run_status(rest, opts)
  defp execute_command([], _opts), do: show_usage()

  defp execute_command([unknown | _], _opts) do
    Mix.shell().error("Unknown command: #{unknown}")
    show_usage()
  end

  # --- Discovery ---

  defp run_discovery(opts) do
    Mix.shell().info("Universal Component Discovery")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("")

    if Map.get(opts, :auto_scan) do
      Mix.shell().info("Initiating automatic platform scan...")
      Mix.shell().info("")

      apps = discover_umbrella_apps()
      routes = discover_routes(apps)
      modules = discover_public_modules(apps)
      genservers = discover_genservers(apps)

      Mix.shell().info("DISCOVERY RESULTS")
      Mix.shell().info(String.duplicate("-", 50))
      Mix.shell().info("  Umbrella apps:     #{length(apps)}")
      Mix.shell().info("  HTTP routes:       #{length(routes)}")
      Mix.shell().info("  Public modules:    #{length(modules)}")
      Mix.shell().info("  GenServer procs:   #{length(genservers)}")
      Mix.shell().info("")

      if Map.get(opts, :verbose) do
        Mix.shell().info("DISCOVERED ROUTES:")

        Enum.each(routes, fn {method, path, plug, action} ->
          Mix.shell().info(
            "  #{String.pad_trailing(String.upcase(to_string(method)), 7)} #{String.pad_trailing(path, 40)} #{inspect(plug)}.#{action}"
          )
        end)

        Mix.shell().info("")

        Mix.shell().info("DISCOVERED GENSERVERS:")

        Enum.each(genservers, fn mod ->
          Mix.shell().info("  #{inspect(mod)}")
        end)

        Mix.shell().info("")
      end

      coverage = analyze_test_coverage(routes, modules, genservers)
      print_coverage_report(coverage)
    else
      Mix.shell().info("Use --auto-scan to automatically discover all components")
    end
  end

  defp discover_umbrella_apps do
    apps_path = Path.join(Mix.Project.config()[:apps_path] || "apps", "")

    apps_path
    |> File.ls!()
    |> Enum.filter(fn dir ->
      File.dir?(Path.join(apps_path, dir)) and
        File.exists?(Path.join([apps_path, dir, "mix.exs"]))
    end)
    |> Enum.sort()
  end

  defp discover_routes(apps) do
    router_modules =
      apps
      |> Enum.flat_map(fn app ->
        try do
          app_atom = String.to_existing_atom(app)

          case Application.spec(app_atom, :modules) do
            nil -> []
            modules -> Enum.filter(modules, &router_module?/1)
          end
        rescue
          ArgumentError -> []
        end
      end)

    # Also try to find routers by naming convention
    convention_routers =
      [PrismaticWeb.Router, PrismaticApi.Router]
      |> Enum.filter(&Code.ensure_loaded?/1)

    all_routers = Enum.uniq(router_modules ++ convention_routers)

    all_routers
    |> Enum.flat_map(&extract_routes/1)
    |> Enum.sort_by(fn {_method, path, _plug, _action} -> path end)
  end

  defp router_module?(module) do
    Code.ensure_loaded?(module) and
      function_exported?(module, :__routes__, 0)
  end

  defp extract_routes(router) do
    if function_exported?(router, :__routes__, 0) do
      router.__routes__()
      |> Enum.map(fn route ->
        {route.verb, route.path, route.plug, route.plug_opts}
      end)
    else
      []
    end
  rescue
    UndefinedFunctionError -> []
    RuntimeError -> []
  end

  defp discover_public_modules(apps) do
    apps
    |> Enum.flat_map(fn app ->
      try do
        app_atom = String.to_existing_atom(app)

        case Application.spec(app_atom, :modules) do
          nil -> []
          modules -> modules
        end
      rescue
        ArgumentError -> []
      end
    end)
    |> Enum.filter(fn mod ->
      Code.ensure_loaded?(mod) and
        has_public_functions?(mod) and
        not test_module?(mod) and
        not mix_task_module?(mod)
    end)
    |> Enum.sort()
  end

  defp has_public_functions?(module) do
    module.__info__(:functions)
    |> Enum.any?(fn {name, _arity} ->
      not String.starts_with?(to_string(name), "_")
    end)
  rescue
    _e in [RuntimeError, ArgumentError] -> false
  end

  defp test_module?(module) do
    name = to_string(module)
    String.contains?(name, "Test") or String.contains?(name, ".Support.")
  end

  defp mix_task_module?(module) do
    name = to_string(module)
    String.starts_with?(name, "Elixir.Mix.Tasks.")
  end

  defp discover_genservers(apps) do
    apps
    |> Enum.flat_map(fn app ->
      try do
        app_atom = String.to_existing_atom(app)

        case Application.spec(app_atom, :modules) do
          nil -> []
          modules -> Enum.filter(modules, &genserver_module?/1)
        end
      rescue
        ArgumentError -> []
      end
    end)
    |> Enum.sort()
  end

  defp genserver_module?(module) do
    Code.ensure_loaded?(module) and
      (implements_behaviour?(module, GenServer) or
         implements_behaviour?(module, :gen_server))
  end

  defp implements_behaviour?(module, behaviour) do
    behaviours =
      module.module_info(:attributes)
      |> Keyword.get_values(:behaviour)
      |> List.flatten()

    behaviour in behaviours
  rescue
    _e in [RuntimeError, ArgumentError] -> false
  end

  # --- Coverage Analysis ---

  defp analyze_test_coverage(routes, modules, genservers) do
    test_files = discover_test_files()
    benchmark_files = discover_benchmark_files()

    route_coverage = analyze_route_coverage(routes, test_files)
    module_coverage = analyze_module_coverage(modules, test_files)
    genserver_coverage = analyze_genserver_coverage(genservers, test_files)
    benchmark_coverage = analyze_benchmark_coverage(routes, benchmark_files)

    %{
      routes: route_coverage,
      modules: module_coverage,
      genservers: genserver_coverage,
      benchmarks: benchmark_coverage,
      test_file_count: length(test_files),
      benchmark_file_count: length(benchmark_files)
    }
  end

  defp discover_test_files do
    Path.wildcard("apps/*/test/**/*_test.exs") ++
      Path.wildcard("test/**/*_test.exs")
  end

  defp discover_benchmark_files do
    Path.wildcard("apps/*/benchmarks/**/*.exs") ++
      Path.wildcard("benchmarks/**/*.exs")
  end

  defp analyze_route_coverage(routes, test_files) do
    test_content = read_test_contents(test_files)
    total = length(routes)

    tested =
      routes
      |> Enum.count(fn {_method, path, _plug, _action} ->
        path_pattern = String.replace(path, ~r/:[^\/]+/, "")

        String.contains?(test_content, path_pattern) or
          String.contains?(test_content, path)
      end)

    %{total: total, tested: tested, coverage: safe_percentage(tested, total)}
  end

  defp analyze_module_coverage(modules, test_files) do
    total = length(modules)

    tested =
      modules
      |> Enum.count(fn mod ->
        test_module_name = to_string(mod) <> "Test"

        Enum.any?(test_files, fn f -> String.contains?(f, module_to_test_path(mod)) end) or
          Enum.any?(test_files, fn f ->
            content = File.read!(f)

            String.contains?(content, test_module_name) or
              String.contains?(content, inspect(mod))
          end)
      end)

    %{total: total, tested: tested, coverage: safe_percentage(tested, total)}
  end

  defp analyze_genserver_coverage(genservers, test_files) do
    total = length(genservers)

    tested =
      genservers
      |> Enum.count(fn mod ->
        mod_str = inspect(mod)

        Enum.any?(test_files, fn f ->
          content = File.read!(f)
          String.contains?(content, mod_str)
        end)
      end)

    %{total: total, tested: tested, coverage: safe_percentage(tested, total)}
  end

  defp analyze_benchmark_coverage(routes, benchmark_files) do
    total = length(routes)

    benchmarked =
      if benchmark_files != [] do
        bench_content = read_test_contents(benchmark_files)

        routes
        |> Enum.count(fn {_method, path, _plug, _action} ->
          String.contains?(bench_content, path)
        end)
      else
        0
      end

    %{total: total, benchmarked: benchmarked, coverage: safe_percentage(benchmarked, total)}
  end

  defp read_test_contents(files) do
    files
    |> Enum.take(500)
    |> Enum.map(&File.read!/1)
    |> Enum.join("\n")
  rescue
    _e in [RuntimeError, ArgumentError] -> ""
  end

  defp module_to_test_path(module) do
    module
    |> to_string()
    |> String.replace("Elixir.", "")
    |> Macro.underscore()
    |> String.replace("/", "_")
  end

  defp safe_percentage(_n, 0), do: 0.0
  defp safe_percentage(n, total), do: Float.round(n / total * 100, 1)

  defp print_coverage_report(coverage) do
    Mix.shell().info("TESTING COVERAGE REPORT")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("")
    Mix.shell().info("Test files found:      #{coverage.test_file_count}")
    Mix.shell().info("Benchmark files found: #{coverage.benchmark_file_count}")
    Mix.shell().info("")
    Mix.shell().info("ROUTE COVERAGE:")
    Mix.shell().info("  Total routes:   #{coverage.routes.total}")
    Mix.shell().info("  Tested routes:  #{coverage.routes.tested}")
    Mix.shell().info("  Coverage:       #{coverage.routes.coverage}%")
    print_coverage_bar(coverage.routes.coverage)
    Mix.shell().info("")
    Mix.shell().info("MODULE COVERAGE:")
    Mix.shell().info("  Total modules:  #{coverage.modules.total}")
    Mix.shell().info("  Tested modules: #{coverage.modules.tested}")
    Mix.shell().info("  Coverage:       #{coverage.modules.coverage}%")
    print_coverage_bar(coverage.modules.coverage)
    Mix.shell().info("")
    Mix.shell().info("GENSERVER COVERAGE:")
    Mix.shell().info("  Total procs:    #{coverage.genservers.total}")
    Mix.shell().info("  Tested procs:   #{coverage.genservers.tested}")
    Mix.shell().info("  Coverage:       #{coverage.genservers.coverage}%")
    print_coverage_bar(coverage.genservers.coverage)
    Mix.shell().info("")
    Mix.shell().info("BENCHMARK COVERAGE:")
    Mix.shell().info("  Total routes:      #{coverage.benchmarks.total}")
    Mix.shell().info("  Benchmarked:       #{coverage.benchmarks.benchmarked}")
    Mix.shell().info("  Coverage:          #{coverage.benchmarks.coverage}%")
    print_coverage_bar(coverage.benchmarks.coverage)
    Mix.shell().info("")

    overall = calculate_overall_score(coverage)
    Mix.shell().info("OVERALL COMPLIANCE SCORE: #{overall}%")
    Mix.shell().info("")

    if overall < 100.0 do
      Mix.shell().info("ENFORCEMENT STATUS: VIOLATIONS DETECTED")
      Mix.shell().info("Action required: achieve 100% coverage across all categories")
    else
      Mix.shell().info("ENFORCEMENT STATUS: FULLY COMPLIANT")
    end
  end

  defp print_coverage_bar(percentage) do
    filled = round(percentage / 2)
    empty = 50 - filled
    bar = String.duplicate("#", filled) <> String.duplicate("-", empty)
    Mix.shell().info("  [#{bar}]")
  end

  defp calculate_overall_score(coverage) do
    scores = [
      coverage.routes.coverage,
      coverage.modules.coverage,
      coverage.genservers.coverage,
      coverage.benchmarks.coverage
    ]

    Float.round(Enum.sum(scores) / length(scores), 1)
  end

  # --- Enforcement ---

  defp run_enforcement(args, opts) do
    Mix.shell().info("Universal Testing Enforcement")
    Mix.shell().info(String.duplicate("=", 50))

    case {args, Map.get(opts, :all)} do
      {_, true} ->
        Mix.shell().info("Enforcing testing requirements for ALL components...")
        run_discovery(Keyword.put(opts, :auto_scan, true))

      {[component_id], _} ->
        Mix.shell().info("Enforcing for component: #{component_id}")
        Mix.shell().info("(targeted enforcement not yet implemented)")

      {[], _} ->
        Mix.shell().info("Specify --all or a component identifier")
    end
  end

  # --- Generation ---

  defp run_generation(args, opts) do
    Mix.shell().info("Universal Test Generation")
    Mix.shell().info(String.duplicate("=", 50))

    case {args, Map.get(opts, :all)} do
      {[component_id], _} ->
        Mix.shell().info("Generating tests for: #{component_id}")
        Mix.shell().info("(test generation not yet implemented)")

      {[], true} ->
        Mix.shell().info("Generating tests for ALL missing components...")
        Mix.shell().info("(bulk generation not yet implemented)")

      {[], _} ->
        Mix.shell().info("Specify a component or use --all")
    end
  end

  # --- Evolution ---

  defp run_evolution(opts) do
    Mix.shell().info("Framework Meta-Evolution")
    Mix.shell().info(String.duplicate("=", 50))

    if Map.get(opts, :force) do
      Mix.shell().info("Forcing meta-evolution cycle...")
    else
      Mix.shell().info("Analyzing evolution opportunities...")
    end

    Mix.shell().info("(evolution engine not yet implemented)")
  end

  # --- Audit ---

  defp run_audit(opts) do
    Mix.shell().info("Universal Testing Audit")
    Mix.shell().info(String.duplicate("=", 50))

    format = opts[:format] || "summary"
    Mix.shell().info("Running audit (format: #{format})...")
    run_discovery(Keyword.put(opts, :auto_scan, true))
  end

  # --- Status ---

  defp run_status(args, opts) do
    Mix.shell().info("Universal Testing Status")
    Mix.shell().info(String.duplicate("=", 50))

    case args do
      [component_id] ->
        Mix.shell().info("Status for: #{component_id}")
        Mix.shell().info("(component status not yet implemented)")

      [] ->
        if Map.get(opts, :summary) do
          run_discovery(Keyword.merge(opts, auto_scan: true))
        else
          Mix.shell().info("Framework Status: ACTIVE")
          Mix.shell().info("Authority: META-CONSTITUTIONAL")
          Mix.shell().info("Scope: UNIVERSAL")
          Mix.shell().info("")
          Mix.shell().info("Use --summary for coverage analysis")
        end
    end
  end

  # --- Usage ---

  defp show_usage do
    Mix.shell().info("Universal Testing Enforcement Framework")
    Mix.shell().info("")
    Mix.shell().info("Commands:")
    Mix.shell().info("  discover  Auto-discover all testable components")
    Mix.shell().info("  enforce   Enforce 100% testing coverage")
    Mix.shell().info("  generate  Generate test suites")
    Mix.shell().info("  evolve    Trigger framework evolution")
    Mix.shell().info("  audit     Comprehensive testing audit")
    Mix.shell().info("  status    Testing framework status")
    Mix.shell().info("")
    Mix.shell().info("Example: mix universal_testing discover --auto-scan --verbose")
  end
end
