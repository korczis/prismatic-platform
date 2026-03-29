defmodule PrismaticApi.Benchmark.ApiBenchmark do
  @moduledoc """
  Comprehensive API endpoint benchmarks for Prismatic API.

  Measures:
  - Request latency (min, max, mean, percentiles)
  - Throughput (requests per second)
  - Memory allocation per request
  - Cache hit rates

  ## Usage

  ```elixir
  # Run all benchmarks
  PrismaticApi.Benchmark.ApiBenchmark.run()

  # Run specific benchmark
  PrismaticApi.Benchmark.ApiBenchmark.benchmark_health()

  # Run with options
  PrismaticApi.Benchmark.ApiBenchmark.run(warmup: 2, time: 10)
  ```

  ## Running from command line

  ```bash
  mix run apps/prismatic_api/benchmark/api_benchmark.ex
  ```
  """

  require Logger

  alias Plug.Test

  @default_opts [
    warmup: 2,
    time: 5,
    parallel: 1,
    memory_time: 2,
    formatters: [
      Benchee.Formatters.Console
    ]
  ]

  @doc """
  Runs all API benchmarks.
  """
  @spec run(keyword()) :: :ok
  def run(opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)

    Logger.info("Starting Prismatic API Benchmarks")
    Logger.info("Options: #{inspect(opts)}")

    # Ensure application is started
    ensure_started()

    benchmarks = %{
      "health_check" => fn -> benchmark_health() end,
      "list_endpoints" => fn -> benchmark_list_endpoints() end,
      "dispatch_get" => fn -> benchmark_dispatch_get() end,
      "dispatch_post" => fn -> benchmark_dispatch_post() end,
      "registry_lookup" => fn -> benchmark_registry_lookup() end,
      "cache_get" => fn -> benchmark_cache_get() end,
      "cache_put" => fn -> benchmark_cache_put() end,
      "type_resolution" => fn -> benchmark_type_resolution() end
    }

    result =
      if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
        apply(Benchee, :run, [benchmarks, opts])
      else
        {:error, :benchee_not_available}
      end

    case result do
      {:error, :benchee_not_available} = error -> error
      _ -> :ok
    end
  end

  @doc """
  Benchmarks the health check endpoint.
  """
  @spec benchmark_health() :: map()
  def benchmark_health do
    conn = build_conn(:get, "/api/v1/health")
    PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
  end

  @doc """
  Benchmarks the endpoint listing.
  """
  @spec benchmark_list_endpoints() :: map()
  def benchmark_list_endpoints do
    conn = build_conn(:get, "/api/v1/endpoints")
    PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
  end

  @doc """
  Benchmarks a GET dispatch request.
  """
  @spec benchmark_dispatch_get() :: map()
  def benchmark_dispatch_get do
    conn = build_conn(:get, "/api/v1/storage/supported_adapters")
    PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
  end

  @doc """
  Benchmarks a POST dispatch request.
  """
  @spec benchmark_dispatch_post() :: map()
  def benchmark_dispatch_post do
    conn =
      :post
      |> build_conn("/api/v1/3_nl/detect_language", %{"text" => "Hello, world!"})
      |> Plug.Conn.put_req_header("content-type", "application/json")

    PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
  end

  @doc """
  Benchmarks direct registry lookups.
  """
  @spec benchmark_registry_lookup() :: any()
  def benchmark_registry_lookup do
    PrismaticApi.Discovery.Registry.lookup("storage", "supported_adapters")
  end

  @doc """
  Benchmarks cache get operations.
  """
  @spec benchmark_cache_get() :: any()
  def benchmark_cache_get do
    # First ensure something is cached
    PrismaticApi.Cache.CacheManager.put(:benchmark_key, %{data: "test_value"})
    PrismaticApi.Cache.CacheManager.get(:benchmark_key)
  end

  @doc """
  Benchmarks cache put operations.
  """
  @spec benchmark_cache_put() :: any()
  def benchmark_cache_put do
    key = {:benchmark, :erlang.unique_integer()}
    PrismaticApi.Cache.CacheManager.put(key, %{data: "test_value", timestamp: DateTime.utc_now()})
  end

  @doc """
  Benchmarks type resolution.
  """
  @spec benchmark_type_resolution() :: any()
  def benchmark_type_resolution do
    # Resolve a typical spec
    spec_ast = {:type, 0, :binary, []}
    PrismaticApi.Types.Mapper.resolve_type(spec_ast)
  end

  @doc """
  Runs a quick benchmark for a single endpoint.
  """
  @spec quick_benchmark(String.t(), String.t(), keyword()) :: map()
  def quick_benchmark(app, action, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 1000)
    method = Keyword.get(opts, :method, :get)
    params = Keyword.get(opts, :params, %{})

    ensure_started()

    path = "/api/v1/#{app}/#{action}"

    # Warmup
    for _ <- 1..100 do
      conn = build_conn(method, path, params)
      PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
    end

    # Measure
    start_time = System.monotonic_time(:microsecond)
    start_reductions = get_reductions()

    results =
      for _ <- 1..iterations do
        conn = build_conn(method, path, params)
        {time, _result} = :timer.tc(fn -> PrismaticApi.Router.call(conn, PrismaticApi.Router.init([])) end)
        time
      end

    end_time = System.monotonic_time(:microsecond)
    end_reductions = get_reductions()

    total_time = end_time - start_time
    total_reductions = end_reductions - start_reductions

    sorted = Enum.sort(results)
    count = length(sorted)

    %{
      endpoint: "#{app}/#{action}",
      iterations: iterations,
      total_time_ms: total_time / 1000,
      avg_time_us: Enum.sum(results) / count,
      min_time_us: Enum.min(sorted),
      max_time_us: Enum.max(sorted),
      p50_us: Enum.at(sorted, div(count, 2)),
      p95_us: Enum.at(sorted, trunc(count * 0.95)),
      p99_us: Enum.at(sorted, trunc(count * 0.99)),
      requests_per_second: iterations / (total_time / 1_000_000),
      reductions_per_request: total_reductions / iterations
    }
  end

  @doc """
  Runs a concurrent benchmark.
  """
  @spec concurrent_benchmark(String.t(), String.t(), keyword()) :: map()
  def concurrent_benchmark(app, action, opts \\ []) do
    concurrency = Keyword.get(opts, :concurrency, 10)
    duration_seconds = Keyword.get(opts, :duration_seconds, 5)
    method = Keyword.get(opts, :method, :get)
    params = Keyword.get(opts, :params, %{})

    ensure_started()

    path = "/api/v1/#{app}/#{action}"
    deadline = System.monotonic_time(:second) + duration_seconds

    # Start concurrent workers
    parent = self()

    workers =
      for worker_id <- 1..concurrency do
        spawn(fn ->
          results = run_until_deadline(method, path, params, deadline)
          send(parent, {:worker_done, worker_id, results})
        end)
      end

    # Collect results
    all_results =
      for _ <- workers, reduce: [] do
        acc ->
          receive do
            {:worker_done, _id, results} -> results ++ acc
          after
            duration_seconds * 1000 + 1000 -> acc
          end
      end

    if all_results == [] do
      %{error: "No results collected"}
    else
      sorted = Enum.sort(all_results)
      count = length(sorted)

      %{
        endpoint: "#{app}/#{action}",
        concurrency: concurrency,
        duration_seconds: duration_seconds,
        total_requests: count,
        requests_per_second: count / duration_seconds,
        avg_time_us: Enum.sum(sorted) / count,
        min_time_us: Enum.min(sorted),
        max_time_us: Enum.max(sorted),
        p50_us: Enum.at(sorted, div(count, 2)),
        p95_us: Enum.at(sorted, trunc(count * 0.95)),
        p99_us: Enum.at(sorted, trunc(count * 0.99))
      }
    end
  end

  # Private functions

  defp build_conn(method, path, params \\ %{}) do
    Test.conn(method, path, params)
    |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
  end

  defp ensure_started do
    # Ensure required applications are started
    Application.ensure_all_started(:prismatic_api)
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.debug("Failed to start prismatic_api: #{inspect(e)}")
      :ok
  end

  defp get_reductions do
    {:reductions, reductions} = Process.info(self(), :reductions)
    reductions
  end

  defp run_until_deadline(method, path, params, deadline) do
    if System.monotonic_time(:second) < deadline do
      conn = build_conn(method, path, params)
      {time, _result} = :timer.tc(fn -> PrismaticApi.Router.call(conn, PrismaticApi.Router.init([])) end)
      [time | run_until_deadline(method, path, params, deadline)]
    else
      []
    end
  end
end

# Allow running directly with `mix run`
if Mix.env() != :test do
  PrismaticApi.Benchmark.ApiBenchmark.run()
end
