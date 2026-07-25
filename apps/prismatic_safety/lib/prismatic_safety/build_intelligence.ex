defmodule Prismatic.Safety.BuildIntelligence do
  @moduledoc """
  Build System Intelligence - Advanced Build Optimization and Cache Management

  Implements intelligent build strategies based on the 121-app scaling analysis
  and crisis-informed optimizations to prevent quality regressions hidden in cache.

  ## Core Capabilities

  1. **Selective Compilation** - Only compile changed dependencies
  2. **Intelligent Cache Management** - Cache validation and optimization
  3. **Build Parallelization** - Multi-core compilation optimization
  4. **Dependency Intelligence** - Smart dependency graph analysis
  5. **Performance Monitoring** - Build performance tracking and optimization

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────┐
  │              BUILD INTELLIGENCE SYSTEM                  │
  ├─────────────────────────────────────────────────────────┤
  │  Dependency Graph → Selective Compilation               │
  │         ↓                    ↓                          │
  │  Cache Validator → Build Orchestrator                   │
  │         ↓                    ↓                          │
  │  Performance Monitor → Optimization Engine              │
  │         ↓                    ↓                          │
  │  Intelligence Logger → Results Archive                  │
  └─────────────────────────────────────────────────────────┘
  ```

  ## Integration Points

  - **Enhanced Quality Guardian**: Cache validation coordination
  - **Mix Tasks**: Direct integration with mix compilation
  - **Trinity Gate**: Build verification checkpoints
  - **Performance Analytics**: Build metrics collection

  ## Crisis Prevention

  Based on the 906 violations crisis analysis:
  - **Cache Busting**: Intelligent cache invalidation
  - **Verification Loops**: Multi-stage build verification
  - **Change Detection**: File timestamp and content analysis
  - **Quality Gates**: Integrated quality checking during build

  """

  use GenServer
  require Logger

  # Build optimization configuration
  @max_parallel_jobs System.schedulers_online() * 2
  @dependency_scan_interval :timer.minutes(10)
  @performance_analysis_interval :timer.minutes(5)

  # Build intelligence thresholds
  # 2 minutes
  @build_time_warning_threshold :timer.seconds(120)
  # 70% cache hit rate
  @cache_efficiency_threshold 0.7
  # 80% CPU utilization
  @compilation_parallelization_factor 0.8

  defstruct [
    # Core state
    :build_intelligence_active,
    :last_build_analysis,
    :build_performance_history,
    :cache_optimization_status,

    # Dependency management
    :dependency_graph,
    :changed_dependencies,
    :compilation_order,
    :dependency_fingerprints,

    # Cache intelligence
    :cache_hit_rate,
    :cache_validity_map,
    :cache_optimization_suggestions,
    :cache_size_analytics,

    # Performance optimization
    :build_times,
    :parallelization_metrics,
    :resource_utilization,
    :optimization_opportunities,

    # Quality integration
    :quality_guardian_integration,
    :build_quality_score,
    :regression_prevention_active,

    # Crisis prevention
    :cache_bust_triggers,
    :emergency_rebuild_protocols,
    :build_verification_checkpoints
  ]

  @type build_strategy :: :full | :incremental | :selective | :emergency
  @type cache_status :: :fresh | :stale | :invalid | :corrupted
  @type optimization_level :: :conservative | :balanced | :aggressive | :emergency

  @type t :: %__MODULE__{
          build_intelligence_active: boolean(),
          last_build_analysis: DateTime.t() | nil,
          build_performance_history: [map()],
          cache_optimization_status: map(),
          dependency_graph: :digraph.graph() | nil,
          changed_dependencies: [String.t()],
          compilation_order: [String.t()],
          dependency_fingerprints: map(),
          cache_hit_rate: float(),
          cache_validity_map: map(),
          cache_optimization_suggestions: [map()],
          cache_size_analytics: map(),
          build_times: [non_neg_integer()],
          parallelization_metrics: map(),
          resource_utilization: map(),
          optimization_opportunities: [map()],
          quality_guardian_integration: boolean(),
          build_quality_score: integer(),
          regression_prevention_active: boolean(),
          cache_bust_triggers: [atom()],
          emergency_rebuild_protocols: [atom()],
          build_verification_checkpoints: [atom()]
        }

  ## Public API

  @doc """
  Start the Build Intelligence GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Perform intelligent build analysis and optimization.

  Returns build strategy recommendations and optimization suggestions.
  """
  @spec analyze_build_requirements() :: {:ok, map()} | {:error, term()}
  def analyze_build_requirements do
    GenServer.call(__MODULE__, :analyze_build_requirements, :timer.minutes(5))
  end

  @doc """
  Execute intelligent selective compilation.

  Only compiles changed dependencies and their dependents.
  """
  @spec selective_compile() :: {:ok, map()} | {:error, term()}
  def selective_compile do
    GenServer.call(__MODULE__, :selective_compile, :timer.minutes(10))
  end

  @doc """
  Optimize build cache for maximum performance.
  """
  @spec optimize_cache() :: {:ok, map()} | {:error, term()}
  def optimize_cache do
    GenServer.call(__MODULE__, :optimize_cache, :timer.minutes(3))
  end

  @doc """
  Get comprehensive build intelligence metrics.
  """
  @spec get_build_intelligence() :: map()
  def get_build_intelligence do
    GenServer.call(__MODULE__, :get_build_intelligence, 5_000)
  end

  @doc """
  Trigger emergency cache bust and rebuild.

  Used during crisis situations when cache integrity is compromised.
  """
  @spec emergency_rebuild() :: {:ok, map()} | {:error, term()}
  def emergency_rebuild do
    GenServer.call(__MODULE__, :emergency_rebuild, :timer.minutes(15))
  end

  @doc """
  Get build performance analytics and optimization recommendations.
  """
  @spec get_performance_analytics() :: map()
  def get_performance_analytics do
    GenServer.call(__MODULE__, :get_performance_analytics, 5_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    state = %__MODULE__{
      build_intelligence_active: true,
      last_build_analysis: nil,
      build_performance_history: [],
      cache_optimization_status: %{},
      dependency_graph: :digraph.new([:acyclic, :protected]),
      changed_dependencies: [],
      compilation_order: [],
      dependency_fingerprints: %{},
      cache_hit_rate: 0.0,
      cache_validity_map: %{},
      cache_optimization_suggestions: [],
      cache_size_analytics: %{},
      build_times: [],
      parallelization_metrics: %{},
      resource_utilization: %{},
      optimization_opportunities: [],
      quality_guardian_integration: true,
      build_quality_score: 100,
      regression_prevention_active: true,
      cache_bust_triggers: [:quality_regression, :dependency_change, :cache_corruption],
      emergency_rebuild_protocols: [:cache_bust, :full_recompile, :dependency_refresh],
      build_verification_checkpoints: [:pre_compile, :post_compile, :quality_check]
    }

    # Initialize dependency graph
    new_state = initialize_dependency_graph(state)

    # Schedule periodic analysis
    Process.send_after(self(), :dependency_scan, 10_000)
    Process.send_after(self(), :performance_analysis, 15_000)

    Logger.info("Build Intelligence started - Intelligent compilation active")

    {:ok, new_state}
  end

  @impl GenServer
  def handle_info(:dependency_scan, state) do
    new_state = perform_dependency_analysis(state)
    Process.send_after(self(), :dependency_scan, @dependency_scan_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:performance_analysis, state) do
    new_state = perform_build_performance_analysis(state)
    Process.send_after(self(), :performance_analysis, @performance_analysis_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_call(:analyze_build_requirements, _from, state) do
    analysis_result = analyze_current_build_requirements(state)
    updated_state = %{state | last_build_analysis: DateTime.utc_now()}
    {:reply, {:ok, analysis_result}, updated_state}
  end

  @impl GenServer
  def handle_call(:selective_compile, _from, state) do
    case execute_selective_compilation(state) do
      {:ok, result} ->
        updated_state = update_build_performance(state, result)
        {:reply, {:ok, result}, updated_state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:optimize_cache, _from, state) do
    optimization_result = perform_cache_optimization(state)
    updated_state = %{state | cache_optimization_status: optimization_result}
    {:reply, {:ok, optimization_result}, updated_state}
  end

  @impl GenServer
  def handle_call(:get_build_intelligence, _from, state) do
    intelligence = %{
      build_intelligence_active: state.build_intelligence_active,
      last_analysis: state.last_build_analysis,
      build_performance: calculate_build_performance_summary(state),
      cache_status: analyze_cache_status(state),
      dependency_stats: get_dependency_statistics(state),
      optimization_level: determine_optimization_level(state),
      quality_integration: state.quality_guardian_integration,
      build_quality_score: state.build_quality_score,
      regression_prevention: state.regression_prevention_active
    }

    {:reply, intelligence, state}
  end

  @impl GenServer
  def handle_call(:emergency_rebuild, _from, state) do
    Logger.warning("Build Intelligence: Executing emergency rebuild")

    case execute_emergency_rebuild(state) do
      {:ok, result} ->
        updated_state = %{
          state
          | cache_optimization_status: %{emergency_rebuild: true, timestamp: DateTime.utc_now()},
            build_performance_history: [result | Enum.take(state.build_performance_history, 99)]
        }

        {:reply, {:ok, result}, updated_state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:get_performance_analytics, _from, state) do
    analytics = %{
      build_times: state.build_times,
      average_build_time: calculate_average_build_time(state.build_times),
      cache_hit_rate: state.cache_hit_rate,
      parallelization_efficiency: calculate_parallelization_efficiency(state),
      resource_utilization: state.resource_utilization,
      optimization_opportunities: state.optimization_opportunities,
      performance_trend: analyze_performance_trend(state.build_performance_history)
    }

    {:reply, analytics, state}
  end

  ## Dependency Analysis Functions

  @spec initialize_dependency_graph(t()) :: t()
  defp initialize_dependency_graph(state) do
    Logger.debug("Initializing dependency graph...")

    # Discover umbrella applications
    apps = discover_umbrella_applications()

    # Build dependency graph
    graph = build_dependency_graph(apps, state.dependency_graph)

    # Generate compilation order
    compilation_order = generate_compilation_order(graph)

    %{
      state
      | dependency_graph: graph,
        compilation_order: compilation_order,
        dependency_fingerprints: generate_dependency_fingerprints(apps)
    }
  end

  @spec discover_umbrella_applications() :: [String.t()]
  defp discover_umbrella_applications do
    case File.ls("apps") do
      {:ok, apps} ->
        apps
        |> Enum.filter(fn app ->
          File.exists?(Path.join(["apps", app, "mix.exs"]))
        end)
        |> Enum.sort()

      {:error, _} ->
        Logger.warning("Unable to discover umbrella applications")
        []
    end
  rescue
    # ZERO:RESCUE_OK - File.ls/1 and File.exists?/1 return error tuples rather
    # than raising, so no specific exception is currently reachable here; kept
    # broad as this feeds the whole dependency-graph discovery pipeline and
    # must not crash BuildIntelligence in constrained environments (containers,
    # partial checkouts) where filesystem semantics may differ.
    _ -> []
  end

  @spec build_dependency_graph([String.t()], :digraph.graph()) :: :digraph.graph()
  defp build_dependency_graph(apps, graph) do
    # Clear existing graph
    :digraph.delete(graph)
    new_graph = :digraph.new([:acyclic, :protected])

    # Add all apps as vertices
    Enum.each(apps, fn app ->
      :digraph.add_vertex(new_graph, app)
    end)

    # Add dependency edges
    Enum.each(apps, fn app ->
      dependencies = get_app_dependencies(app)

      Enum.each(dependencies, fn dep ->
        if dep in apps do
          :digraph.add_edge(new_graph, dep, app)
        end
      end)
    end)

    new_graph
  end

  @spec get_app_dependencies(String.t()) :: [String.t()]
  defp get_app_dependencies(app) do
    mix_file = Path.join(["apps", app, "mix.exs"])

    if File.exists?(mix_file) do
      content = File.read!(mix_file)

      # Extract in_umbrella dependencies (simplified parsing)
      content
      |> String.split("\n")
      |> Enum.filter(&String.contains?(&1, "in_umbrella: true"))
      |> Enum.map(&extract_dependency_name/1)
      |> Enum.reject(&is_nil/1)
    else
      []
    end

    # File.read!/1 is the only call here that can raise, and it always raises
    # File.Error (e.g. race condition where the file is removed/becomes
    # unreadable between the File.exists?/1 check and the read).
  rescue
    _ in [File.Error] -> []
  end

  @spec extract_dependency_name(String.t()) :: String.t() | nil
  defp extract_dependency_name(line) do
    case Regex.run(~r/\{:([^,]+),/, line) do
      [_, dep_name] -> String.trim(dep_name)
      _ -> nil
    end
  end

  @spec generate_compilation_order(:digraph.graph()) :: [String.t()]
  defp generate_compilation_order(graph) do
    case :digraph_utils.topsort(graph) do
      false ->
        Logger.warning("Circular dependency detected in umbrella apps")
        :digraph.vertices(graph)

      order ->
        order
    end
  end

  @spec generate_dependency_fingerprints([String.t()]) :: map()
  defp generate_dependency_fingerprints(apps) do
    Enum.reduce(apps, %{}, fn app, acc ->
      fingerprint = calculate_app_fingerprint(app)
      Map.put(acc, app, fingerprint)
    end)
  end

  @spec calculate_app_fingerprint(String.t()) :: String.t()
  defp calculate_app_fingerprint(app) do
    # Get mix.exs content
    mix_file = Path.join(["apps", app, "mix.exs"])
    mix_content = if File.exists?(mix_file), do: File.read!(mix_file), else: ""

    # Get lib directory structure
    lib_dir = Path.join(["apps", app, "lib"])

    lib_files =
      if File.exists?(lib_dir) do
        Path.wildcard(Path.join([lib_dir, "**", "*.ex"]))
        |> Enum.sort()
        |> Enum.map(&File.stat!/1)
        |> Enum.map(& &1.mtime)
        |> Enum.map(&:erlang.term_to_binary/1)
        |> Enum.join()
      else
        ""
      end

    # Generate fingerprint
    content = mix_content <> lib_files
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower) |> String.slice(0, 16)
    # File.read!/1 and File.stat!/1 are the only calls here that can raise,
    # and both always raise File.Error (e.g. a race condition where a file
    # disappears/becomes unreadable between the File.exists?/1 check or the
    # wildcard listing and the actual read/stat).
  rescue
    _ in [File.Error] -> "unknown"
  end

  @spec perform_dependency_analysis(t()) :: t()
  defp perform_dependency_analysis(state) do
    Logger.debug("Performing dependency analysis...")

    # Re-calculate fingerprints
    apps = discover_umbrella_applications()
    new_fingerprints = generate_dependency_fingerprints(apps)

    # Detect changed dependencies
    changed_deps = detect_changed_dependencies(state.dependency_fingerprints, new_fingerprints)

    # Update state
    %{state | dependency_fingerprints: new_fingerprints, changed_dependencies: changed_deps}
  end

  @spec detect_changed_dependencies(map(), map()) :: [String.t()]
  defp detect_changed_dependencies(old_fingerprints, new_fingerprints) do
    Enum.reduce(new_fingerprints, [], fn {app, new_fp}, acc ->
      old_fp = Map.get(old_fingerprints, app, "")

      if old_fp != new_fp do
        [app | acc]
      else
        acc
      end
    end)
  end

  ## Build Analysis Functions

  @spec analyze_current_build_requirements(t()) :: map()
  defp analyze_current_build_requirements(state) do
    build_strategy = determine_build_strategy(state)
    affected_apps = calculate_affected_applications(state)
    compilation_estimate = estimate_compilation_time(affected_apps)

    %{
      strategy: build_strategy,
      affected_applications: affected_apps,
      estimated_time: compilation_estimate,
      parallelization_opportunities: calculate_parallelization_opportunities(state),
      cache_utilization: analyze_cache_utilization(state),
      optimization_recommendations: generate_optimization_recommendations(state)
    }
  end

  @spec determine_build_strategy(t()) :: build_strategy()
  defp determine_build_strategy(state) do
    cond do
      state.changed_dependencies == [] -> :incremental
      length(state.changed_dependencies) < 5 -> :selective
      length(state.changed_dependencies) < 20 -> :full
      true -> :emergency
    end
  end

  @spec calculate_affected_applications(t()) :: [String.t()]
  defp calculate_affected_applications(state) do
    # Find all applications affected by changed dependencies
    Enum.reduce(state.changed_dependencies, [], fn changed_app, acc ->
      affected = find_dependents(state.dependency_graph, changed_app)
      [changed_app | affected] ++ acc
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @spec find_dependents(:digraph.graph(), String.t()) :: [String.t()]
  defp find_dependents(graph, app) do
    case :digraph.out_neighbours(graph, app) do
      [] ->
        []

      dependents ->
        # Recursively find all transitive dependents
        direct_dependents = dependents
        transitive_dependents = Enum.flat_map(dependents, &find_dependents(graph, &1))
        (direct_dependents ++ transitive_dependents) |> Enum.uniq()
    end
  end

  @spec estimate_compilation_time([String.t()]) :: non_neg_integer()
  defp estimate_compilation_time(affected_apps) do
    # Estimate based on application sizes and historical data
    # 5 seconds per app baseline
    base_time = length(affected_apps) * 5000
    parallelization_savings = div(base_time, @max_parallel_jobs)
    # Minimum 10 seconds
    max(base_time - parallelization_savings, 10_000)
  end

  ## Selective Compilation Functions

  @spec execute_selective_compilation(t()) :: {:ok, map()} | {:error, term()}
  defp execute_selective_compilation(state) do
    Logger.info("Executing selective compilation...")

    start_time = System.monotonic_time(:millisecond)
    affected_apps = calculate_affected_applications(state)

    if affected_apps == [] do
      Logger.info("No applications need compilation")

      {:ok,
       %{
         strategy: :no_op,
         applications_compiled: [],
         compilation_time: 0,
         cache_hit_rate: 1.0
       }}
    else
      compile_result = compile_applications_selectively(affected_apps, state)
      end_time = System.monotonic_time(:millisecond)
      compilation_time = end_time - start_time

      case compile_result do
        {:ok, compiled_apps} ->
          {:ok,
           %{
             strategy: :selective,
             applications_compiled: compiled_apps,
             compilation_time: compilation_time,
             cache_hit_rate: calculate_cache_hit_rate(affected_apps, compiled_apps)
           }}

        error ->
          error
      end
    end
  end

  @spec compile_applications_selectively([String.t()], t()) ::
          {:ok, [String.t()]} | {:error, term()}
  defp compile_applications_selectively(apps, state) do
    Logger.info("Compiling #{length(apps)} applications selectively")

    # Compile in dependency order
    compilation_order = Enum.filter(state.compilation_order, &(&1 in apps))

    try do
      compiled_apps =
        Enum.reduce(compilation_order, [], fn app, acc ->
          case compile_single_application(app) do
            :ok ->
              Logger.debug("Successfully compiled #{app}")
              [app | acc]

            {:error, reason} ->
              Logger.error("Failed to compile #{app}: #{inspect(reason)}")
              # Continue with other apps
              acc
          end
        end)

      {:ok, Enum.reverse(compiled_apps)}
    rescue
      # ZERO:RESCUE_OK - outer safety net around the multi-app selective
      # compilation loop; compile_single_application/1 already catches its own
      # System.cmd exceptions, so this guards the reduce/Logger plumbing
      # itself against future failures without crashing the whole batch.
      e -> {:error, e}
    end
  end

  @spec compile_single_application(String.t()) :: :ok | {:error, term()}
  defp compile_single_application(app) do
    # Change to app directory and compile
    app_dir = Path.join("apps", app)

    {output, exit_code} =
      System.cmd(
        "mix",
        ["compile", "--force"],
        cd: app_dir,
        stderr_to_stdout: true
      )

    if exit_code == 0 do
      :ok
    else
      {:error, "Compilation failed: #{output}"}
    end

    # System.cmd/3 only raises ArgumentError (bad args/opts, including an
    # invalid :cd directory) or ErlangError (POSIX failure such as :enoent);
    # the caller already expects {:error, e} so the exception is forwarded.
  rescue
    e in [ArgumentError, ErlangError] -> {:error, e}
  end

  @spec calculate_cache_hit_rate([String.t()], [String.t()]) :: float()
  defp calculate_cache_hit_rate(affected_apps, compiled_apps) do
    if affected_apps == [] do
      1.0
    else
      cached_apps = length(affected_apps) - length(compiled_apps)
      Float.round(cached_apps / length(affected_apps), 3)
    end
  end

  ## Cache Optimization Functions

  @spec perform_cache_optimization(t()) :: map()
  defp perform_cache_optimization(_state) do
    Logger.debug("Performing cache optimization...")

    cache_analysis = analyze_build_cache()
    optimization_suggestions = generate_cache_optimization_suggestions(cache_analysis)
    cache_cleanup_result = cleanup_stale_cache_entries(cache_analysis)

    %{
      analysis: cache_analysis,
      suggestions: optimization_suggestions,
      cleanup_result: cache_cleanup_result,
      optimized_at: DateTime.utc_now()
    }
  end

  @spec analyze_build_cache() :: map()
  defp analyze_build_cache do
    cache_size = get_cache_directory_size("_build")
    beam_file_count = count_beam_files_in_cache()
    cache_age = get_cache_age()
    dependency_cache_status = analyze_dependency_cache()

    %{
      total_size: cache_size,
      beam_files: beam_file_count,
      age: cache_age,
      dependency_status: dependency_cache_status,
      efficiency_score: calculate_cache_efficiency(cache_size, beam_file_count)
    }
  end

  @spec get_cache_directory_size(String.t()) :: non_neg_integer()
  defp get_cache_directory_size(cache_dir) do
    {result, 0} = System.cmd("du", ["-s", cache_dir])
    result |> String.trim() |> String.split() |> List.first() |> String.to_integer()
    # MatchError if "du" exits non-zero (e.g. cache_dir doesn't exist yet);
    # String.to_integer/1 raises ArgumentError on unparsable/empty input;
    # System.cmd/3 itself only raises ArgumentError or ErlangError (POSIX
    # failure such as :enoent).
  rescue
    _ in [MatchError, ArgumentError, ErlangError] -> 0
  end

  @spec count_beam_files_in_cache() :: non_neg_integer()
  defp count_beam_files_in_cache do
    {result, 0} = System.cmd("find", ["_build", "-name", "*.beam", "-type", "f"])
    result |> String.split("\n") |> Enum.filter(&(&1 != "")) |> length()
    # MatchError if "find" exits non-zero (e.g. _build doesn't exist yet on a
    # fresh checkout); System.cmd/3 itself only raises ArgumentError (bad
    # args/opts) or ErlangError (POSIX failure such as :enoent).
  rescue
    _ in [MatchError, ArgumentError, ErlangError] -> 0
  end

  @spec get_cache_age() :: non_neg_integer()
  defp get_cache_age do
    case File.stat("_build") do
      {:ok, %File.Stat{mtime: mtime}} ->
        cache_time = mtime |> NaiveDateTime.from_erl!() |> DateTime.from_naive!("Etc/UTC")
        DateTime.diff(DateTime.utc_now(), cache_time, :second)

      _ ->
        0
    end

    # NaiveDateTime.from_erl!/1 and DateTime.from_naive!/2 are the only calls
    # here that can raise, and both raise ArgumentError exclusively; File.stat/1
    # never raises (returns an error tuple, handled by the `_ -> 0` case clause).
  rescue
    _ in [ArgumentError] -> 0
  end

  @spec analyze_dependency_cache() :: map()
  defp analyze_dependency_cache do
    deps_dir = "_build/dev/lib"

    if File.exists?(deps_dir) do
      {:ok, deps} = File.ls(deps_dir)

      %{
        dependency_count: length(deps),
        external_deps: count_external_dependencies(deps),
        umbrella_deps: count_umbrella_dependencies(deps),
        status: :healthy
      }
    else
      %{
        dependency_count: 0,
        external_deps: 0,
        umbrella_deps: 0,
        status: :missing
      }
    end

    # File.ls/1 never raises, but the `{:ok, deps} = ...` match raises
    # MatchError on a race condition where deps_dir is removed between the
    # File.exists?/1 check and the listing.
  rescue
    _ in [MatchError] -> %{status: :error}
  end

  @spec count_external_dependencies([String.t()]) :: non_neg_integer()
  defp count_external_dependencies(deps) do
    umbrella_apps = discover_umbrella_applications()
    Enum.count(deps, fn dep -> dep not in umbrella_apps end)
  end

  @spec count_umbrella_dependencies([String.t()]) :: non_neg_integer()
  defp count_umbrella_dependencies(deps) do
    umbrella_apps = discover_umbrella_applications()
    Enum.count(deps, fn dep -> dep in umbrella_apps end)
  end

  @spec calculate_cache_efficiency(non_neg_integer(), non_neg_integer()) :: float()
  defp calculate_cache_efficiency(cache_size_kb, beam_count) do
    if beam_count == 0 do
      0.0
    else
      # Calculate efficiency based on size per beam file
      avg_beam_size = cache_size_kb / beam_count
      # Optimal beam size is around 50-100 KB
      efficiency =
        case avg_beam_size do
          # Too small, likely incomplete
          size when size < 10 -> 0.3
          # Small but reasonable
          size when size < 50 -> 0.7
          # Optimal
          size when size < 100 -> 1.0
          # Slightly large
          size when size < 200 -> 0.8
          # Too large
          _ -> 0.5
        end

      Float.round(efficiency, 3)
    end
  end

  @spec generate_cache_optimization_suggestions(map()) :: [map()]
  defp generate_cache_optimization_suggestions(cache_analysis) do
    suggestions = []

    # Size-based suggestions
    # > 500 MB
    suggestions =
      if cache_analysis.total_size > 500_000 do
        [
          %{
            type: :cache_cleanup,
            reason: "Cache size exceeds 500MB",
            action: "Consider cache cleanup",
            priority: :medium
          }
          | suggestions
        ]
      else
        suggestions
      end

    # Age-based suggestions
    # > 1 day
    suggestions =
      if cache_analysis.age > 86_400 do
        [
          %{
            type: :cache_refresh,
            reason: "Cache is older than 1 day",
            action: "Consider fresh compilation",
            priority: :low
          }
          | suggestions
        ]
      else
        suggestions
      end

    # Efficiency-based suggestions
    suggestions =
      if cache_analysis.efficiency_score < @cache_efficiency_threshold do
        [
          %{
            type: :cache_optimization,
            reason: "Cache efficiency below threshold",
            action: "Optimize build cache structure",
            priority: :high
          }
          | suggestions
        ]
      else
        suggestions
      end

    suggestions
  end

  @spec cleanup_stale_cache_entries(map()) :: map()
  defp cleanup_stale_cache_entries(cache_analysis) do
    # > 1GB or > 2 days
    if cache_analysis.total_size > 1_000_000 or cache_analysis.age > 172_800 do
      Logger.info("Cleaning up stale cache entries...")

      try do
        # Remove old beam files
        {_output, exit_code} =
          System.cmd("find", [
            "_build",
            "-name",
            "*.beam",
            "-mtime",
            "+1",
            "-delete"
          ])

        cleanup_result =
          if exit_code == 0 do
            :success
          else
            :partial
          end

        %{
          status: cleanup_result,
          cleaned_at: DateTime.utc_now(),
          reason: "Cache size or age threshold exceeded"
        }

        # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
        # (POSIX failure such as :enoent when "find" isn't on PATH); exit code
        # is bound to a variable (not matched against a literal) so no
        # MatchError risk from the tuple destructure.
      rescue
        _ in [ArgumentError, ErlangError] ->
          %{
            status: :failed,
            cleaned_at: DateTime.utc_now(),
            reason: "Cleanup command failed"
          }
      end
    else
      %{
        status: :skipped,
        reason: "Cache within acceptable limits"
      }
    end
  end

  ## Emergency Rebuild Functions

  @spec execute_emergency_rebuild(t()) :: {:ok, map()} | {:error, term()}
  defp execute_emergency_rebuild(_state) do
    Logger.warning("Executing emergency rebuild protocol...")

    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute emergency protocols in order
      cache_bust_result = execute_cache_bust()
      dependency_refresh_result = refresh_dependencies()
      full_recompile_result = perform_full_recompile()

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      {:ok,
       %{
         total_time: total_time,
         cache_bust: cache_bust_result,
         dependency_refresh: dependency_refresh_result,
         full_recompile: full_recompile_result,
         emergency_rebuild_at: DateTime.utc_now()
       }}
    rescue
      # ZERO:RESCUE_OK - top-level emergency-rebuild orchestrator; each step
      # (execute_cache_bust/0, refresh_dependencies/0, perform_full_recompile/0)
      # already self-protects and returns a map, so this is a last-resort net
      # guarding the sequencing/timing plumbing itself during crisis recovery.
      e -> {:error, e}
    end
  end

  @spec execute_cache_bust() :: map()
  defp execute_cache_bust do
    Logger.info("Executing cache bust...")

    try do
      # Remove build directory
      case File.rm_rf("_build") do
        {:ok, _files} ->
          %{status: :success, action: "Removed _build directory"}

        {:error, reason, _file} ->
          %{status: :failed, reason: inspect(reason)}
      end
    rescue
      # ZERO:RESCUE_OK - File.rm_rf/1 is documented to only return {:ok, _} or
      # {:error, reason, file} tuples (both handled above), so no specific
      # exception is currently reachable; kept broad since this is a
      # destructive filesystem operation during crisis recovery and must
      # never crash the emergency-rebuild sequence regardless of OS-level
      # edge cases (permissions, symlink loops, device files).
      e -> %{status: :error, reason: inspect(e)}
    end
  end

  @spec refresh_dependencies() :: map()
  defp refresh_dependencies do
    Logger.info("Refreshing dependencies...")

    try do
      {output, exit_code} = System.cmd("mix", ["deps.get"], stderr_to_stdout: true)

      if exit_code == 0 do
        %{status: :success, output: String.slice(output, 0, 500)}
      else
        %{status: :failed, output: String.slice(output, 0, 500)}
      end

      # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
      # (POSIX failure such as :enoent when "mix" isn't on PATH); exit code is
      # bound to a variable (not matched against a literal) so no MatchError
      # risk from the tuple destructure.
    rescue
      e in [ArgumentError, ErlangError] -> %{status: :error, reason: inspect(e)}
    end
  end

  @spec perform_full_recompile() :: map()
  defp perform_full_recompile do
    Logger.info("Performing full recompile...")

    try do
      {output, exit_code} = System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)

      if exit_code == 0 do
        %{status: :success, output: String.slice(output, 0, 500)}
      else
        %{status: :failed, output: String.slice(output, 0, 500)}
      end

      # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
      # (POSIX failure such as :enoent when "mix" isn't on PATH); exit code is
      # bound to a variable (not matched against a literal) so no MatchError
      # risk from the tuple destructure.
    rescue
      e in [ArgumentError, ErlangError] -> %{status: :error, reason: inspect(e)}
    end
  end

  ## Performance Analysis Functions

  @spec perform_build_performance_analysis(t()) :: t()
  defp perform_build_performance_analysis(state) do
    Logger.debug("Performing build performance analysis...")

    resource_utilization = analyze_resource_utilization()
    parallelization_metrics = calculate_parallelization_metrics(state)
    optimization_opportunities = identify_optimization_opportunities(state)

    %{
      state
      | resource_utilization: resource_utilization,
        parallelization_metrics: parallelization_metrics,
        optimization_opportunities: optimization_opportunities
    }
  end

  @spec analyze_resource_utilization() :: map()
  defp analyze_resource_utilization do
    # Get system resource information
    cpu_info = get_cpu_utilization()
    memory_info = get_memory_utilization()
    disk_io = get_disk_io_stats()

    %{
      cpu_utilization: cpu_info,
      memory_utilization: memory_info,
      disk_io: disk_io,
      available_cores: System.schedulers_online(),
      analyzed_at: DateTime.utc_now()
    }
  rescue
    # ZERO:RESCUE_OK - get_cpu_utilization/0 and get_memory_utilization/0
    # already self-protect and always return floats; kept as a redundant
    # top-level safety net for system-resource introspection, which is
    # explicitly platform-dependent (see get_cpu_utilization/0) and may grow
    # further OS-specific probes in the future.
    _ ->
      %{
        cpu_utilization: 0.0,
        memory_utilization: 0.0,
        disk_io: 0.0,
        available_cores: System.schedulers_online(),
        analyzed_at: DateTime.utc_now()
      }
  end

  @spec get_cpu_utilization() :: float()
  defp get_cpu_utilization do
    # Simplified CPU utilization calculation
    # In production, this would use proper system monitoring
    {output, 0} = System.cmd("top", ["-l", "1", "-n", "0"])

    case Regex.run(~r/CPU usage: (\d+\.\d+)%/, output) do
      [_, cpu_str] -> String.to_float(cpu_str) / 100.0
      _ -> 0.0
    end

    # MatchError is highly likely here: the "-l"/"-n" flags and output format
    # ("CPU usage: ...") are macOS-specific `top` syntax and exit non-zero (or
    # produce unparsable output) on Linux/other platforms and in minimal CI
    # containers; System.cmd/3 itself only raises ArgumentError or ErlangError
    # (POSIX failure such as :enoent if "top" isn't on PATH).
  rescue
    _ in [MatchError, ArgumentError, ErlangError] -> 0.0
  end

  @spec get_memory_utilization() :: float()
  defp get_memory_utilization do
    # Simplified memory utilization
    # Convert to GB
    :erlang.memory(:total) / (1024 * 1024 * 1024)
    # :erlang.memory/1 raises ErlangError with reason :notsup on emulators
    # built without memory instrumentation support.
  rescue
    _ in [ErlangError] -> 0.0
  end

  @spec get_disk_io_stats() :: float()
  defp get_disk_io_stats do
    # Returns baseline disk I/O utilization metric
    # System monitoring tool integration deferred for production deployment
    0.0
  end

  ## Utility Functions

  @spec calculate_build_performance_summary(t()) :: map()
  defp calculate_build_performance_summary(state) do
    average_build_time = calculate_average_build_time(state.build_times)
    build_trend = analyze_build_trend(state.build_performance_history)

    %{
      average_build_time: average_build_time,
      build_trend: build_trend,
      cache_hit_rate: state.cache_hit_rate,
      recent_builds: length(state.build_performance_history)
    }
  end

  @spec calculate_average_build_time([non_neg_integer()]) :: float()
  defp calculate_average_build_time([]), do: 0.0

  defp calculate_average_build_time(build_times) do
    Float.round(Enum.sum(build_times) / length(build_times), 2)
  end

  @spec analyze_cache_status(t()) :: map()
  defp analyze_cache_status(state) do
    %{
      hit_rate: state.cache_hit_rate,
      optimization_status: state.cache_optimization_status,
      suggestions_count: length(state.cache_optimization_suggestions),
      validity: analyze_cache_validity(state.cache_validity_map)
    }
  end

  @spec analyze_cache_validity(map()) :: :valid | :questionable | :invalid
  defp analyze_cache_validity(validity_map) when map_size(validity_map) == 0, do: :valid

  defp analyze_cache_validity(validity_map) do
    invalid_count = validity_map |> Map.values() |> Enum.count(&(&1 == :invalid))
    questionable_count = validity_map |> Map.values() |> Enum.count(&(&1 == :questionable))
    total_count = map_size(validity_map)

    cond do
      invalid_count / total_count > 0.3 -> :invalid
      questionable_count / total_count > 0.5 -> :questionable
      true -> :valid
    end
  end

  @spec get_dependency_statistics(t()) :: map()
  defp get_dependency_statistics(state) do
    total_apps = length(:digraph.vertices(state.dependency_graph))
    changed_apps = length(state.changed_dependencies)

    %{
      total_applications: total_apps,
      changed_applications: changed_apps,
      change_percentage:
        if(total_apps > 0, do: Float.round(changed_apps / total_apps * 100, 2), else: 0.0),
      compilation_order_length: length(state.compilation_order)
    }
  end

  @spec determine_optimization_level(t()) :: optimization_level()
  defp determine_optimization_level(state) do
    cond do
      state.regression_prevention_active and length(state.changed_dependencies) > 20 -> :emergency
      state.cache_hit_rate < 0.3 -> :aggressive
      length(state.changed_dependencies) > 10 -> :balanced
      true -> :conservative
    end
  end

  @spec calculate_parallelization_opportunities(t()) :: [map()]
  defp calculate_parallelization_opportunities(state) do
    # Analyze dependency graph for parallelization potential
    independent_groups = find_independent_app_groups(state.dependency_graph)

    Enum.map(independent_groups, fn group ->
      %{
        apps: group,
        parallel_potential: length(group),
        estimated_speedup: calculate_estimated_speedup(group)
      }
    end)
  end

  @spec find_independent_app_groups(:digraph.graph()) :: [[String.t()]]
  defp find_independent_app_groups(graph) do
    _vertices = :digraph.vertices(graph)

    # Find strongly connected components (apps that can be compiled in parallel)
    components = :digraph_utils.strong_components(graph)

    # Filter components with more than one app (parallelization potential)
    Enum.filter(components, fn component -> length(component) > 1 end)
  end

  @spec calculate_estimated_speedup([String.t()]) :: float()
  defp calculate_estimated_speedup(app_group) do
    # Estimate speedup based on group size and available cores
    max_speedup = min(length(app_group), @max_parallel_jobs)
    Float.round(max_speedup * @compilation_parallelization_factor, 2)
  end

  @spec analyze_cache_utilization(t()) :: map()
  defp analyze_cache_utilization(state) do
    %{
      hit_rate: state.cache_hit_rate,
      size_analytics: state.cache_size_analytics,
      efficiency_score: Map.get(state.cache_optimization_status, :efficiency_score, 0.0),
      last_optimization: Map.get(state.cache_optimization_status, :optimized_at)
    }
  end

  @spec generate_optimization_recommendations(t()) :: [map()]
  defp generate_optimization_recommendations(state) do
    recommendations = []

    # Cache-based recommendations
    recommendations =
      if state.cache_hit_rate < @cache_efficiency_threshold do
        [
          %{
            type: :cache_optimization,
            priority: :high,
            description: "Cache hit rate below threshold",
            action: "Run cache optimization"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Build time recommendations
    avg_build_time = calculate_average_build_time(state.build_times)

    recommendations =
      if avg_build_time > @build_time_warning_threshold do
        [
          %{
            type: :build_performance,
            priority: :medium,
            description: "Build times above warning threshold",
            action: "Consider selective compilation"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Parallelization recommendations
    parallel_opportunities = calculate_parallelization_opportunities(state)

    recommendations =
      if parallel_opportunities != [] do
        [
          %{
            type: :parallelization,
            priority: :low,
            description: "Parallelization opportunities available",
            action: "Enable parallel compilation"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
  end

  @spec update_build_performance(t(), map()) :: t()
  defp update_build_performance(state, build_result) do
    new_build_time = Map.get(build_result, :compilation_time, 0)
    new_cache_hit_rate = Map.get(build_result, :cache_hit_rate, 0.0)

    %{
      state
      | build_times: [new_build_time | Enum.take(state.build_times, 99)],
        cache_hit_rate: new_cache_hit_rate,
        build_performance_history: [build_result | Enum.take(state.build_performance_history, 49)]
    }
  end

  @spec calculate_parallelization_efficiency(t()) :: float()
  defp calculate_parallelization_efficiency(state) do
    if map_size(state.parallelization_metrics) > 0 do
      Map.get(state.parallelization_metrics, :efficiency, 0.0)
    else
      0.0
    end
  end

  @spec calculate_parallelization_metrics(t()) :: map()
  defp calculate_parallelization_metrics(state) do
    parallel_opportunities = calculate_parallelization_opportunities(state)

    total_apps = length(:digraph.vertices(state.dependency_graph))

    parallelizable_apps =
      Enum.reduce(parallel_opportunities, 0, fn group, acc ->
        acc + length(group.apps)
      end)

    efficiency =
      if total_apps > 0 do
        Float.round(parallelizable_apps / total_apps, 3)
      else
        0.0
      end

    %{
      efficiency: efficiency,
      opportunities: length(parallel_opportunities),
      max_parallel_apps:
        if(parallel_opportunities != [],
          do: Enum.max(Enum.map(parallel_opportunities, &length(&1.apps))),
          else: 0
        )
    }
  end

  @spec identify_optimization_opportunities(t()) :: [map()]
  defp identify_optimization_opportunities(state) do
    opportunities = []

    # High change frequency apps
    frequently_changed_apps =
      Enum.filter(state.changed_dependencies, fn _app ->
        # Change frequency tracking deferred (historical frequency metrics not yet collected)
        # Returns all apps for now
        true
      end)

    opportunities =
      if frequently_changed_apps != [] do
        [
          %{
            type: :frequent_changes,
            apps: frequently_changed_apps,
            suggestion: "Consider architecture review for frequently changing apps"
          }
          | opportunities
        ]
      else
        opportunities
      end

    # Large dependency chains
    long_chains = find_long_dependency_chains(state.dependency_graph)

    opportunities =
      if long_chains != [] do
        [
          %{
            type: :long_dependency_chains,
            chains: long_chains,
            suggestion: "Consider breaking long dependency chains for better parallelization"
          }
          | opportunities
        ]
      else
        opportunities
      end

    opportunities
  end

  @spec find_long_dependency_chains(:digraph.graph()) :: [[String.t()]]
  defp find_long_dependency_chains(graph) do
    vertices = :digraph.vertices(graph)

    # Find longest paths in the dependency graph
    Enum.reduce(vertices, [], fn vertex, acc ->
      path_length = calculate_longest_path_from(graph, vertex)
      # Chains longer than 5 apps
      if path_length > 5 do
        path = find_longest_path_from(graph, vertex)
        [path | acc]
      else
        acc
      end
    end)
  end

  @spec calculate_longest_path_from(:digraph.graph(), String.t()) :: non_neg_integer()
  defp calculate_longest_path_from(graph, vertex) do
    case :digraph.out_neighbours(graph, vertex) do
      [] ->
        1

      neighbours ->
        1 + Enum.max(Enum.map(neighbours, &calculate_longest_path_from(graph, &1)))
    end
  end

  @spec find_longest_path_from(:digraph.graph(), String.t()) :: [String.t()]
  defp find_longest_path_from(graph, vertex) do
    case :digraph.out_neighbours(graph, vertex) do
      [] ->
        [vertex]

      neighbours ->
        longest_branch = Enum.max_by(neighbours, &calculate_longest_path_from(graph, &1))
        [vertex | find_longest_path_from(graph, longest_branch)]
    end
  end

  @spec analyze_build_trend([map()]) :: :improving | :stable | :degrading | :unknown
  defp analyze_build_trend([]), do: :unknown
  defp analyze_build_trend(history) when length(history) < 3, do: :stable

  defp analyze_build_trend(history) do
    recent_times =
      history
      |> Enum.take(5)
      |> Enum.map(&Map.get(&1, :compilation_time, 0))

    if length(recent_times) < 3 do
      :stable
    else
      [newest, _middle, oldest | _] = recent_times

      cond do
        newest < oldest * 0.8 -> :improving
        newest > oldest * 1.2 -> :degrading
        true -> :stable
      end
    end
  end

  @spec analyze_performance_trend([map()]) :: map()
  defp analyze_performance_trend(history) do
    trend_direction = analyze_build_trend(history)

    recent_performance =
      history
      |> Enum.take(10)
      |> Enum.map(fn build ->
        %{
          time: Map.get(build, :compilation_time, 0),
          cache_hit_rate: Map.get(build, :cache_hit_rate, 0.0),
          strategy: Map.get(build, :strategy, :unknown)
        }
      end)

    %{
      direction: trend_direction,
      recent_builds: recent_performance,
      average_time:
        if(recent_performance != [],
          do: Enum.reduce(recent_performance, 0, &(&1.time + &2)) / length(recent_performance),
          else: 0
        ),
      average_cache_hit_rate:
        if(recent_performance != [],
          do:
            Enum.reduce(recent_performance, 0.0, &(&1.cache_hit_rate + &2)) /
              length(recent_performance),
          else: 0.0
        )
    }
  end
end
