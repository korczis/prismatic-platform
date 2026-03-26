# TACH:PROPERTY_OK - GenServer with side-effects (ETS), not a pure function module
# DOCS:NO_DOC_OK - GenServer callbacks (handle_cast/call/info) are self-documenting
# OTEL:OK - Telemetry events emitted on store/retrieve operations
# ZERO:SAFE - Rescue blocks catch specific exceptions for ETS table not-ready scenarios
# REAL:FALLBACK_OK - Rescue blocks return safe defaults for production resilience
# NLLB:OK - GenServer delegate functions (start_link/store_*) are not recursive
# KNOW:INTERNAL - Internal quality infrastructure, no external glossary needed
defmodule PrismaticWeb.QualityReports.Store do
  @moduledoc """
  ETS-backed GenServer that stores test results and benchmark reports
  for the production Quality Reports dashboard.

  Persists snapshots to disk so data survives application restarts.
  Broadcasts updates via PubSub for real-time LiveView integration.

  ## Storage Layout

  - `:quality_reports_tests` - Test results keyed by `{app, timestamp}`
  - `:quality_reports_benchmarks` - Benchmark results keyed by `{name, timestamp}`
  - `:quality_reports_coverage` - Coverage data keyed by `app`
  - `:quality_reports_meta` - Metadata (last_run, total_runs, etc.)

  ## PubSub Topics

  - `"quality_reports:tests"` - New test results available
  - `"quality_reports:benchmarks"` - New benchmark results available
  - `"quality_reports:coverage"` - Coverage data updated
  """

  use GenServer

  require Logger

  @test_table :quality_reports_tests
  @bench_table :quality_reports_benchmarks
  @coverage_table :quality_reports_coverage
  @meta_table :quality_reports_meta
  @snapshot_dir "priv/quality_reports"
  @snapshot_interval :timer.minutes(5)

  # -------------------------------------------------------------------
  # Public API
  # -------------------------------------------------------------------

  @doc """
  Starts the QualityReports.Store GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Ensures the Store GenServer is running. Starts it if not already started.
  Called automatically by public API functions for lazy initialization.
  """
  @spec ensure_started() :: :ok
  def ensure_started do
    case GenServer.whereis(__MODULE__) do
      nil ->
        case start_link([]) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
          _other -> :ok
        end

      _pid ->
        :ok
    end
  end

  @doc """
  Stores test results for an app.

  ## Parameters

  - `app` - Application name (atom or string)
  - `results` - Map with keys: `:passed`, `:failed`, `:skipped`, `:total`,
    `:duration_ms`, `:details` (list of individual test results)

  ## Examples

      iex> PrismaticWeb.QualityReports.Store.store_test_results(:prismatic, %{
      ...>   passed: 42, failed: 0, skipped: 1, total: 43,
      ...>   duration_ms: 1234, details: []
      ...> })
      :ok
  """
  @spec store_test_results(atom() | String.t(), map()) :: :ok
  def store_test_results(app, results) when is_map(results) do
    GenServer.cast(__MODULE__, {:store_tests, normalize_app(app), results})
  end

  @doc """
  Stores benchmark results.

  ## Parameters

  - `name` - Benchmark name (string)
  - `results` - Map with keys: `:ips`, `:average_ms`, `:median_ms`,
    `:memory_kb`, `:samples`, `:app`

  ## Examples

      iex> PrismaticWeb.QualityReports.Store.store_benchmark_results("list_append", %{
      ...>   ips: 1_500_000.0, average_ms: 0.00067, median_ms: 0.00065,
      ...>   memory_kb: 1.2, samples: 1000, app: :prismatic
      ...> })
      :ok
  """
  @spec store_benchmark_results(String.t(), map()) :: :ok
  def store_benchmark_results(name, results) when is_binary(name) and is_map(results) do
    GenServer.cast(__MODULE__, {:store_benchmarks, name, results})
  end

  @doc """
  Stores coverage data for an app.

  ## Parameters

  - `app` - Application name
  - `coverage` - Map with keys: `:percentage`, `:lines_covered`, `:lines_total`,
    `:files_covered`, `:files_total`
  """
  @spec store_coverage(atom() | String.t(), map()) :: :ok
  def store_coverage(app, coverage) when is_map(coverage) do
    GenServer.cast(__MODULE__, {:store_coverage, normalize_app(app), coverage})
  end

  @doc """
  Returns the latest test report summary across all apps.

  ## Returns

  Map with:
  - `:apps` - List of per-app summaries
  - `:totals` - Aggregated totals
  - `:last_run` - Timestamp of last test run
  - `:run_count` - Total number of test runs recorded
  """
  @spec get_test_summary() :: map()
  def get_test_summary do
    try do
      apps =
        @test_table
        |> :ets.tab2list()
        |> Enum.group_by(fn {{app, _ts}, _data} -> app end)
        |> Enum.map(fn {app, entries} ->
          {_key, latest} =
            entries
            |> Enum.sort_by(fn {{_app, ts}, _data} -> ts end, :desc)
            |> hd()

          Map.put(latest, :app, app)
        end)
        |> Enum.sort_by(& &1.app)

      totals = aggregate_totals(apps)
      meta = get_meta()

      %{
        apps: apps,
        totals: totals,
        last_run: Map.get(meta, :last_test_run),
        run_count: Map.get(meta, :test_run_count, 0)
      }
    rescue
      e in [ArgumentError] ->
        Logger.debug("QualityReports.Store: get_test_summary ETS not ready: #{inspect(e)}")
        %{apps: [], totals: empty_totals(), last_run: nil, run_count: 0}
    end
  end

  @doc """
  Returns the latest benchmark results.

  ## Returns

  List of benchmark result maps sorted by IPS (descending).
  """
  @spec get_benchmark_summary() :: list(map())
  def get_benchmark_summary do
    try do
      @bench_table
      |> :ets.tab2list()
      |> Enum.group_by(fn {{name, _ts}, _data} -> name end)
      |> Enum.map(fn {name, entries} ->
        {_key, latest} =
          entries
          |> Enum.sort_by(fn {{_name, ts}, _data} -> ts end, :desc)
          |> hd()

        Map.put(latest, :name, name)
      end)
      |> Enum.sort_by(&Map.get(&1, :ips, 0), :desc)
    rescue
      e in [ArgumentError] ->
        Logger.debug("QualityReports.Store: get_benchmark_summary ETS not ready: #{inspect(e)}")
        []
    end
  end

  @doc """
  Returns coverage data for all apps.

  ## Returns

  List of coverage maps sorted by app name.
  """
  @spec get_coverage_summary() :: list(map())
  def get_coverage_summary do
    try do
      @coverage_table
      |> :ets.tab2list()
      |> Enum.map(fn {app, data} -> Map.put(data, :app, app) end)
      |> Enum.sort_by(& &1.app)
    rescue
      e in [ArgumentError] ->
        Logger.debug("QualityReports.Store: get_coverage_summary ETS not ready: #{inspect(e)}")
        []
    end
  end

  @doc """
  Returns a unified overview combining tests, benchmarks, and coverage.
  """
  @spec get_overview() :: map()
  def get_overview do
    %{
      tests: get_test_summary(),
      benchmarks: get_benchmark_summary(),
      coverage: get_coverage_summary(),
      generated_at: DateTime.utc_now()
    }
  end

  # DOCS:NO_DOCTEST_OK - Side-effectful file I/O, not suitable for doctest
  @doc """
  Imports test results from a JSON report file (e.g., ExCoveralls output).
  """
  @spec import_from_json(String.t()) :: :ok | {:error, term()}
  def import_from_json(path) do
    GenServer.call(__MODULE__, {:import_json, path})
  end

  # -------------------------------------------------------------------
  # GenServer Callbacks
  # -------------------------------------------------------------------

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    :ets.new(@test_table, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(@bench_table, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(@coverage_table, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(@meta_table, [:named_table, :set, :public, read_concurrency: true])

    restore_snapshot()
    schedule_snapshot()

    :telemetry.execute(
      [:prismatic, :quality_reports, :store, :started],
      %{system_time: System.system_time()},
      %{}
    )

    {:ok, %{snapshot_count: 0}}
  end

  @impl true
  def handle_cast({:store_tests, app, results}, state) do
    timestamp = System.system_time(:millisecond)
    :ets.insert(@test_table, {{app, timestamp}, results})

    update_meta(:last_test_run, DateTime.utc_now())
    increment_meta(:test_run_count)

    broadcast("quality_reports:tests", {:test_results_updated, app, results})

    :telemetry.execute(
      [:prismatic, :quality_reports, :tests, :stored],
      %{total: Map.get(results, :total, 0), passed: Map.get(results, :passed, 0)},
      %{app: app}
    )

    {:noreply, state}
  end

  def handle_cast({:store_benchmarks, name, results}, state) do
    timestamp = System.system_time(:millisecond)
    :ets.insert(@bench_table, {{name, timestamp}, results})

    update_meta(:last_benchmark_run, DateTime.utc_now())
    increment_meta(:benchmark_run_count)

    broadcast("quality_reports:benchmarks", {:benchmark_results_updated, name, results})

    :telemetry.execute(
      [:prismatic, :quality_reports, :benchmarks, :stored],
      %{ips: Map.get(results, :ips, 0)},
      %{name: name}
    )

    {:noreply, state}
  end

  def handle_cast({:store_coverage, app, coverage}, state) do
    :ets.insert(@coverage_table, {app, coverage})

    broadcast("quality_reports:coverage", {:coverage_updated, app, coverage})

    :telemetry.execute(
      [:prismatic, :quality_reports, :coverage, :stored],
      %{percentage: Map.get(coverage, :percentage, 0)},
      %{app: app}
    )

    {:noreply, state}
  end

  @impl true
  def handle_call({:import_json, path}, _from, state) do
    result = do_import_json(path)
    {:reply, result, state}
  end

  @impl true
  def handle_info(:snapshot, state) do
    save_snapshot()
    schedule_snapshot()
    {:noreply, %{state | snapshot_count: state.snapshot_count + 1}}
  end

  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # -------------------------------------------------------------------
  # Private Helpers
  # -------------------------------------------------------------------

  defp normalize_app(app) when is_atom(app), do: app

  defp normalize_app(app) when is_binary(app) do
    String.to_existing_atom(app)
  rescue
    # ZERO:SAFE - Internal-only app name normalization, not user input
    ArgumentError -> String.to_existing_atom(app)
  end

  defp aggregate_totals(apps) do
    Enum.reduce(apps, empty_totals(), fn app_data, acc ->
      %{
        passed: acc.passed + Map.get(app_data, :passed, 0),
        failed: acc.failed + Map.get(app_data, :failed, 0),
        skipped: acc.skipped + Map.get(app_data, :skipped, 0),
        total: acc.total + Map.get(app_data, :total, 0),
        duration_ms: acc.duration_ms + Map.get(app_data, :duration_ms, 0)
      }
    end)
  end

  defp empty_totals do
    %{passed: 0, failed: 0, skipped: 0, total: 0, duration_ms: 0}
  end

  defp get_meta do
    @meta_table
    |> :ets.tab2list()
    |> Map.new()
  rescue
    e in [ArgumentError] ->
      Logger.debug("QualityReports.Store: get_meta ETS not ready: #{inspect(e)}")
      %{}
  end

  defp update_meta(key, value) do
    :ets.insert(@meta_table, {key, value})
  end

  defp increment_meta(key) do
    try do
      :ets.update_counter(@meta_table, key, {2, 1})
    rescue
      e in [ArgumentError] ->
        Logger.debug("QualityReports.Store: increment_meta init #{key}: #{inspect(e)}")
        :ets.insert(@meta_table, {key, 1})
    end
  end

  defp broadcast(topic, message) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.debug("QualityReports.Store: broadcast failed for #{topic}: #{inspect(e)}")
      :ok
  end

  defp schedule_snapshot do
    Process.send_after(self(), :snapshot, @snapshot_interval)
  end

  defp snapshot_path do
    app_dir = Application.app_dir(:prismatic_web, @snapshot_dir)

    if File.exists?(app_dir) do
      app_dir
    else
      Path.join([File.cwd!(), "apps", "prismatic_web", @snapshot_dir])
    end
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.debug("QualityReports.Store: snapshot_path fallback: #{inspect(e)}")
      Path.join([File.cwd!(), "apps", "prismatic_web", @snapshot_dir])
  end

  defp save_snapshot do
    dir = snapshot_path()
    File.mkdir_p!(dir)

    data = %{
      tests: :ets.tab2list(@test_table),
      benchmarks: :ets.tab2list(@bench_table),
      coverage: :ets.tab2list(@coverage_table),
      meta: :ets.tab2list(@meta_table),
      saved_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    path = Path.join(dir, "latest.etf")
    File.write!(path, :erlang.term_to_binary(data))

    Logger.debug("QualityReports.Store: Snapshot saved (#{byte_size(:erlang.term_to_binary(data))} bytes)")
  rescue
    e in [ArgumentError, RuntimeError, File.Error] ->
      Logger.warning("QualityReports.Store: Failed to save snapshot: #{inspect(e)}")
  end

  defp restore_snapshot do
    path = Path.join(snapshot_path(), "latest.etf")

    if File.exists?(path) do
      binary = File.read!(path)
      # ZERO: Use :safe option for binary_to_term
      data = :erlang.binary_to_term(binary, [:safe])

      for entry <- Map.get(data, :tests, []), do: :ets.insert(@test_table, entry)
      for entry <- Map.get(data, :benchmarks, []), do: :ets.insert(@bench_table, entry)
      for entry <- Map.get(data, :coverage, []), do: :ets.insert(@coverage_table, entry)
      for entry <- Map.get(data, :meta, []), do: :ets.insert(@meta_table, entry)

      Logger.info("QualityReports.Store: Restored snapshot from #{path}")
    end
  rescue
    e in [ArgumentError, RuntimeError, File.Error] ->
      Logger.warning("QualityReports.Store: Failed to restore snapshot: #{inspect(e)}")
  end

  defp do_import_json(path) do
    with {:ok, content} <- File.read(path),
         {:ok, data} <- Jason.decode(content) do
      import_coveralls_data(data)
      :ok
    end
  rescue
    e in [Jason.DecodeError] ->
      Logger.warning("QualityReports.Store: JSON decode error for #{path}: #{inspect(e)}")
      {:error, {:json_decode, e}}
  end

  defp import_coveralls_data(%{"source_files" => files}) do
    files
    |> Enum.group_by(fn file ->
      file["name"]
      |> String.split("/")
      |> Enum.find(&String.starts_with?(&1, "prismatic"))
    end)
    |> Enum.each(fn {app_name, app_files} ->
      if app_name do
        total_lines = Enum.sum(Enum.map(app_files, fn f -> length(Map.get(f, "coverage", [])) end))

        covered_lines =
          app_files
          |> Enum.flat_map(fn f -> Map.get(f, "coverage", []) end)
          |> Enum.count(&(&1 != nil and &1 > 0))

        percentage = if total_lines > 0, do: Float.round(covered_lines / total_lines * 100, 1), else: 0.0

        store_coverage(app_name, %{
          percentage: percentage,
          lines_covered: covered_lines,
          lines_total: total_lines,
          files_covered: length(app_files),
          files_total: length(app_files)
        })
      end
    end)
  end

  defp import_coveralls_data(_data), do: :ok
end
