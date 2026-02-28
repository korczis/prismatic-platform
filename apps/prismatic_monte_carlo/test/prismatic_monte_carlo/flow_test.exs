defmodule PrismaticMonteCarlo.FlowTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo, as: MonteCarlo
  alias PrismaticMonteCarlo.Flow, as: MCFlow

  describe "simulate/3" do
    test "runs parallel simulation" do
      sim_fn = fn _i, params -> params.value * :rand.uniform() end

      {:ok, result} = MCFlow.simulate(sim_fn, %{value: 100}, iterations: 1000)

      assert result.iterations == 1000
      assert length(result.samples) == 1000
      assert result.statistics.mean > 0 and result.statistics.mean < 100
      assert result.execution_time_ms >= 0
    end

    test "respects stages parameter" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, result} = MCFlow.simulate(sim_fn, %{}, iterations: 500, stages: 2)

      assert result.metadata.stages == 2
      assert result.iterations == 500
    end

    test "handles large iterations" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, result} = MCFlow.simulate(sim_fn, %{}, iterations: 10_000, stages: 4)

      assert length(result.samples) == 10_000
      assert_in_delta result.statistics.mean, 0.5, 0.1
    end
  end

  describe "windowed_simulate/3" do
    test "creates windows with statistics" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, windows} =
        MCFlow.windowed_simulate(sim_fn, %{},
          iterations: 3000,
          window_size: 1000
        )

      assert length(windows) == 3
      assert Enum.all?(windows, &Map.has_key?(&1, :statistics))
      assert Enum.all?(windows, &(&1.sample_count == 1000))
    end

    test "windows are sorted" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, windows} =
        MCFlow.windowed_simulate(sim_fn, %{},
          iterations: 2000,
          window_size: 500
        )

      window_ids = Enum.map(windows, & &1.window)
      assert window_ids == Enum.sort(window_ids)
    end
  end

  describe "reduce_simulate/5" do
    test "custom reducer accumulates results" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      # Running sum reducer
      reducer = fn value, acc -> acc + value end

      {:ok, results} = MCFlow.reduce_simulate(sim_fn, %{}, reducer, 0, iterations: 1000)

      assert is_list(results)
      # Results are partitioned, sum them
      total = Enum.sum(results)
      assert total > 0
    end

    test "min/max reducer" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      # Use very large/small numbers as initial values for proper min/max
      reducer = fn value, {min_v, max_v} ->
        new_min = if min_v == :infinity, do: value, else: min(value, min_v)
        new_max = if max_v == :neg_infinity, do: value, else: max(value, max_v)
        {new_min, new_max}
      end

      {:ok, results} =
        MCFlow.reduce_simulate(
          sim_fn,
          %{},
          reducer,
          {:infinity, :neg_infinity},
          iterations: 1000
        )

      # Merge results from all partitions
      {min_v, max_v} =
        Enum.reduce(results, {:infinity, :neg_infinity}, fn
          {:infinity, :neg_infinity}, acc ->
            acc

          {pmin, pmax}, {amin, amax} ->
            {min_value(pmin, amin), max_value(pmax, amax)}
        end)

      # With 1000 uniform samples from 0-100, we should have good min/max coverage
      assert is_number(min_v) and min_v < 50
      assert is_number(max_v) and max_v > 50
    end
  end

  describe "sensitivity_analysis/5" do
    test "varies parameter and collects results" do
      sim_fn = fn _i, params -> params.multiplier * :rand.uniform() end

      {:ok, results} =
        MCFlow.sensitivity_analysis(
          sim_fn,
          %{multiplier: 1},
          :multiplier,
          [1, 5, 10],
          iterations: 500
        )

      assert length(results) == 3

      means = Enum.map(results, & &1.statistics.mean)
      # Higher multiplier = higher mean
      assert Enum.at(means, 2) > Enum.at(means, 0)
    end

    test "results are sorted by parameter value" do
      sim_fn = fn _i, params -> params.x end

      {:ok, results} =
        MCFlow.sensitivity_analysis(
          sim_fn,
          %{x: 0},
          :x,
          [5, 1, 3, 2, 4],
          iterations: 100
        )

      values = Enum.map(results, & &1.parameter_value)
      assert values == [1, 2, 3, 4, 5]
    end
  end

  describe "stream/3" do
    test "creates lazy stream" do
      sim_fn = fn i, _params -> i * 2 end

      stream = MCFlow.stream(sim_fn, %{})

      # Take first 10 items
      items = stream |> Enum.take(10)

      assert length(items) == 10
      assert Enum.all?(items, &Map.has_key?(&1, :iteration))
      assert Enum.all?(items, &Map.has_key?(&1, :value))
    end
  end

  # Helper functions for min/max with infinity handling
  defp min_value(:infinity, v), do: v
  defp min_value(v, :infinity), do: v
  defp min_value(a, b) when is_number(a) and is_number(b), do: min(a, b)

  defp max_value(:neg_infinity, v), do: v
  defp max_value(v, :neg_infinity), do: v
  defp max_value(a, b) when is_number(a) and is_number(b), do: max(a, b)

  # Property tests
  describe "properties" do
    property "flow simulation produces correct sample count" do
      check all(iterations <- integer(100..1000)) do
        sim_fn = fn _i, _params -> :rand.uniform() end
        {:ok, result} = MCFlow.simulate(sim_fn, %{}, iterations: iterations)
        assert length(result.samples) == iterations
      end
    end

    property "windowed simulation covers all iterations" do
      check all(
              iterations <- integer(100..2000),
              window_size <- integer(50..500)
            ) do
        sim_fn = fn _i, _params -> :rand.uniform() end

        {:ok, windows} =
          MCFlow.windowed_simulate(sim_fn, %{},
            iterations: iterations,
            window_size: window_size
          )

        total_samples = Enum.sum(Enum.map(windows, & &1.sample_count))
        assert total_samples == iterations
      end
    end

    property "sensitivity analysis preserves parameter order" do
      check all(
              values <-
                list_of(float(min: 0, max: 100), min_length: 2, max_length: 10)
                |> filter(&(length(&1) == length(Enum.uniq(&1))))
            ) do
        sim_fn = fn _i, params -> params.x end

        {:ok, results} =
          MCFlow.sensitivity_analysis(
            sim_fn,
            %{x: 0},
            :x,
            values,
            iterations: 10
          )

        result_values = Enum.map(results, & &1.parameter_value)
        assert result_values == Enum.sort(values)
      end
    end
  end
end
