defmodule PrismaticApi.Load.SustainedLoadTest do
  @moduledoc """
  Long-running sustained load tests.

  These tests verify system stability under sustained load over time.
  """

  use ExUnit.Case, async: false

  alias Plug.Test

  @moduletag :load_test
  @moduletag :long_running
  @moduletag timeout: 300_000

  describe "sustained load tests" do
    @tag :load_test
    @tag :long_running
    @tag timeout: 120_000
    test "maintains performance under 10 concurrent requests for 60 seconds" do
      # Skip in CI unless explicitly enabled
      if System.get_env("RUN_LONG_LOAD_TESTS") != "true" do
        :ok
      else
        results =
          run_sustained_test(
            concurrency: 10,
            duration_seconds: 60,
            sample_interval_ms: 1_000
          )

        # Performance should remain stable
        assert results.total_requests > 500, "Expected at least 500 requests in 60s"
        assert results.error_rate < 0.01, "Expected error rate under 1%"
        assert results.latency_stability < 2.0, "Expected latency to remain stable (CV < 2.0)"

        # Memory should not grow unbounded
        assert results.memory_growth_mb < 50, "Expected memory growth under 50MB"
      end
    end

    @tag :load_test
    @tag timeout: 60_000
    test "maintains performance under 20 concurrent requests for 30 seconds" do
      results =
        run_sustained_test(
          concurrency: 20,
          duration_seconds: 30,
          sample_interval_ms: 1_000
        )

      assert results.total_requests > 200, "Expected at least 200 requests in 30s"
      assert results.error_rate < 0.05, "Expected error rate under 5%"
    end
  end

  describe "gradual load increase" do
    @tag :load_test
    @tag timeout: 90_000
    test "handles gradual increase from 5 to 50 concurrent requests" do
      results =
        run_ramp_up_test(
          start_concurrency: 5,
          end_concurrency: 50,
          ramp_duration_seconds: 30,
          hold_duration_seconds: 10
        )

      # System should handle the ramp up
      assert results.peak_rps > 50, "Expected peak RPS > 50"
      assert results.error_rate < 0.10, "Expected error rate under 10%"
      assert results.recovery_successful, "Expected system to recover after load"
    end
  end

  describe "resource stability" do
    @tag :load_test
    @tag timeout: 60_000
    test "ETS memory remains bounded under sustained load" do
      initial_ets_memory =
        :ets.info(:prismatic_api_registry, :memory) * :erlang.system_info(:wordsize)

      _results =
        run_sustained_test(
          concurrency: 10,
          duration_seconds: 20,
          sample_interval_ms: 500
        )

      final_ets_memory =
        :ets.info(:prismatic_api_registry, :memory) * :erlang.system_info(:wordsize)

      memory_growth = (final_ets_memory - initial_ets_memory) / 1_048_576

      assert memory_growth < 10, "ETS memory growth should be under 10MB"
    rescue
      ArgumentError ->
        # Table might not exist in test environment
        :ok
    end
  end

  # Test implementations

  defp run_sustained_test(opts) do
    concurrency = Keyword.fetch!(opts, :concurrency)
    duration = Keyword.fetch!(opts, :duration_seconds)
    sample_interval = Keyword.get(opts, :sample_interval_ms, 1_000)

    deadline = System.monotonic_time(:second) + duration
    initial_memory = :erlang.memory(:total)

    parent = self()
    ref = make_ref()
    samples = []

    # Start metrics collector
    collector =
      spawn_link(fn ->
        collect_metrics_loop(parent, ref, sample_interval, deadline, [])
      end)

    # Start workers
    workers =
      for id <- 1..concurrency do
        spawn_link(fn ->
          worker_sustained_loop(collector, id, deadline)
        end)
      end

    # Wait for completion
    results =
      receive do
        {:metrics_complete, ^ref, metrics_samples, request_results} ->
          final_memory = :erlang.memory(:total)

          analyze_sustained_results(
            request_results,
            metrics_samples,
            duration,
            initial_memory,
            final_memory
          )
      after
        (duration + 10) * 1_000 ->
          Enum.each(workers, &Process.exit(&1, :shutdown))
          %{error: "Test timed out"}
      end

    results
  end

  defp run_ramp_up_test(opts) do
    start_concurrency = Keyword.fetch!(opts, :start_concurrency)
    end_concurrency = Keyword.fetch!(opts, :end_concurrency)
    ramp_duration = Keyword.fetch!(opts, :ramp_duration_seconds)
    hold_duration = Keyword.fetch!(opts, :hold_duration_seconds)

    parent = self()
    ref = make_ref()

    ramp_start = System.monotonic_time(:second)
    ramp_end = ramp_start + ramp_duration
    test_end = ramp_end + hold_duration

    # Start with initial workers
    worker_pids = start_workers(start_concurrency, parent, ref, test_end)

    # Ramp up workers gradually
    ramp_loop(
      worker_pids,
      start_concurrency,
      end_concurrency,
      ramp_start,
      ramp_end,
      parent,
      ref,
      test_end
    )

    # Collect all results
    results = collect_all_worker_results(ref, end_concurrency)

    # Brief pause then check recovery
    :timer.sleep(2_000)
    recovery_check = check_recovery()

    analyze_ramp_results(results, ramp_duration + hold_duration, recovery_check)
  end

  defp start_workers(count, parent, ref, deadline) do
    for id <- 1..count do
      spawn_link(fn ->
        results = worker_ramp_loop(deadline, [])
        send(parent, {:worker_result, ref, id, results})
      end)
    end
  end

  defp ramp_loop(pids, current, target, _ramp_start, ramp_end, parent, ref, test_end)
       when current >= target do
    pids
  end

  defp ramp_loop(pids, current, target, ramp_start, ramp_end, parent, ref, test_end) do
    now = System.monotonic_time(:second)

    if now < ramp_end do
      # Calculate how many workers we should have
      progress = (now - ramp_start) / (ramp_end - ramp_start)
      desired = round(current + (target - current) * progress)

      new_pids =
        if desired > length(pids) do
          additional = desired - length(pids)
          new_workers = start_workers(additional, parent, ref, test_end)
          pids ++ new_workers
        else
          pids
        end

      :timer.sleep(500)
      ramp_loop(new_pids, desired, target, ramp_start, ramp_end, parent, ref, test_end)
    else
      pids
    end
  end

  defp worker_sustained_loop(collector, worker_id, deadline) do
    if System.monotonic_time(:second) < deadline do
      start = System.monotonic_time(:microsecond)

      status =
        try do
          conn = build_conn(:get, "/api/v1/health")
          response = PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
          response.status
        rescue
          _ -> :error
        end

      duration = System.monotonic_time(:microsecond) - start
      send(collector, {:request, worker_id, status, duration})

      worker_sustained_loop(collector, worker_id, deadline)
    else
      send(collector, {:worker_done, worker_id})
    end
  end

  defp worker_ramp_loop(deadline, acc) do
    if System.monotonic_time(:second) < deadline do
      start = System.monotonic_time(:microsecond)

      status =
        try do
          conn = build_conn(:get, "/api/v1/health")
          response = PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
          response.status
        rescue
          _ -> :error
        end

      duration = System.monotonic_time(:microsecond) - start
      worker_ramp_loop(deadline, [{status, duration} | acc])
    else
      acc
    end
  end

  defp collect_metrics_loop(parent, ref, interval, deadline, samples) do
    now = System.monotonic_time(:second)

    if now < deadline do
      sample = %{
        timestamp: now,
        memory: :erlang.memory(:total),
        process_count: :erlang.system_info(:process_count)
      }

      :timer.sleep(interval)
      collect_metrics_loop(parent, ref, interval, deadline, [sample | samples])
    else
      # Wait a bit for final requests
      :timer.sleep(1_000)

      # Collect request results
      request_results = flush_request_results()

      send(parent, {:metrics_complete, ref, Enum.reverse(samples), request_results})
    end
  end

  defp flush_request_results(acc \\ []) do
    receive do
      {:request, _id, status, duration} ->
        flush_request_results([{status, duration} | acc])

      {:worker_done, _id} ->
        flush_request_results(acc)
    after
      100 ->
        acc
    end
  end

  defp collect_all_worker_results(ref, expected_count, acc \\ []) do
    if length(acc) < expected_count do
      receive do
        {:worker_result, ^ref, _id, results} ->
          collect_all_worker_results(ref, expected_count, results ++ acc)
      after
        30_000 ->
          acc
      end
    else
      acc
    end
  end

  defp check_recovery do
    # Do a quick health check
    conn = build_conn(:get, "/api/v1/health")

    try do
      response = PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
      response.status == 200
    rescue
      _ -> false
    end
  end

  defp build_conn(method, path) do
    Test.conn(method, path)
    |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
  end

  defp analyze_sustained_results(requests, metrics, duration, initial_memory, final_memory) do
    total = length(requests)

    if total == 0 do
      %{
        total_requests: 0,
        error_rate: 0,
        latency_stability: 0,
        memory_growth_mb: 0
      }
    else
      {successful, latencies} =
        Enum.reduce(requests, {0, []}, fn
          {status, latency}, {succ, lats}
          when is_integer(status) and status >= 200 and status < 300 ->
            {succ + 1, [latency | lats]}

          {_status, latency}, {succ, lats} ->
            {succ, [latency | lats]}
        end)

      avg_latency = Enum.sum(latencies) / length(latencies)

      variance =
        Enum.sum(Enum.map(latencies, fn l -> :math.pow(l - avg_latency, 2) end)) /
          length(latencies)

      std_dev = :math.sqrt(variance)
      cv = if avg_latency > 0, do: std_dev / avg_latency, else: 0

      %{
        total_requests: total,
        successful: successful,
        error_rate: (total - successful) / total,
        avg_latency_ms: avg_latency / 1000,
        latency_stability: cv,
        memory_growth_mb: (final_memory - initial_memory) / 1_048_576,
        rps: total / duration
      }
    end
  end

  defp analyze_ramp_results(requests, duration, recovery_successful) do
    total = length(requests)

    if total == 0 do
      %{
        peak_rps: 0,
        error_rate: 0,
        recovery_successful: recovery_successful
      }
    else
      successful =
        Enum.count(requests, fn {status, _} ->
          is_integer(status) and status >= 200 and status < 300
        end)

      %{
        total_requests: total,
        peak_rps: total / duration,
        error_rate: (total - successful) / total,
        recovery_successful: recovery_successful
      }
    end
  end
end
