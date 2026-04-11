defmodule PrismaticWeb.DevTools.BenchmarkRunner do
  @moduledoc """
  Benchmark runner for the Prismatic Platform with Benchee integration.

  Features:
  - Auto-discover and execute benchmark files
  - Real-time benchmark execution progress
  - Results storage and comparison
  - Performance trend analysis
  - Chart.js integration for visualizations
  """

  use GenServer

  require Logger

  @benchmarks_table :dev_tools_benchmarks
  @results_table :dev_tools_benchmark_results

  @type benchmark_result :: %{
          name: String.t(),
          app: String.t(),
          ips: float(),
          average: float(),
          deviation: float(),
          median: float(),
          memory_usage: non_neg_integer() | nil,
          timestamp: DateTime.t()
        }

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Public API

  @spec run_benchmarks() :: :ok
  def run_benchmarks do
    GenServer.cast(__MODULE__, :run_benchmarks)
  end

  @spec run_app_benchmarks(String.t()) :: :ok
  def run_app_benchmarks(app_name) do
    GenServer.cast(__MODULE__, {:run_app_benchmarks, app_name})
  end

  @spec get_benchmark_status() :: %{status: atom(), progress: float(), current_benchmark: String.t() | nil}
  def get_benchmark_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @spec get_benchmark_results() :: [benchmark_result()]
  def get_benchmark_results do
    case :ets.whereis(@results_table) do
      :undefined ->
        []

      _ref ->
        @results_table
        |> :ets.tab2list()
        |> Enum.map(fn {_key, result} -> result end)
        |> Enum.sort_by(& &1.timestamp, :desc)
    end
  end

  @spec get_app_results(String.t()) :: [benchmark_result()]
  def get_app_results(app_name) do
    case :ets.whereis(@results_table) do
      :undefined ->
        []

      _ref ->
        @results_table
        |> :ets.match({{:"$1", :"$2"}, :"$3"})
        |> Enum.filter(fn [app, _benchmark, _result] -> app == app_name end)
        |> Enum.map(fn [_app, _benchmark, result] -> result end)
        |> Enum.sort_by(& &1.timestamp, :desc)
    end
  end

  @spec list_benchmark_files() :: [%{app: String.t(), file: String.t(), path: String.t()}]
  def list_benchmark_files do
    "apps"
    |> File.ls!()
    |> Enum.flat_map(fn app ->
      bench_dir = Path.join(["apps", app, "bench"])

      if File.dir?(bench_dir) do
        bench_dir
        |> File.ls!()
        |> Enum.filter(&String.ends_with?(&1, ".exs"))
        |> Enum.map(fn file ->
          %{app: app, file: file, path: Path.join([bench_dir, file])}
        end)
      else
        []
      end
    end)
  end

  @spec get_performance_trends(String.t(), non_neg_integer()) :: [%{timestamp: DateTime.t(), ips: float()}]
  def get_performance_trends(benchmark_name, days_back \\ 7) do
    cutoff = DateTime.add(DateTime.utc_now(), -days_back * 24 * 3600)

    case :ets.whereis(@results_table) do
      :undefined ->
        []

      _ref ->
        @results_table
        |> :ets.match({{:"$1", :"$2"}, :"$3"})
        |> Enum.filter(fn [_app, name, result] ->
          name == benchmark_name and DateTime.after?(result.timestamp, cutoff)
        end)
        |> Enum.map(fn [_app, _name, result] ->
          %{timestamp: result.timestamp, ips: result.ips}
        end)
        |> Enum.sort_by(& &1.timestamp, :desc)
    end
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    init_tables()

    state = %{
      status: :idle,
      progress: 0.0,
      current_benchmark: nil,
      total_benchmarks: 0,
      completed_benchmarks: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      status: state.status,
      progress: state.progress,
      current_benchmark: state.current_benchmark
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast(:run_benchmarks, state) do
    if state.status == :idle do
      benchmark_files = list_benchmark_files()
      send(self(), {:execute_benchmarks, benchmark_files})
      {:noreply, %{state | status: :running, progress: 0.0, total_benchmarks: length(benchmark_files)}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:run_app_benchmarks, app_name}, state) do
    if state.status == :idle do
      benchmark_files = Enum.filter(list_benchmark_files(), &(&1.app == app_name))
      send(self(), {:execute_benchmarks, benchmark_files})
      {:noreply, %{state | status: :running, progress: 0.0, total_benchmarks: length(benchmark_files)}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:execute_benchmarks, benchmark_files}, state) do
    Logger.info("[BenchmarkRunner] Starting benchmark execution for #{length(benchmark_files)} files")

    final_state =
      Enum.reduce(benchmark_files, state, fn bench_file, acc_state ->
        Logger.info("[BenchmarkRunner] Running benchmark: #{bench_file.app}/#{bench_file.file}")

        updated_state = %{acc_state | current_benchmark: "#{bench_file.app}/#{bench_file.file}"}

        case run_benchmark_file(bench_file) do
          {:ok, results} ->
            store_benchmark_results(bench_file.app, results)
            broadcast_benchmark_results(bench_file.app, results)

            completed = acc_state.completed_benchmarks + 1

            progress =
              if acc_state.total_benchmarks > 0,
                do: completed / acc_state.total_benchmarks * 100.0,
                else: 100.0

            broadcast_status(:running, progress, updated_state.current_benchmark)

            %{updated_state | completed_benchmarks: completed, progress: progress}

          {:error, reason} ->
            Logger.warning("[BenchmarkRunner] Failed to run #{bench_file.app}/#{bench_file.file}: #{inspect(reason)}")
            updated_state
        end
      end)

    Logger.info("[BenchmarkRunner] Benchmark execution completed")
    broadcast_status(:completed, 100.0, nil)

    {:noreply, %{final_state | status: :idle, current_benchmark: nil}}
  rescue
    error ->
      Logger.error("[BenchmarkRunner] Benchmark execution failed: #{inspect(error)}")
      broadcast_status(:failed, 0.0, nil)
      {:noreply, %{state | status: :idle}}
  end

  # Private functions

  defp init_tables do
    for table <- [@benchmarks_table, @results_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:named_table, :public, :bag, {:read_concurrency, true}])

        _ref ->
          table
      end
    end
  end

  defp run_benchmark_file(bench_file) do
    app_path = Path.join(["apps", bench_file.app])

    # Execute the benchmark file using Benchee
    case System.cmd("mix", ["run", bench_file.path], cd: app_path, stderr_to_stdout: true) do
      {output, 0} ->
        results = parse_benchmark_output(output)
        {:ok, results}

      {output, _exit_code} ->
        Logger.warning("[BenchmarkRunner] Benchmark failed: #{output}")
        {:error, {:execution_failed, output}}
    end
  rescue
    error ->
      {:error, error}
  end

  defp parse_benchmark_output(output) do
    # Simple parsing of Benchee output
    # In production, you'd use proper Benchee result handling
    lines = String.split(output, "\n")

    lines
    |> Enum.filter(&String.contains?(&1, "ips"))
    |> Enum.map(&parse_benchmark_line/1)
    |> Enum.filter(&(&1 != nil))
  end

  defp parse_benchmark_line(line) do
    # Parse lines like "function_name    1000.00 ips (1.00 ms)"
    case Regex.run(~r/(\w+)\s+([\d.]+)\s+ips\s+\(([\d.]+)\s+(\w+)\)/, line) do
      [_, name, ips_str, time_str, time_unit] ->
        case {Float.parse(ips_str), Float.parse(time_str)} do
          {{ips, _}, {time, _}} ->
            # Convert time to microseconds
            time_us =
              case time_unit do
                "ms" -> time * 1000
                "μs" -> time
                "ns" -> time / 1000
                _ -> time
              end

            %{
              name: name,
              # Will be set by caller
              app: "unknown",
              ips: ips,
              average: time_us,
              # Would need more sophisticated parsing
              deviation: 0.0,
              median: time_us,
              memory_usage: nil,
              timestamp: DateTime.utc_now()
            }

          _ ->
            nil
        end

      _ ->
        nil
    end
  end

  defp store_benchmark_results(app_name, results) do
    Enum.each(results, fn result ->
      updated_result = %{result | app: app_name}
      key = {app_name, result.name}
      :ets.insert(@results_table, {key, updated_result})
    end)
  end

  defp broadcast_status(status, progress, current_benchmark) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "benchmark_runner_status", {
      :benchmark_status,
      %{status: status, progress: progress, current_benchmark: current_benchmark}
    })
  end

  defp broadcast_benchmark_results(app_name, results) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "benchmark_runner_results", {
      :benchmark_results,
      %{app: app_name, results: results, timestamp: DateTime.utc_now()}
    })
  end
end
