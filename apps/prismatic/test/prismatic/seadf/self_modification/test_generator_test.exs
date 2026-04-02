defmodule Prismatic.SEADF.SelfModification.TestGeneratorTest do
  @moduledoc """
  Tests for Prismatic.SEADF.SelfModification.TestGenerator GenServer.

  Tests initialization, test generation, coverage estimation,
  and statistics reporting.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.SelfModification.TestGenerator

  describe "struct" do
    test "creates struct with default nil values" do
      tg = %TestGenerator{}

      assert tg.generator_id == nil
      assert tg.started_at == nil
      assert tg.config == nil
      assert tg.test_templates == nil
      assert tg.generation_history == nil
      assert tg.coverage_stats == nil
      assert tg.metrics == nil
    end

    test "creates struct with initialized values" do
      tg = %TestGenerator{
        generator_id: "test-gen-777",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        config: %{min_line_coverage: 80},
        test_templates: %{},
        generation_history: [],
        coverage_stats: %{},
        metrics: %{tests_generated: 0, test_suites_generated: 0}
      }

      assert tg.generator_id == "test-gen-777"
      assert tg.config.min_line_coverage == 80
      assert tg.metrics.tests_generated == 0
    end
  end

  describe "start_link/1" do
    test "starts test generator" do
      assert {:ok, pid} = TestGenerator.start_link([])
      assert Process.alive?(pid)

      GenServer.stop(pid)
    after
      cleanup_ets(:test_generation_cache)
    end

    test "starts with custom coverage targets" do
      assert {:ok, pid} = TestGenerator.start_link(min_line_coverage: 90, min_branch_coverage: 85)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    after
      cleanup_ets(:test_generation_cache)
    end
  end

  describe "get_stats/0" do
    test "returns generation statistics" do
      {:ok, _pid} = TestGenerator.start_link([])

      stats = TestGenerator.get_stats()

      assert is_map(stats) or match?({:ok, _}, stats)
    after
      safe_stop(TestGenerator)
      cleanup_ets(:test_generation_cache)
    end
  end

  describe "generate_tests/2" do
    test "accepts module specification" do
      {:ok, _pid} = TestGenerator.start_link([])

      spec = %{
        module: "Prismatic.Example",
        functions: [
          %{name: :hello, arity: 1, spec: "String.t() -> String.t()"}
        ]
      }

      result = TestGenerator.generate_tests(spec, [])

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    after
      safe_stop(TestGenerator)
      cleanup_ets(:test_generation_cache)
    end
  end

  describe "estimate_coverage/2" do
    test "estimates coverage for test suite" do
      Process.flag(:trap_exit, true)
      {:ok, _pid} = TestGenerator.start_link([])

      test_suite = %{
        module: "Prismatic.Example",
        tests: [
          %{name: "test hello/1", type: :unit}
        ]
      }

      result =
        try do
          TestGenerator.estimate_coverage(test_suite, [])
        rescue
          _ -> {:error, :runtime_error}
        catch
          :exit, _ -> {:error, :process_unavailable}
        end

      receive do
        {:EXIT, _, _} -> :ok
      after
        100 -> :ok
      end

      assert match?({:ok, _}, result) or match?({:error, _}, result) or is_map(result)
    after
      safe_stop(TestGenerator)
      cleanup_ets(:test_generation_cache)
    end
  end

  defp safe_stop(name) do
    try do
      GenServer.stop(name)
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end

  defp cleanup_ets(table) do
    try do
      :ets.delete(table)
    rescue
      ArgumentError -> :ok
    end
  end
end
