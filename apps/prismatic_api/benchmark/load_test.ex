defmodule PrismaticApi.Benchmark.LoadTest do
  @moduledoc """
  Concurrent request handling verification for Prismatic API.

  Validates system behavior under:
  - High concurrency (1000+ concurrent connections)
  - Sustained load (10,000+ RPM)
  - Traffic spikes (sudden bursts)
  - Mixed workload patterns

  ## Usage

  ```elixir
  # Run basic load test
  PrismaticApi.Benchmark.LoadTest.run()

  # Run with custom parameters
  PrismaticApi.Benchmark.LoadTest.run(
    concurrency: 100,
    duration_seconds: 60,
    target_rps: 1000
  )

  # Run specific scenarios
  PrismaticApi.Benchmark.LoadTest.sustained_load_test()
  PrismaticApi.Benchmark.LoadTest.spike_test()
  ```
  """

  require Logger

  alias Plug.Test

  @default_opts [
    concurrency: 50,
    duration_seconds: 10,
    target_rps: 500,
    endpoints: [
      {"/api/v1/health", :get, %{}},
      {"/api/v1/endpoints", :get, %{}},
      {"/api/v1/storage/supported_adapters", :get, %{}}
    ]
  ]

  @doc """
  Runs a comprehensive load test.
  """
  @spec run(keyword()) :: map()
  def run(opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)

    Logger.info("""
    Starting Load Test
    - Concurrency: #{opts[:concurrency]}
    - Duration: #{opts[:duration_seconds]}s
    - Target RPS: #{opts[:target_rps]}
    """)

    ensure_started()

    result = sustained_load_test(opts)

    Logger.info("""

    Load Test Results
    =================
    Total Requests: #{result.total_requests}
    Successful: #{result.successful_requests}
    Failed: #{result.failed_requests}
    Actual RPS: #{Float.round(result.actual_rps, 2)}

    Latency (ms):
      Min: #{Float.round(result.latency_min_ms, 2)}
      Avg: #{Float.round(result.latency_avg_ms, 2)}
      P50: #{Float.round(result.latency_p50_ms, 2)}
      P95: #{Float.round(result.latency_p95_ms, 2)}
      P99: #{Float.round(result.latency_p99_ms, 2)}
      Max: #{Float.round(result.latency_max_ms, 2)}

    Error Rate: #{Float.round(result.error_rate * 100, 2)}%
    """)

    result
  end

  @doc """
  Tests sustained load at a constant rate.
  """
  @spec sustained_load_test(keyword()) :: map()
  def sustained_load_test(opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)

    concurrency = Map.get(opts, :concurrency)
    duration = Map.get(opts, :duration_seconds)
    target_rps = Map.get(opts, :target_rps)
    endpoints = Map.get(opts, :endpoints)

    deadline = System.monotonic_time(:second) + duration
    delay_us = if target_rps > 0, do: div(1_000_000 * concurrency, target_rps), else: 0

    parent = self()
    results_ref = make_ref()

    # Create result collector process
    collector = spawn_link(fn -> collect_results(parent, results_ref, concurrency) end)

    # Start worker processes
    workers =
      for id <- 1..concurrency do
        spawn_link(fn ->
          worker_loop(collector, id, endpoints, deadline, delay_us)
        end)
      end

    # Wait for completion
    receive do
      {:results, ^results_ref, all_results} ->
        analyze_results(all_results, duration)
    after
      (duration + 5) * 1000 ->
        # Timeout - kill workers and collect what we have
        Enum.each(workers, &Process.exit(&1, :shutdown))
        %{error: "Load test timed out"}
    end
  end

  @doc """
  Tests response to traffic spikes.
  """
  @spec spike_test(keyword()) :: map()
  def spike_test(opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)

    base_concurrency = Map.get(opts, :concurrency)
    spike_multiplier = Keyword.get(opts, :spike_multiplier, 5)
    spike_duration = Keyword.get(opts, :spike_duration, 5)

    Logger.info("Running spike test: #{base_concurrency} -> #{base_concurrency * spike_multiplier} concurrent")

    ensure_started()

    # Phase 1: Baseline
    Logger.info("Phase 1: Baseline (10s)")
    baseline = sustained_load_test(Keyword.merge(opts, duration_seconds: 10))

    # Phase 2: Spike
    Logger.info("Phase 2: Spike (#{spike_duration}s at #{spike_multiplier}x)")

    spike =
      sustained_load_test(
        Keyword.merge(opts,
          concurrency: base_concurrency * spike_multiplier,
          duration_seconds: spike_duration
        )
      )

    # Phase 3: Recovery
    Logger.info("Phase 3: Recovery (10s)")
    recovery = sustained_load_test(Keyword.merge(opts, duration_seconds: 10))

    %{
      baseline: baseline,
      spike: spike,
      recovery: recovery,
      spike_impact: %{
        rps_ratio: if(baseline.actual_rps > 0, do: spike.actual_rps / baseline.actual_rps, else: 0),
        latency_increase: spike.latency_p99_ms - baseline.latency_p99_ms,
        error_rate_increase: spike.error_rate - baseline.error_rate
      },
      recovery_metrics: %{
        recovered_to_baseline:
          recovery.latency_p99_ms <= baseline.latency_p99_ms * 1.1 and
            recovery.error_rate <= baseline.error_rate * 1.1
      }
    }
  end

  @doc """
  Tests ramp-up behavior (gradual load increase).
  """
  @spec ramp_test(keyword()) :: [map()]
  def ramp_test(opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)

    max_concurrency = Map.get(opts, :concurrency)
    step_duration = Keyword.get(opts, :step_duration, 5)
    steps = Keyword.get(opts, :steps, 5)

    Logger.info("Running ramp test: 0 -> #{max_concurrency} in #{steps} steps")

    ensure_started()

    for step <- 1..steps do
      concurrency = div(max_concurrency * step, steps)
      Logger.info("Step #{step}/#{steps}: #{concurrency} concurrent")

      result =
        sustained_load_test(
          Keyword.merge(opts, concurrency: concurrency, duration_seconds: step_duration)
        )

      Map.put(result, :step, step)
    end
  end

  @doc """
  Tests mixed workload with different endpoint patterns.
  """
  @spec mixed_workload_test(keyword()) :: map()
  def mixed_workload_test(opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)

    # Define workload distribution
    workload = [
      # 60% health checks (fast)
      {"/api/v1/health", :get, %{}, 60},
      # 25% endpoint listing (medium)
      {"/api/v1/endpoints", :get, %{}, 25},
      # 15% dispatch (slow)
      {"/api/v1/storage/supported_adapters", :get, %{}, 15}
    ]

    # Expand workload based on weights
    expanded_endpoints =
      Enum.flat_map(workload, fn {path, method, params, weight} ->
        List.duplicate({path, method, params}, weight)
      end)

    Logger.info("Running mixed workload test with #{length(workload)} endpoint types")

    sustained_load_test(Keyword.put(opts, :endpoints, expanded_endpoints))
  end

  # Private functions

  defp worker_loop(collector, worker_id, endpoints, deadline, delay_us) do
    if System.monotonic_time(:second) < deadline do
      # Pick random endpoint
      {path, method, params} = Enum.random(endpoints)

      # Execute request
      start_time = System.monotonic_time(:microsecond)
      result = execute_request(method, path, params)
      duration = System.monotonic_time(:microsecond) - start_time

      # Send result to collector
      send(collector, {:result, worker_id, path, result, duration})

      # Rate limiting delay
      if delay_us > 0 do
        :timer.sleep(div(delay_us, 1000))
      end

      worker_loop(collector, worker_id, endpoints, deadline, delay_us)
    else
      send(collector, {:worker_done, worker_id})
    end
  end

  defp collect_results(parent, ref, worker_count) do
    collect_loop(parent, ref, worker_count, 0, [])
  end

  defp collect_loop(parent, ref, total_workers, done_count, results) do
    receive do
      {:result, _worker_id, path, status, duration} ->
        result = {path, status, duration}
        collect_loop(parent, ref, total_workers, done_count, [result | results])

      {:worker_done, _worker_id} ->
        new_done = done_count + 1

        if new_done >= total_workers do
          send(parent, {:results, ref, results})
        else
          collect_loop(parent, ref, total_workers, new_done, results)
        end
    after
      30_000 ->
        # Timeout - send what we have
        send(parent, {:results, ref, results})
    end
  end

  defp execute_request(method, path, params) do
    try do
      conn = build_conn(method, path, params)
      result = PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))

      case result.status do
        status when status >= 200 and status < 300 -> :success
        status when status >= 400 and status < 500 -> :client_error
        status when status >= 500 -> :server_error
        _ -> :unknown
      end
    rescue
      e in [RuntimeError, ArgumentError, FunctionClauseError] ->
        Logger.debug("Load test request classification failed: #{inspect(e)}")
        :error
    catch
      _, _ -> :error
    end
  end

  defp analyze_results(results, duration_seconds) do
    total = length(results)

    if total == 0 do
      %{
        total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        actual_rps: 0.0,
        latency_min_ms: 0.0,
        latency_avg_ms: 0.0,
        latency_p50_ms: 0.0,
        latency_p95_ms: 0.0,
        latency_p99_ms: 0.0,
        latency_max_ms: 0.0,
        error_rate: 0.0
      }
    else
      successful = Enum.count(results, fn {_, status, _} -> status == :success end)
      failed = total - successful

      latencies =
        results
        |> Enum.map(fn {_, _, duration} -> duration / 1000 end)
        |> Enum.sort()

      %{
        total_requests: total,
        successful_requests: successful,
        failed_requests: failed,
        actual_rps: total / max(duration_seconds, 1),
        latency_min_ms: Enum.min(latencies),
        latency_avg_ms: Enum.sum(latencies) / total,
        latency_p50_ms: percentile(latencies, 0.50),
        latency_p95_ms: percentile(latencies, 0.95),
        latency_p99_ms: percentile(latencies, 0.99),
        latency_max_ms: Enum.max(latencies),
        error_rate: failed / total,
        by_endpoint:
          results
          |> Enum.group_by(fn {path, _, _} -> path end)
          |> Enum.map(fn {path, group} ->
            {path, length(group)}
          end)
          |> Map.new()
      }
    end
  end

  defp percentile(sorted_list, p) do
    count = length(sorted_list)
    index = trunc(count * p)
    Enum.at(sorted_list, min(index, count - 1), 0)
  end

  defp build_conn(method, path, params) do
    Test.conn(method, path, params)
    |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
  end

  defp ensure_started do
    Application.ensure_all_started(:prismatic_api)
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.debug("Failed to start prismatic_api: #{inspect(e)}")
      :ok
  end
end

# Allow running directly
if Mix.env() != :test do
  PrismaticApi.Benchmark.LoadTest.run()
end
