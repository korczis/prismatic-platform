defmodule PrismaticApi.Load.ConcurrentRequestsTest do
  @moduledoc """
  Load tests for concurrent request handling.

  These tests verify that the API can handle concurrent load
  without degradation or errors.
  """

  use ExUnit.Case, async: false

  alias Plug.Test

  @moduletag :load_test
  @moduletag timeout: 120_000

  describe "concurrent GET requests" do
    @tag :load_test
    test "handles 100 concurrent health check requests" do
      results = run_concurrent_requests(100, :get, "/api/v1/health")

      assert results.total == 100
      assert results.successful >= 95, "Expected at least 95% success rate"
      assert results.avg_latency_ms < 100, "Expected average latency under 100ms"
    end

    @tag :load_test
    test "handles 100 concurrent endpoint list requests" do
      results = run_concurrent_requests(100, :get, "/api/v1/endpoints")

      assert results.total == 100
      assert results.successful >= 95
      assert results.avg_latency_ms < 200
    end

    @tag :load_test
    test "handles 50 concurrent dispatch requests" do
      results = run_concurrent_requests(50, :get, "/api/v1/storage/supported_adapters")

      assert results.total == 50
      assert results.successful >= 45
    end
  end

  describe "sustained concurrent load" do
    @tag :load_test
    @tag timeout: 30_000
    test "sustains 20 concurrent requests for 5 seconds" do
      concurrency = 20
      duration_ms = 5_000

      results = run_sustained_load(concurrency, duration_ms)

      assert results.total_requests > 100, "Expected at least 100 requests in 5 seconds"
      assert results.error_rate < 0.05, "Expected error rate under 5%"
      assert results.p99_latency_ms < 1000, "Expected p99 latency under 1 second"
    end
  end

  describe "burst handling" do
    @tag :load_test
    test "handles sudden burst of 200 requests" do
      results = run_concurrent_requests(200, :get, "/api/v1/health")

      # Should handle burst gracefully
      assert results.successful >= 180, "Expected at least 90% success during burst"
    end
  end

  describe "mixed endpoint load" do
    @tag :load_test
    test "handles mixed GET and health check requests" do
      endpoints = [
        {"/api/v1/health", :get},
        {"/api/v1/endpoints", :get},
        {"/api/v1/storage/supported_adapters", :get}
      ]

      results = run_mixed_load(50, endpoints)

      assert results.total == 50
      assert results.successful >= 45
    end
  end

  # Test helpers

  defp run_concurrent_requests(count, method, path) do
    parent = self()
    ref = make_ref()

    # Start all requests concurrently
    tasks =
      for i <- 1..count do
        Task.async(fn ->
          start = System.monotonic_time(:microsecond)

          result =
            try do
              conn = build_conn(method, path)
              response = PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
              {response.status, System.monotonic_time(:microsecond) - start}
            rescue
              _ -> {:error, System.monotonic_time(:microsecond) - start}
            end

          result
        end)
      end

    # Collect results with timeout
    results =
      tasks
      |> Task.yield_many(30_000)
      |> Enum.map(fn
        {_task, {:ok, result}} ->
          result

        {task, nil} ->
          Task.shutdown(task, :brutal_kill)
          {:timeout, 30_000_000}
      end)

    analyze_results(results)
  end

  defp run_sustained_load(concurrency, duration_ms) do
    deadline = System.monotonic_time(:millisecond) + duration_ms
    parent = self()
    ref = make_ref()

    # Start worker processes
    workers =
      for _ <- 1..concurrency do
        spawn_link(fn ->
          results = worker_loop(deadline, [])
          send(parent, {:worker_done, ref, results})
        end)
      end

    # Collect results
    all_results =
      for _ <- 1..concurrency, reduce: [] do
        acc ->
          receive do
            {:worker_done, ^ref, results} -> results ++ acc
          after
            duration_ms + 5_000 -> acc
          end
      end

    analyze_sustained_results(all_results)
  end

  defp worker_loop(deadline, acc) do
    if System.monotonic_time(:millisecond) < deadline do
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
      worker_loop(deadline, [{status, duration} | acc])
    else
      acc
    end
  end

  defp run_mixed_load(count, endpoints) do
    parent = self()
    ref = make_ref()

    tasks =
      for i <- 1..count do
        {path, method} = Enum.at(endpoints, rem(i - 1, length(endpoints)))

        Task.async(fn ->
          start = System.monotonic_time(:microsecond)

          result =
            try do
              conn = build_conn(method, path)
              response = PrismaticApi.Router.call(conn, PrismaticApi.Router.init([]))
              {response.status, System.monotonic_time(:microsecond) - start}
            rescue
              _ -> {:error, System.monotonic_time(:microsecond) - start}
            end

          result
        end)
      end

    results =
      tasks
      |> Task.yield_many(30_000)
      |> Enum.map(fn
        {_task, {:ok, result}} ->
          result

        {task, nil} ->
          Task.shutdown(task, :brutal_kill)
          {:timeout, 30_000_000}
      end)

    analyze_results(results)
  end

  defp build_conn(method, path) do
    Test.conn(method, path)
    |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
  end

  defp analyze_results(results) do
    total = length(results)

    {successful, latencies} =
      Enum.reduce(results, {0, []}, fn
        {status, latency}, {succ, lats}
        when is_integer(status) and status >= 200 and status < 300 ->
          {succ + 1, [latency | lats]}

        {_status, latency}, {succ, lats} ->
          {succ, [latency | lats]}
      end)

    avg_latency = if latencies == [], do: 0, else: Enum.sum(latencies) / length(latencies)

    %{
      total: total,
      successful: successful,
      failed: total - successful,
      avg_latency_ms: avg_latency / 1000,
      success_rate: successful / max(total, 1)
    }
  end

  defp analyze_sustained_results(results) do
    total = length(results)

    if total == 0 do
      %{
        total_requests: 0,
        error_rate: 0,
        p99_latency_ms: 0
      }
    else
      {successful, latencies} =
        Enum.reduce(results, {0, []}, fn
          {status, latency}, {succ, lats}
          when is_integer(status) and status >= 200 and status < 300 ->
            {succ + 1, [latency | lats]}

          {_status, latency}, {succ, lats} ->
            {succ, [latency | lats]}
        end)

      sorted_latencies = Enum.sort(latencies)
      p99_index = trunc(length(sorted_latencies) * 0.99)

      %{
        total_requests: total,
        successful: successful,
        error_rate: (total - successful) / total,
        p99_latency_ms: Enum.at(sorted_latencies, p99_index, 0) / 1000
      }
    end
  end
end
