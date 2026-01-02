defmodule PrismaticMonteCarlo.Flow do
  @moduledoc """
  Flow-based parallel Monte Carlo simulations.

  Leverages Elixir Flow for massively parallel, partitioned simulations
  with automatic workload distribution across available cores.

  ## Usage

  ```elixir
  alias PrismaticMonteCarlo.Flow, as: MCFlow

  # Parallel simulation with Flow
  {:ok, result} = MCFlow.simulate(
    &my_simulation/2,
    %{volatility: 0.2},
    iterations: 100_000,
    stages: System.schedulers_online(),
    max_demand: 1000
  )

  result.statistics.mean
  ```
  """

  alias PrismaticMonteCarlo, as: MonteCarlo

  @doc """
  Runs parallel Monte Carlo simulation using Flow.

  ## Options
  - `:iterations` - Total iterations (default: 10_000)
  - `:stages` - Number of parallel stages (default: schedulers)
  - `:max_demand` - Max items per stage (default: 1000)
  - `:window` - Window for reduce (default: :global)
  - `:optimize_memory` - Use streaming statistics instead of collecting samples (default: false)
  """
  @spec simulate((non_neg_integer(), map() -> number()), map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def simulate(simulation_fn, params \\ %{}, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 10_000)
    stages = Keyword.get(opts, :stages, System.schedulers_online())
    max_demand = Keyword.get(opts, :max_demand, 1000)
    optimize_memory = Keyword.get(opts, :optimize_memory, false)

    start_time = System.monotonic_time(:millisecond)

    result =
      if optimize_memory do
        # Memory-optimized path: streaming statistics without collecting all samples
        stats =
          1..iterations
          |> Flow.from_enumerable(stages: stages, max_demand: max_demand)
          |> Flow.map(fn i -> simulation_fn.(i, params) end)
          |> Flow.reduce(fn -> init_streaming_stats() end, &update_streaming_stats(&2, &1))
          |> Flow.emit(:state)
          |> Enum.reduce(init_streaming_stats(), &merge_streaming_stats/2)
          |> finalize_streaming_stats(iterations)

        end_time = System.monotonic_time(:millisecond)

        %{
          statistics: stats,
          iterations: iterations,
          execution_time_ms: end_time - start_time,
          metadata: %{stages: stages, max_demand: max_demand, memory_optimized: true}
        }
      else
        # Standard path: collect all samples
        samples =
          1..iterations
          |> Flow.from_enumerable(stages: stages, max_demand: max_demand)
          |> Flow.map(fn i -> simulation_fn.(i, params) end)
          |> Enum.to_list()

        end_time = System.monotonic_time(:millisecond)

        statistics = MonteCarlo.compute_statistics(samples)

        %{
          samples: samples,
          statistics: statistics,
          iterations: iterations,
          execution_time_ms: end_time - start_time,
          metadata: %{stages: stages, max_demand: max_demand, memory_optimized: false}
        }
      end

    {:ok, result}
  rescue
    e -> {:error, {:flow_simulation_failed, Exception.message(e)}}
  end

  @doc """
  Runs windowed simulation with periodic statistics.
  """
  @spec windowed_simulate((non_neg_integer(), map() -> number()), map(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  def windowed_simulate(simulation_fn, params \\ %{}, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 10_000)
    window_size = Keyword.get(opts, :window_size, 1000)
    stages = Keyword.get(opts, :stages, System.schedulers_online())

    windows =
      1..iterations
      |> Flow.from_enumerable(stages: stages)
      |> Flow.map(fn i -> {div(i - 1, window_size), simulation_fn.(i, params)} end)
      |> Flow.partition(key: {:elem, 0})
      |> Flow.reduce(fn -> %{} end, fn {window, value}, acc ->
        Map.update(acc, window, [value], &[value | &1])
      end)
      |> Flow.emit(:state)
      |> Enum.to_list()
      |> Enum.flat_map(fn map ->
        Enum.map(map, fn {window_id, samples} ->
          %{
            window: window_id,
            statistics: MonteCarlo.compute_statistics(samples),
            sample_count: length(samples)
          }
        end)
      end)
      |> Enum.sort_by(& &1.window)

    {:ok, windows}
  rescue
    e -> {:error, {:windowed_simulation_failed, Exception.message(e)}}
  end

  @doc """
  Runs simulation with custom reducer for streaming aggregation.
  """
  @spec reduce_simulate(
          (non_neg_integer(), map() -> number()),
          map(),
          function(),
          term(),
          keyword()
        ) ::
          {:ok, term()} | {:error, term()}
  def reduce_simulate(simulation_fn, params, reducer, initial, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 10_000)
    stages = Keyword.get(opts, :stages, System.schedulers_online())

    result =
      1..iterations
      |> Flow.from_enumerable(stages: stages)
      |> Flow.map(fn i -> simulation_fn.(i, params) end)
      |> Flow.reduce(fn -> initial end, reducer)
      |> Flow.emit(:state)
      |> Enum.to_list()

    {:ok, result}
  rescue
    e -> {:error, {:reduce_simulation_failed, Exception.message(e)}}
  end

  @doc """
  Performs sensitivity analysis using Flow parallelization.
  """
  @spec sensitivity_analysis(
          (non_neg_integer(), map() -> number()),
          map(),
          atom(),
          [number()],
          keyword()
        ) ::
          {:ok, [map()]} | {:error, term()}
  def sensitivity_analysis(simulation_fn, base_params, param_key, values, opts \\ []) do
    iterations_per_value = Keyword.get(opts, :iterations, 5000)
    stages = Keyword.get(opts, :stages, System.schedulers_online())

    results =
      values
      |> Flow.from_enumerable(stages: min(stages, length(values)))
      |> Flow.map(fn value ->
        params = Map.put(base_params, param_key, value)
        {:ok, result} = simulate(simulation_fn, params, iterations: iterations_per_value)
        %{parameter_value: value, statistics: result.statistics}
      end)
      |> Enum.to_list()
      |> Enum.sort_by(& &1.parameter_value)

    {:ok, results}
  rescue
    e -> {:error, {:sensitivity_analysis_failed, Exception.message(e)}}
  end

  @doc """
  Creates a lazy Flow stream for on-demand sampling.
  """
  @spec stream((non_neg_integer(), map() -> number()), map(), keyword()) :: Flow.t()
  @doc """
  Executes stream.

    iex> PrismaticMonteCarlo.Flow.stream(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Flow.stream(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Flow.stream(arg_3, arg_3, arg_3)
    result
  """
  def stream(simulation_fn, params \\ %{}, opts \\ []) do
    stages = Keyword.get(opts, :stages, System.schedulers_online())
    max_demand = Keyword.get(opts, :max_demand, 1000)

    Stream.iterate(1, &(&1 + 1))
    |> Flow.from_enumerable(stages: stages, max_demand: max_demand)
    |> Flow.map(fn i -> %{iteration: i, value: simulation_fn.(i, params)} end)
  end

  # ===========================================================================
  # Private - Streaming Statistics (Memory-Optimized)
  # ===========================================================================

  # Welford's online algorithm for mean and variance computation
  # Allows single-pass statistics without storing all samples
  defp init_streaming_stats do
    %{
      count: 0,
      mean: 0.0,
      m2: 0.0,
      # M3 for skewness
      m3: 0.0,
      # M4 for kurtosis
      m4: 0.0,
      min: :infinity,
      max: :neg_infinity,
      # For percentile approximation
      values_sample: []
    }
  end

  defp update_streaming_stats(stats, value) do
    n = stats.count + 1
    delta = value - stats.mean
    delta_n = delta / n
    delta_n2 = delta_n * delta_n
    term = delta * delta_n * stats.count

    new_mean = stats.mean + delta_n

    new_m4 =
      stats.m4 + term * delta_n2 * (n * n - 3 * n + 3) + 6 * delta_n2 * stats.m2 -
        4 * delta_n * stats.m3

    new_m3 = stats.m3 + term * delta_n * (n - 2) - 3 * delta_n * stats.m2
    new_m2 = stats.m2 + term

    # Keep sample for percentile estimation (reservoir sampling for large datasets)
    new_values_sample =
      if n <= 1000 do
        [value | stats.values_sample]
      else
        # Reservoir sampling: randomly replace with decreasing probability
        if :rand.uniform() < 1000 / n do
          [value | Enum.take(stats.values_sample, 999)]
        else
          stats.values_sample
        end
      end

    %{
      count: n,
      mean: new_mean,
      m2: new_m2,
      m3: new_m3,
      m4: new_m4,
      min: min(stats.min, value),
      max: max(stats.max, value),
      values_sample: new_values_sample
    }
  end

  defp merge_streaming_stats(stats1, stats2) do
    cond do
      stats1.count == 0 ->
        stats2

      stats2.count == 0 ->
        stats1

      true ->
        n_a = stats1.count
        n_b = stats2.count
        n = n_a + n_b

        delta = stats2.mean - stats1.mean
        delta2 = delta * delta
        delta3 = delta * delta2
        delta4 = delta2 * delta2

        new_mean = (n_a * stats1.mean + n_b * stats2.mean) / n
        new_m2 = stats1.m2 + stats2.m2 + delta2 * n_a * n_b / n

        new_m3 =
          stats1.m3 + stats2.m3 + delta3 * n_a * n_b * (n_a - n_b) / (n * n) +
            3 * delta * (n_a * stats2.m2 - n_b * stats1.m2) / n

        new_m4 =
          stats1.m4 + stats2.m4 +
            delta4 * n_a * n_b * (n_a * n_a - n_a * n_b + n_b * n_b) / (n * n * n) +
            6 * delta2 * (n_a * n_a * stats2.m2 + n_b * n_b * stats1.m2) / (n * n) +
            4 * delta * (n_a * stats2.m3 - n_b * stats1.m3) / n

        %{
          count: n,
          mean: new_mean,
          m2: new_m2,
          m3: new_m3,
          m4: new_m4,
          min: min(stats1.min, stats2.min),
          max: max(stats1.max, stats2.max),
          values_sample: Enum.take(stats1.values_sample ++ stats2.values_sample, 1000)
        }
    end
  end

  defp finalize_streaming_stats(stats, _total_iterations) do
    if stats.count < 2 do
      %{
        mean: stats.mean,
        variance: 0.0,
        std_dev: 0.0,
        min: stats.min,
        max: stats.max,
        count: stats.count,
        skewness: 0.0,
        kurtosis: 0.0
      }
    else
      variance = stats.m2 / (stats.count - 1)
      std_dev = :math.sqrt(variance)

      skewness =
        if std_dev > 0,
          do: :math.sqrt(stats.count) * stats.m3 / :math.pow(stats.m2, 1.5),
          else: 0.0

      kurtosis =
        if variance > 0, do: stats.count * stats.m4 / (stats.m2 * stats.m2) - 3.0, else: 0.0

      # Approximate percentiles from sample
      sorted_sample = Enum.sort(stats.values_sample)
      median = percentile_from_sample(sorted_sample, 0.5)
      p5 = percentile_from_sample(sorted_sample, 0.05)
      p25 = percentile_from_sample(sorted_sample, 0.25)
      p75 = percentile_from_sample(sorted_sample, 0.75)
      p95 = percentile_from_sample(sorted_sample, 0.95)

      %{
        mean: stats.mean,
        variance: variance,
        std_dev: std_dev,
        min: stats.min,
        max: stats.max,
        median: median,
        percentile_5: p5,
        percentile_25: p25,
        percentile_75: p75,
        percentile_95: p95,
        count: stats.count,
        skewness: skewness,
        kurtosis: kurtosis
      }
    end
  end

  defp percentile_from_sample([], _p), do: 0.0

  defp percentile_from_sample(sorted_sample, p) do
    n = length(sorted_sample)

    if n == 0 do
      0.0
    else
      idx = max(0, min(n - 1, floor(p * (n - 1))))
      Enum.at(sorted_sample, idx, 0.0)
    end
  end
end
