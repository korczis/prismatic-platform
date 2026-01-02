defmodule PrismaticCore.MonteCarlo.Flow do
  @moduledoc """
  Flow-based parallel Monte Carlo simulations.

  Leverages Elixir Flow for massively parallel, partitioned simulations
  with automatic workload distribution across available cores.

  ## Usage

  ```elixir
  alias PrismaticCore.MonteCarlo.Flow, as: MCFlow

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

  alias PrismaticCore.MonteCarlo

  @doc """
  Runs parallel Monte Carlo simulation using Flow.

  ## Options
  - `:iterations` - Total iterations (default: 10_000)
  - `:stages` - Number of parallel stages (default: schedulers)
  - `:max_demand` - Max items per stage (default: 500)
  - `:window` - Window for reduce (default: :global)
  """
  @spec simulate((non_neg_integer(), map() -> number()), map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def simulate(simulation_fn, params \\ %{}, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 10_000)
    stages = Keyword.get(opts, :stages, System.schedulers_online())
    max_demand = Keyword.get(opts, :max_demand, 500)

    start_time = System.monotonic_time(:millisecond)

    samples =
      1..iterations
      |> Flow.from_enumerable(stages: stages, max_demand: max_demand)
      |> Flow.map(fn i -> simulation_fn.(i, params) end)
      |> Enum.to_list()

    end_time = System.monotonic_time(:millisecond)

    statistics = MonteCarlo.compute_statistics(samples)

    {:ok, %{
      samples: samples,
      statistics: statistics,
      iterations: iterations,
      execution_time_ms: end_time - start_time,
      metadata: %{stages: stages, max_demand: max_demand}
    }}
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
  @spec reduce_simulate((non_neg_integer(), map() -> number()), map(), function(), term(), keyword()) ::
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
  @spec sensitivity_analysis((non_neg_integer(), map() -> number()), map(), atom(), [number()], keyword()) ::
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

    iex> PrismaticCore.MonteCarlo.Flow.stream(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Flow.stream(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Flow.stream(arg_3, arg_3, arg_3)
    result
  """
  def stream(simulation_fn, params \\ %{}, opts \\ []) do
    stages = Keyword.get(opts, :stages, System.schedulers_online())
    max_demand = Keyword.get(opts, :max_demand, 500)

    Stream.iterate(1, &(&1 + 1))
    |> Flow.from_enumerable(stages: stages, max_demand: max_demand)
    |> Flow.map(fn i -> %{iteration: i, value: simulation_fn.(i, params)} end)
  end
end
