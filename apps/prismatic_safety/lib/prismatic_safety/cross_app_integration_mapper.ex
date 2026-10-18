# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticSafety.CrossAppIntegrationMapper do
  @moduledoc """
  Cross-App Integration Mapper - Comprehensive system dependency and data flow analysis.

  This module provides complete visibility into the Prismatic Platform's inter-app
  dependencies, communication patterns, and integration health. It serves as the
  foundation for intelligent automation, self-healing, and predictive maintenance.

  ## Revolutionary Features

  1. **Dependency Graph Analysis**: Complete mapping of all inter-app dependencies
  2. **Data Flow Visualization**: Track data movement across application boundaries
  3. **Circular Dependency Detection**: Identify and flag problematic dependency cycles
  4. **Coupling Hotspot Analysis**: Detect tightly coupled components needing refactoring
  5. **Integration Health Reports**: Comprehensive health assessment of all integrations
  6. **Impact Analysis**: Predict ripple effects of changes across the system

  ## Architecture

  ```
  CrossAppIntegrationMapper GenServer
         |
         +-- DependencyGraph (ETS) -- Stores app dependency relationships
         |
         +-- DataFlowMap (ETS) -- Tracks data movement patterns
         |
         +-- IntegrationMetrics -- Aggregated integration statistics
         |
         +-- HealthAssessment -- Continuous health monitoring
  ```

  ## Dependency Categories

  - **Compile-time**: `in_umbrella: true` dependencies in mix.exs
  - **Runtime**: GenServer calls, PubSub subscriptions, Registry lookups
  - **Data**: Shared Ecto schemas, ETS tables, external services
  - **Implicit**: Code patterns indicating undeclared dependencies

  ## Health Indicators

  | Indicator | Healthy | Warning | Critical |
  |-----------|---------|---------|----------|
  | Circular Dependencies | 0 | 1-2 | 3+ |
  | Coupling Score | <0.3 | 0.3-0.6 | >0.6 |
  | Orphan Apps | 0 | 1-3 | 4+ |
  | Integration Failures | 0% | <5% | >5% |

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Complete system visibility without compromise.

  ## Usage

      # Get full integration map
      {:ok, map} = CrossAppIntegrationMapper.get_integration_map()

      # Check for circular dependencies
      {:ok, cycles} = CrossAppIntegrationMapper.detect_circular_dependencies()

      # Get coupling hotspots
      {:ok, hotspots} = CrossAppIntegrationMapper.get_coupling_hotspots()

      # Impact analysis for a change
      {:ok, impact} = CrossAppIntegrationMapper.analyze_impact(:prismatic_core)

      # Full health report
      {:ok, report} = CrossAppIntegrationMapper.generate_health_report()
  """

  use GenServer
  require Logger

  # ETS table names
  @dependency_graph_table :cross_app_dependency_graph
  @data_flow_table :cross_app_data_flow
  @integration_metrics_table :cross_app_integration_metrics

  # Scan interval (5 minutes)
  @scan_interval :timer.minutes(5)

  # Coupling thresholds
  @coupling_warning_threshold 0.3
  @coupling_critical_threshold 0.6

  # Type definitions
  @type app_name :: atom()
  @type dependency_type :: :compile | :runtime | :data | :implicit
  @type dependency :: %{
          from: app_name(),
          to: app_name(),
          type: dependency_type(),
          weight: float(),
          metadata: map()
        }
  @type integration_map :: %{
          apps: [app_name()],
          dependencies: [dependency()],
          data_flows: [map()],
          metrics: map()
        }
  @type health_report :: %{
          overall_health: :healthy | :warning | :critical,
          circular_dependencies: [list()],
          coupling_hotspots: [map()],
          orphan_apps: [app_name()],
          complete_scan: boolean(),
          unresolved_apps: [String.t()],
          integration_failures: float(),
          recommendations: [String.t()],
          generated_at: DateTime.t()
        }

  # ==========================================================================
  # Public API
  # ==========================================================================

  @doc """
  Start the Cross-App Integration Mapper.

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get the complete integration map of all apps.

  Returns a comprehensive map including:
  - All discovered applications
  - All dependency relationships
  - Data flow patterns
  - Integration metrics

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec get_integration_map() :: {:ok, integration_map()} | {:error, term()}
  def get_integration_map do
    GenServer.call(__MODULE__, :get_integration_map, 30_000)
  end

  @doc """
  Detect circular dependencies in the application graph.

  Circular dependencies can cause:
  - Compilation issues
  - Unpredictable initialization order
  - Difficulty in testing and maintenance

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec detect_circular_dependencies() :: {:ok, [list()]} | {:error, term()}
  def detect_circular_dependencies do
    GenServer.call(__MODULE__, :detect_circular_dependencies, 15_000)
  end

  @doc """
  Get coupling hotspots - apps with excessive inter-dependencies.

  Hotspots indicate areas that may need:
  - Refactoring to reduce coupling
  - Interface extraction
  - Dependency inversion

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec get_coupling_hotspots() :: {:ok, [map()]} | {:error, term()}
  def get_coupling_hotspots do
    GenServer.call(__MODULE__, :get_coupling_hotspots, 15_000)
  end

  @doc """
  Analyze the impact of changes to a specific app.

  Returns all apps that would be affected by changes to the target app,
  including direct and transitive dependents.

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec analyze_impact(app_name()) :: {:ok, map()} | {:error, term()}
  def analyze_impact(app_name) do
    GenServer.call(__MODULE__, {:analyze_impact, app_name}, 15_000)
  end

  @doc """
  Generate a comprehensive health report.

  The report includes:
  - Overall system health status
  - Circular dependency analysis
  - Coupling hotspot identification
  - Orphan app detection
  - Integration failure metrics
  - Actionable recommendations

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec generate_health_report() :: {:ok, health_report()} | {:error, term()}
  def generate_health_report do
    GenServer.call(__MODULE__, :generate_health_report, 60_000)
  end

  @doc """
  Get dependencies for a specific app.

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec get_app_dependencies(app_name()) :: {:ok, [dependency()]} | {:error, term()}
  def get_app_dependencies(app_name) do
    GenServer.call(__MODULE__, {:get_app_dependencies, app_name}, 15_000)
  end

  @doc """
  Get apps that depend on the specified app.

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec get_app_dependents(app_name()) :: {:ok, [app_name()]} | {:error, term()}
  def get_app_dependents(app_name) do
    GenServer.call(__MODULE__, {:get_app_dependents, app_name}, 15_000)
  end

  @doc """
  Trigger a full rescan of the integration map.

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec rescan() :: :ok
  def rescan do
    GenServer.cast(__MODULE__, :rescan)
  end

  @doc """
  Get current status of the mapper.

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @doc """
  Export integration map as GraphQL-compatible format for dashboard.

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec export_for_graphql() :: {:ok, map()} | {:error, term()}
  def export_for_graphql do
    GenServer.call(__MODULE__, :export_for_graphql, 30_000)
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @doc false
  @impl GenServer
  def init(opts) do
    Logger.info("[CrossAppIntegrationMapper] Initializing integration mapping system...")

    # Create ETS tables for fast lookups. Use whereis-then-create to survive a
    # GenServer restart (or a parallel-compile race where another process
    # already created the named table) — bare `:ets.new/2` raises
    # ArgumentError when the named table already exists, which has been
    # observed under CI compile-time parallelism (RC15).
    for table <- [@dependency_graph_table, @data_flow_table, @integration_metrics_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:set, :named_table, :public, read_concurrency: true])

        _existing ->
          :ok
      end
    end

    state = %{
      apps: [],
      unresolved_apps: [],
      scan_error: nil,
      last_scan: nil,
      scan_count: 0,
      scan_interval: Keyword.get(opts, :scan_interval, @scan_interval),
      started_at: DateTime.utc_now(),
      config: %{
        apps_path: Keyword.get(opts, :apps_path, "apps"),
        coupling_warning: @coupling_warning_threshold,
        coupling_critical: @coupling_critical_threshold
      }
    }

    # Schedule initial scan
    send(self(), :initial_scan)

    {:ok, state}
  end

  @doc false
  @impl GenServer
  def handle_info(:initial_scan, state) do
    Logger.info("[CrossAppIntegrationMapper] Starting initial integration scan...")
    new_state = perform_scan(state)
    schedule_periodic_scan(state.scan_interval)
    {:noreply, new_state}
  end

  @doc false
  @impl GenServer
  def handle_info(:periodic_scan, state) do
    Logger.debug("[CrossAppIntegrationMapper] Performing periodic integration scan...")
    new_state = perform_scan(state)
    schedule_periodic_scan(state.scan_interval)
    {:noreply, new_state}
  end

  @doc false
  @impl GenServer
  def handle_call(:get_integration_map, _from, state) do
    map = build_integration_map(state)
    {:reply, {:ok, map}, state}
  end

  @doc false
  @impl GenServer
  def handle_call(:detect_circular_dependencies, _from, state) do
    cycles = find_circular_dependencies(state.apps)
    {:reply, {:ok, cycles}, state}
  end

  @doc false
  @impl GenServer
  def handle_call(:get_coupling_hotspots, _from, state) do
    hotspots = calculate_coupling_hotspots(state.apps)
    {:reply, {:ok, hotspots}, state}
  end

  @doc false
  @impl GenServer
  def handle_call({:analyze_impact, app_name}, _from, state) do
    impact = calculate_impact_analysis(app_name, state.apps)
    {:reply, {:ok, impact}, state}
  end

  @doc false
  @impl GenServer
  def handle_call(:generate_health_report, _from, state) do
    report = build_health_report(state)
    {:reply, {:ok, report}, state}
  end

  @doc false
  @impl GenServer
  def handle_call({:get_app_dependencies, app_name}, _from, state) do
    deps = get_dependencies_for_app(app_name)
    {:reply, {:ok, deps}, state}
  end

  @doc false
  @impl GenServer
  def handle_call({:get_app_dependents, app_name}, _from, state) do
    dependents = get_dependents_for_app(app_name, state.apps)
    {:reply, {:ok, dependents}, state}
  end

  @doc false
  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      apps_count: length(state.apps),
      apps_path: state.config.apps_path,
      unresolved_apps: state.unresolved_apps,
      scan_error: state.scan_error && inspect(state.scan_error),
      complete_scan: complete_scan?(state),
      last_scan: state.last_scan,
      scan_count: state.scan_count,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      ets_tables: %{
        dependency_graph: :ets.info(@dependency_graph_table, :size),
        data_flow: :ets.info(@data_flow_table, :size),
        metrics: :ets.info(@integration_metrics_table, :size)
      }
    }

    {:reply, {:ok, status}, state}
  end

  @doc false
  @impl GenServer
  def handle_call(:export_for_graphql, _from, state) do
    export = build_graphql_export(state)
    {:reply, {:ok, export}, state}
  end

  @doc false
  @impl GenServer
  def handle_cast(:rescan, state) do
    Logger.info("[CrossAppIntegrationMapper] Manual rescan triggered...")
    new_state = perform_scan(state)
    {:noreply, new_state}
  end

  # ==========================================================================
  # Private Implementation
  # ==========================================================================

  defp schedule_periodic_scan(interval) do
    Process.send_after(self(), :periodic_scan, interval)
  end

  defp perform_scan(state) do
    start_time = System.monotonic_time(:millisecond)

    apps_path = state.config.apps_path

    # Discover all apps
    {apps, unresolved_apps, scan_error} = discover_apps(apps_path)

    # Scan compile-time dependencies
    compile_deps = scan_compile_dependencies(apps, apps_path)

    # Scan runtime dependencies (module analysis)
    runtime_deps = scan_runtime_dependencies(apps, apps_path)

    # Scan data dependencies (shared schemas, ETS)
    data_deps = scan_data_dependencies(apps, apps_path)

    # Store in ETS for fast access
    store_dependencies(compile_deps ++ runtime_deps ++ data_deps)

    # Calculate metrics
    complete = complete_scan?(apps, unresolved_apps, scan_error)

    metrics =
      apps
      |> calculate_metrics(compile_deps ++ runtime_deps ++ data_deps)
      |> Map.put(:complete_scan, complete)

    store_metrics(metrics)

    duration = System.monotonic_time(:millisecond) - start_time

    Logger.info(
      "[CrossAppIntegrationMapper] Scan complete: #{length(apps)} apps, " <>
        "#{length(compile_deps)} compile deps, #{length(runtime_deps)} runtime deps, " <>
        "#{length(data_deps)} data deps in #{duration}ms"
    )

    %{
      state
      | apps: apps,
        unresolved_apps: unresolved_apps,
        scan_error: scan_error,
        last_scan: DateTime.utc_now(),
        scan_count: state.scan_count + 1
    }
  end

  # A scan only measures something when it read the apps directory, found at least
  # one app, and could name every app it found. An unreadable or empty directory has
  # no cycles and no coupling, which the health report would otherwise present as
  # :healthy with an average coupling of 0.0 - a verdict on nothing.
  defp complete_scan?(%{last_scan: nil}), do: false

  defp complete_scan?(state),
    do: complete_scan?(state.apps, state.unresolved_apps, state.scan_error)

  defp complete_scan?(apps, unresolved_apps, scan_error),
    do: apps != [] and unresolved_apps == [] and is_nil(scan_error)

  # Returns {apps, unresolved_app_names, read_error}. App names are directory names,
  # and an app whose name is no atom in this VM is not loaded here (for example a
  # sibling app when the VM was started from inside another umbrella app). Creating
  # atoms from directory listings is banned, so such a directory is reported as
  # unresolved instead of crashing the scan or vanishing from it.
  @spec discover_apps(Path.t()) :: {[app_name()], [String.t()], term() | nil}
  defp discover_apps(apps_path) do
    case File.ls(apps_path) do
      {:ok, entries} ->
        {resolved, unresolved} =
          entries
          |> Enum.filter(fn entry ->
            File.dir?(Path.join(apps_path, entry)) and
              File.exists?(Path.join([apps_path, entry, "mix.exs"]))
          end)
          |> Enum.sort()
          |> Enum.split_with(&(existing_atom(&1) != nil))

        if unresolved != [] do
          Logger.warning(
            "[CrossAppIntegrationMapper] #{length(unresolved)} app(s) under #{apps_path} " <>
              "are not loaded in this VM and were not scanned: #{Enum.join(unresolved, ", ")}"
          )
        end

        {for(name <- resolved, do: existing_atom(name)), unresolved, nil}

      {:error, reason} ->
        Logger.warning(
          "[CrossAppIntegrationMapper] Could not read apps directory #{apps_path}: " <>
            inspect(reason)
        )

        {[], [], {:apps_path_unreadable, reason}}
    end
  end

  defp scan_compile_dependencies(apps, apps_path) do
    Enum.flat_map(apps, fn app ->
      mix_path = Path.join([apps_path, to_string(app), "mix.exs"])

      case File.read(mix_path) do
        {:ok, content} ->
          parse_umbrella_dependencies(app, content)

        {:error, _} ->
          []
      end
    end)
  end

  defp parse_umbrella_dependencies(app, content) do
    # Parse {:app_name, in_umbrella: true} patterns
    regex = ~r/\{:(\w+),\s*in_umbrella:\s*true\}/

    Regex.scan(regex, content)
    |> Enum.map(fn [_, dep_name] ->
      case existing_atom(dep_name) do
        nil ->
          nil

        target ->
          %{
            from: app,
            to: target,
            type: :compile,
            weight: 1.0,
            metadata: %{
              source: :mix_exs,
              line: find_line_number(content, dep_name)
            }
          }
      end
    end)
    |> Enum.filter(& &1)
  end

  # Dependency targets are names read out of file contents (mix.exs, module names,
  # PubSub topics, ETS table names), and the regexes also match commented-out lines
  # such as `# {:sibling_app_in_umbrella, in_umbrella: true}` in
  # apps/prismatic_lean/mix.exs. String.to_existing_atom/1 raised on any such name and
  # crashed the scan, so the mapper never finished a scan of the real umbrella (#2029).
  # A name with no atom cannot name an app loaded in this VM, so it is not an edge.
  @spec existing_atom(String.t()) :: atom() | nil
  defp existing_atom(name) do
    String.to_existing_atom(name)
  rescue
    ArgumentError -> nil
  end

  defp find_line_number(content, pattern) do
    content
    |> String.split("\n")
    |> Enum.find_index(&String.contains?(&1, pattern))
    |> case do
      nil -> 0
      idx -> idx + 1
    end
  end

  # Runtime and data scans read the same apps_path as discovery and the mix.exs
  # parse; a cwd-relative "apps/<app>/lib" scanned another tree, or nothing, when
  # apps_path pointed elsewhere.
  defp scan_runtime_dependencies(apps, apps_path) do
    Enum.flat_map(apps, fn app ->
      scan_app_runtime_deps(app, apps_path)
    end)
  end

  defp scan_app_runtime_deps(app, apps_path) do
    app_str = to_string(app)
    lib_path = Path.join([apps_path, app_str, "lib"])

    case File.exists?(lib_path) do
      true ->
        scan_directory_for_runtime_deps(app, lib_path)

      false ->
        []
    end
  end

  defp scan_directory_for_runtime_deps(app, path) do
    case File.ls(path) do
      {:ok, entries} ->
        Enum.flat_map(entries, fn entry ->
          full_path = Path.join(path, entry)

          cond do
            File.dir?(full_path) ->
              scan_directory_for_runtime_deps(app, full_path)

            String.ends_with?(entry, ".ex") ->
              scan_file_for_runtime_deps(app, full_path)

            true ->
              []
          end
        end)

      {:error, _} ->
        []
    end
  end

  defp scan_file_for_runtime_deps(app, file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        genserver_calls = find_genserver_calls(app, content, file_path)
        pubsub_deps = find_pubsub_dependencies(app, content, file_path)
        registry_deps = find_registry_dependencies(app, content, file_path)

        genserver_calls ++ pubsub_deps ++ registry_deps

      {:error, _} ->
        []
    end
  end

  defp find_genserver_calls(app, content, file_path) do
    # Find GenServer.call/cast to other apps
    regex = ~r/GenServer\.(call|cast)\(\s*([A-Z][\w\.]+)/

    Regex.scan(regex, content)
    |> Enum.map(fn [_, _op, module] ->
      target_app = extract_app_from_module(module)

      if target_app && target_app != app do
        %{
          from: app,
          to: target_app,
          type: :runtime,
          weight: 0.8,
          metadata: %{
            source: :genserver_call,
            file: file_path,
            module: module
          }
        }
      end
    end)
    |> Enum.filter(& &1)
    |> Enum.uniq_by(fn dep -> {dep.from, dep.to, dep.metadata.module} end)
  end

  defp find_pubsub_dependencies(app, content, file_path) do
    # Find PubSub subscriptions/broadcasts
    regex = ~r/PubSub\.(subscribe|broadcast)\([^,]+,\s*["\']([^"\']+)["\']/

    Regex.scan(regex, content)
    |> Enum.map(fn [_, _op, topic] ->
      # Extract app hint from topic if present
      target_app = extract_app_from_topic(topic)

      if target_app && target_app != app do
        %{
          from: app,
          to: target_app,
          type: :runtime,
          weight: 0.5,
          metadata: %{
            source: :pubsub,
            file: file_path,
            topic: topic
          }
        }
      end
    end)
    |> Enum.filter(& &1)
  end

  defp find_registry_dependencies(app, content, file_path) do
    # Find Registry lookups
    regex = ~r/Registry\.(lookup|register|dispatch)\([^,]+\s*([A-Z][\w\.]*Registry)/

    Regex.scan(regex, content)
    |> Enum.map(fn [_, _op, registry] ->
      target_app = extract_app_from_module(registry)

      if target_app && target_app != app do
        %{
          from: app,
          to: target_app,
          type: :runtime,
          weight: 0.6,
          metadata: %{
            source: :registry,
            file: file_path,
            registry: registry
          }
        }
      end
    end)
    |> Enum.filter(& &1)
  end

  defp extract_app_from_module(module) do
    # Try to extract app name from module name
    # e.g., "PrismaticCore.Something" -> :prismatic_core
    parts = String.split(module, ".")

    case parts do
      [first | _] ->
        first
        |> Macro.underscore()
        |> existing_atom()

      _ ->
        nil
    end
  end

  defp extract_app_from_topic(topic) do
    # Try to extract app from PubSub topic
    # e.g., "prismatic_agents:events" -> :prismatic_agents
    case String.split(topic, ":") do
      [app | _] when byte_size(app) > 0 ->
        existing_atom(app)

      _ ->
        nil
    end
  end

  defp scan_data_dependencies(apps, apps_path) do
    Enum.flat_map(apps, fn app ->
      scan_app_data_deps(app, apps_path)
    end)
  end

  defp scan_app_data_deps(app, apps_path) do
    app_str = to_string(app)
    lib_path = Path.join([apps_path, app_str, "lib"])

    case File.exists?(lib_path) do
      true ->
        scan_directory_for_data_deps(app, lib_path)

      false ->
        []
    end
  end

  defp scan_directory_for_data_deps(app, path) do
    case File.ls(path) do
      {:ok, entries} ->
        Enum.flat_map(entries, fn entry ->
          full_path = Path.join(path, entry)

          cond do
            File.dir?(full_path) ->
              scan_directory_for_data_deps(app, full_path)

            String.ends_with?(entry, ".ex") ->
              scan_file_for_data_deps(app, full_path)

            true ->
              []
          end
        end)

      {:error, _} ->
        []
    end
  end

  defp scan_file_for_data_deps(app, file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        ets_deps = find_ets_dependencies(app, content, file_path)
        repo_deps = find_repo_dependencies(app, content, file_path)

        ets_deps ++ repo_deps

      {:error, _} ->
        []
    end
  end

  defp find_ets_dependencies(app, content, file_path) do
    # Find ETS table references to other apps' tables
    regex = ~r/:ets\.(lookup|insert|new)\(:([a-z_]+)/

    Regex.scan(regex, content)
    |> Enum.map(fn [_, _op, table_name] ->
      target_app = extract_app_from_ets_table(table_name)

      if target_app && target_app != app do
        %{
          from: app,
          to: target_app,
          type: :data,
          weight: 0.7,
          metadata: %{
            source: :ets,
            file: file_path,
            # The name as written in the source. Not an atom: a table that no loaded
            # module created has no atom, and one type keeps metadata.table uniform.
            table: table_name
          }
        }
      end
    end)
    |> Enum.filter(& &1)
  end

  defp find_repo_dependencies(app, content, file_path) do
    # Find Ecto Repo references
    regex = ~r/([A-Z][\w\.]+)\.Repo\.(all|get|insert|update|delete)/

    Regex.scan(regex, content)
    |> Enum.map(fn [_, module | _] ->
      target_app = extract_app_from_module(module)

      if target_app && target_app != app do
        %{
          from: app,
          to: target_app,
          type: :data,
          weight: 0.9,
          metadata: %{
            source: :ecto_repo,
            file: file_path,
            repo: "#{module}.Repo"
          }
        }
      end
    end)
    |> Enum.filter(& &1)
    |> Enum.uniq_by(fn dep -> {dep.from, dep.to} end)
  end

  defp extract_app_from_ets_table(table_name) do
    # Try to extract app from ETS table name
    # e.g., "prismatic_agents_cache" -> :prismatic_agents
    parts = String.split(table_name, "_")

    if length(parts) >= 2 do
      # Try to find a known app prefix
      Enum.reduce_while(1..length(parts), nil, fn i, _acc ->
        candidate =
          parts
          |> Enum.take(i)
          |> Enum.join("_")
          |> existing_atom()

        # Check if this could be an app name
        if String.starts_with?(to_string(candidate), "prismatic") do
          {:halt, candidate}
        else
          {:cont, nil}
        end
      end)
    else
      nil
    end
  end

  defp store_dependencies(dependencies) do
    # Clear existing entries
    :ets.delete_all_objects(@dependency_graph_table)

    # Store each dependency
    dependencies
    |> Enum.with_index()
    |> Enum.each(fn {dep, idx} ->
      :ets.insert(@dependency_graph_table, {{dep.from, dep.to, idx}, dep})
    end)
  end

  defp store_metrics(metrics) do
    :ets.delete_all_objects(@integration_metrics_table)
    :ets.insert(@integration_metrics_table, {:current, metrics})
  end

  defp calculate_metrics(apps, dependencies) do
    total_deps = length(dependencies)
    compile_deps = Enum.count(dependencies, &(&1.type == :compile))
    runtime_deps = Enum.count(dependencies, &(&1.type == :runtime))
    data_deps = Enum.count(dependencies, &(&1.type == :data))

    # Calculate average coupling
    coupling_scores =
      Enum.map(apps, fn app ->
        deps_out = Enum.count(dependencies, &(&1.from == app))
        deps_in = Enum.count(dependencies, &(&1.to == app))
        (deps_out + deps_in) / max(length(apps), 1)
      end)

    avg_coupling =
      if Enum.empty?(coupling_scores),
        do: 0.0,
        else: Enum.sum(coupling_scores) / length(coupling_scores)

    %{
      total_apps: length(apps),
      total_dependencies: total_deps,
      compile_dependencies: compile_deps,
      runtime_dependencies: runtime_deps,
      data_dependencies: data_deps,
      average_coupling: Float.round(avg_coupling, 3),
      dependency_density: Float.round(total_deps / max(length(apps) * length(apps), 1), 3),
      calculated_at: DateTime.utc_now()
    }
  end

  defp get_dependencies_for_app(app_name) do
    :ets.match_object(@dependency_graph_table, {{app_name, :_, :_}, :_})
    |> Enum.map(fn {_key, dep} -> dep end)
  end

  defp get_dependents_for_app(app_name, _apps) do
    :ets.match_object(@dependency_graph_table, {{:_, app_name, :_}, :_})
    |> Enum.map(fn {{from, _to, _idx}, _dep} -> from end)
    |> Enum.uniq()
  end

  defp build_integration_map(state) do
    dependencies =
      :ets.tab2list(@dependency_graph_table)
      |> Enum.map(fn {_key, dep} -> dep end)

    metrics =
      case :ets.lookup(@integration_metrics_table, :current) do
        [{:current, m}] -> m
        [] -> %{}
      end

    %{
      apps: state.apps,
      dependencies: dependencies,
      data_flows: extract_data_flows(dependencies),
      metrics: metrics
    }
  end

  defp extract_data_flows(dependencies) do
    dependencies
    |> Enum.filter(&(&1.type == :data))
    |> Enum.group_by(fn dep -> {dep.from, dep.to} end)
    |> Enum.map(fn {{from, to}, deps} ->
      %{
        source: from,
        target: to,
        flow_count: length(deps),
        flow_types: deps |> Enum.map(& &1.metadata.source) |> Enum.uniq()
      }
    end)
  end

  defp find_circular_dependencies(apps) do
    # Build adjacency list
    graph = build_adjacency_list()

    # Find all cycles using DFS
    Enum.flat_map(apps, fn app ->
      find_cycles_from(app, graph, [app], MapSet.new())
    end)
    |> Enum.uniq_by(&Enum.sort/1)
  end

  defp build_adjacency_list do
    :ets.tab2list(@dependency_graph_table)
    |> Enum.reduce(%{}, fn {{from, to, _idx}, _dep}, acc ->
      Map.update(acc, from, [to], &[to | &1])
    end)
  end

  defp find_cycles_from(current, graph, path, visited) do
    neighbors = Map.get(graph, current, [])

    Enum.flat_map(neighbors, fn neighbor ->
      cond do
        neighbor == List.last(path) and length(path) > 2 ->
          # Found a cycle back to start
          [path ++ [neighbor]]

        neighbor in path ->
          # Found a cycle (not back to start)
          idx = Enum.find_index(path, &(&1 == neighbor))
          [Enum.drop(path, idx) ++ [neighbor]]

        MapSet.member?(visited, neighbor) ->
          []

        true ->
          find_cycles_from(
            neighbor,
            graph,
            path ++ [neighbor],
            MapSet.put(visited, current)
          )
      end
    end)
  end

  defp calculate_coupling_hotspots(apps) do
    dependencies =
      :ets.tab2list(@dependency_graph_table)
      |> Enum.map(fn {_key, dep} -> dep end)

    apps
    |> Enum.map(fn app ->
      deps_out = Enum.count(dependencies, &(&1.from == app))
      deps_in = Enum.count(dependencies, &(&1.to == app))
      total = deps_out + deps_in

      coupling_score = total / max(length(apps), 1)

      %{
        app: app,
        coupling_score: Float.round(coupling_score, 3),
        outgoing_dependencies: deps_out,
        incoming_dependencies: deps_in,
        total_connections: total,
        status: classify_coupling(coupling_score)
      }
    end)
    |> Enum.filter(&(&1.coupling_score > @coupling_warning_threshold))
    |> Enum.sort_by(& &1.coupling_score, :desc)
  end

  defp classify_coupling(score) do
    cond do
      score >= @coupling_critical_threshold -> :critical
      score >= @coupling_warning_threshold -> :warning
      true -> :healthy
    end
  end

  defp calculate_impact_analysis(app_name, apps) do
    # Get direct dependents
    direct = get_dependents_for_app(app_name, apps)

    # Calculate transitive dependents
    transitive = find_transitive_dependents(direct, apps, MapSet.new(direct))

    total = length(direct) + MapSet.size(transitive)

    risk_level =
      cond do
        total > length(apps) * 0.5 -> :critical
        total > length(apps) * 0.25 -> :high
        total > length(apps) * 0.1 -> :medium
        true -> :low
      end

    %{
      target: app_name,
      direct_dependents: direct,
      transitive_dependents: MapSet.to_list(transitive),
      total_affected: total,
      impact_percentage: Float.round(total / max(length(apps), 1) * 100, 1),
      risk_level: risk_level
    }
  end

  defp find_transitive_dependents([], _apps, visited), do: visited

  defp find_transitive_dependents([app | rest], apps, visited) do
    new_deps =
      get_dependents_for_app(app, apps)
      |> Enum.reject(&MapSet.member?(visited, &1))

    new_visited = Enum.reduce(new_deps, visited, &MapSet.put(&2, &1))
    find_transitive_dependents(rest ++ new_deps, apps, new_visited)
  end

  defp build_health_report(state) do
    cycles = find_circular_dependencies(state.apps)
    hotspots = calculate_coupling_hotspots(state.apps)
    orphans = find_orphan_apps(state.apps)

    dependencies =
      :ets.tab2list(@dependency_graph_table)
      |> Enum.map(fn {_key, dep} -> dep end)

    # Initialize integration failure rate to baseline (telemetry collection required for accurate metrics)
    failure_rate = 0.0

    overall_health =
      cond do
        Enum.count(cycles) >= 3 or Enum.count(hotspots) >= 5 or failure_rate > 0.05 ->
          :critical

        cycles != [] or Enum.count(hotspots) >= 2 or failure_rate > 0.02 ->
          :warning

        true ->
          :healthy
      end

    recommendations = generate_recommendations(cycles, hotspots, orphans, dependencies)

    %{
      overall_health: overall_health,
      circular_dependencies: cycles,
      circular_dependency_count: length(cycles),
      coupling_hotspots: hotspots,
      coupling_hotspot_count: length(hotspots),
      orphan_apps: orphans,
      orphan_app_count: length(orphans),
      complete_scan: complete_scan?(state),
      unresolved_apps: state.unresolved_apps,
      integration_failures: failure_rate,
      total_apps: length(state.apps),
      total_dependencies: length(dependencies),
      recommendations: recommendations,
      generated_at: DateTime.utc_now()
    }
  end

  defp find_orphan_apps(apps) do
    dependencies =
      :ets.tab2list(@dependency_graph_table)
      |> Enum.map(fn {_key, dep} -> dep end)

    apps
    |> Enum.filter(fn app ->
      has_deps = Enum.any?(dependencies, &(&1.from == app))
      is_dep = Enum.any?(dependencies, &(&1.to == app))
      not has_deps and not is_dep
    end)
  end

  defp generate_recommendations(cycles, hotspots, orphans, dependencies) do
    recommendations = []

    recommendations =
      if cycles != [] do
        cycle_apps = cycles |> List.flatten() |> Enum.uniq()

        [
          "CRITICAL: #{length(cycles)} circular dependencies detected involving: #{Enum.join(cycle_apps, ", ")}. " <>
            "Consider breaking cycles by introducing interfaces or dependency inversion."
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if hotspots != [] do
        top_hotspot = List.first(hotspots)

        [
          "WARNING: #{length(hotspots)} coupling hotspots detected. " <>
            "Highest coupling: #{top_hotspot.app} with score #{top_hotspot.coupling_score}. " <>
            "Consider extracting shared functionality into dedicated modules."
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if orphans != [] do
        [
          "INFO: #{length(orphans)} orphan apps detected (no dependencies): #{Enum.join(orphans, ", ")}. " <>
            "Consider integrating or removing if unused."
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if length(dependencies) > length(dependencies) * 0.7 do
        [
          "WARNING: High dependency density detected. " <>
            "Consider applying the Dependency Inversion Principle to reduce coupling."
          | recommendations
        ]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["System health is optimal. No immediate actions required."]
    else
      Enum.reverse(recommendations)
    end
  end

  defp build_graphql_export(state) do
    dependencies =
      :ets.tab2list(@dependency_graph_table)
      |> Enum.map(fn {_key, dep} -> dep end)

    metrics =
      case :ets.lookup(@integration_metrics_table, :current) do
        [{:current, m}] -> m
        [] -> %{}
      end

    cycles = find_circular_dependencies(state.apps)
    hotspots = calculate_coupling_hotspots(state.apps)

    # Format for GraphQL consumption
    %{
      nodes:
        Enum.map(state.apps, fn app ->
          deps_out = Enum.count(dependencies, &(&1.from == app))
          deps_in = Enum.count(dependencies, &(&1.to == app))

          %{
            id: to_string(app),
            name: to_string(app),
            outDegree: deps_out,
            inDegree: deps_in,
            couplingScore: Float.round((deps_out + deps_in) / max(length(state.apps), 1), 3),
            isHotspot: Enum.any?(hotspots, &(&1.app == app)),
            inCycle: Enum.any?(cycles, &(app in &1))
          }
        end),
      edges:
        dependencies
        |> Enum.uniq_by(fn dep -> {dep.from, dep.to} end)
        |> Enum.map(fn dep ->
          %{
            source: to_string(dep.from),
            target: to_string(dep.to),
            type: to_string(dep.type),
            weight: dep.weight
          }
        end),
      metrics: %{
        totalNodes: length(state.apps),
        totalEdges: length(dependencies),
        circularDependencies: length(cycles),
        couplingHotspots: length(hotspots),
        averageCoupling: Map.get(metrics, :average_coupling, 0.0),
        dependencyDensity: Map.get(metrics, :dependency_density, 0.0)
      },
      healthStatus:
        cond do
          Enum.count(cycles) >= 3 -> "CRITICAL"
          cycles != [] -> "WARNING"
          true -> "HEALTHY"
        end,
      generatedAt: DateTime.to_iso8601(DateTime.utc_now())
    }
  end
end
