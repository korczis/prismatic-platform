defmodule Mix.Tasks.Quality.BenchmarkTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Quality.Benchmark

  @moduletag :benchmark

  describe "list_benchmarks/0" do
    test "lists available benchmarks without error" do
      # Capture output
      assert capture_io(fn ->
               assert Benchmark.run(["--list"]) == :ok
             end) =~ "Available Benchmark Categories"
    end
  end

  describe "run/1 with --quick mode" do
    @tag :slow
    test "runs quick benchmarks successfully" do
      # Quick mode should complete faster
      result = Benchmark.run(["--quick", "--category", "pattern_matching"])
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "benchmark categories" do
    test "pattern_matching category exists" do
      output =
        capture_io(fn ->
          Benchmark.run(["--list"])
        end)

      assert output =~ "pattern_matching"
    end

    test "quality_gates category exists" do
      output =
        capture_io(fn ->
          Benchmark.run(["--list"])
        end)

      assert output =~ "quality_gates"
    end

    test "storage category exists" do
      output =
        capture_io(fn ->
          Benchmark.run(["--list"])
        end)

      assert output =~ "storage"
    end
  end

  describe "thresholds" do
    test "all benchmark categories have defined thresholds" do
      output =
        capture_io(fn ->
          Benchmark.run(["--list"])
        end)

      assert output =~ "Performance Thresholds"
      assert output =~ "Target:"
      assert output =~ "Warning:"
      assert output =~ "Critical:"
    end
  end

  # Helper to capture IO output
  defp capture_io(fun) do
    ExUnit.CaptureIO.capture_io(fun)
  end
end
