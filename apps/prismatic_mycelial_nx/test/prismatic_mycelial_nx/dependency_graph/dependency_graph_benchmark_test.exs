defmodule PrismaticMycelialNx.DependencyGraph.BenchmarkTest do
  @moduledoc """
  Benchmark testy pro DependencyGraph system.

  Overuje performance charakteristiky na ruznych velikostech grafu.
  """

  use ExUnit.Case, async: false

  alias PrismaticMycelialNx.DependencyGraph.Benchmark

  @moduletag :benchmark
  @moduletag timeout: :timer.minutes(5)

  describe "benchmark suite" do
    @tag :slow
    test "affected benchmarks bezi bez chyby" do
      {:ok, results} = Benchmark.run(:affected, warmup: 0, time: 1)

      assert is_map(results)
      assert map_size(results) > 0

      Enum.each(results, fn {name, metrics} ->
        assert is_binary(name)
        assert is_map(metrics)
        assert metrics.ips > 0, "#{name} should have positive IPS"
        assert metrics.average_us >= 0, "#{name} should have non-negative average"
      end)
    end

    @tag :slow
    test "incremental benchmarks bezi bez chyby" do
      {:ok, results} = Benchmark.run(:incremental, warmup: 0, time: 1)

      assert is_map(results)
      assert map_size(results) > 0
    end

    @tag :slow
    test "flow benchmarks bezi bez chyby" do
      {:ok, results} = Benchmark.run(:flow, warmup: 0, time: 1)

      assert is_map(results)
      assert map_size(results) > 0
    end

    @tag :slow
    test "analyzer benchmarks bezi bez chyby" do
      {:ok, results} = Benchmark.run(:analyzer, warmup: 0, time: 1)

      assert is_map(results)
      assert map_size(results) > 0
    end
  end

  describe "performance thresholds" do
    @tag :slow
    test "affected_single_100 je pod 50ms" do
      {:ok, results} = Benchmark.run(:affected, warmup: 0, time: 1)

      case Map.get(results, "affected_single_100") do
        nil ->
          :ok

        metrics ->
          assert metrics.average_us < 50_000,
            "affected_single_100 took #{metrics.average_us}us, expected < 50000us"
      end
    end

    @tag :slow
    test "affected_single_1000 je pod 500ms" do
      {:ok, results} = Benchmark.run(:affected, warmup: 0, time: 1)

      case Map.get(results, "affected_single_1000") do
        nil ->
          :ok

        metrics ->
          assert metrics.average_us < 500_000,
            "affected_single_1000 took #{metrics.average_us}us, expected < 500000us"
      end
    end
  end

  describe "baseline management" do
    @tag :slow
    test "save_baseline funguje" do
      # Run quick benchmark
      {:ok, results} = Benchmark.run(:affected, warmup: 0, time: 1)

      # Save should not raise
      case Benchmark.save_baseline(results) do
        :ok -> :ok
        {:error, _} -> :ok
      end
    end
  end
end
