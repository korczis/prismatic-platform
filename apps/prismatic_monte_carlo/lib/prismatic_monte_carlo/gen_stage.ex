defmodule PrismaticMonteCarlo.GenStage do
  @moduledoc """
  GenStage-based Monte Carlo simulation with backpressure support.

  Provides Producer, ProducerConsumer, and Consumer stages for building
  composable, backpressure-aware simulation pipelines.

  ## Usage

  ```elixir
  alias PrismaticMonteCarlo.GenStage, as: MCStage

  # Start pipeline
  {:ok, producer} = MCStage.Producer.start_link(
    simulation_fn: &my_sim/2,
    params: %{vol: 0.2},
    batch_size: 100
  )

  {:ok, consumer} = MCStage.Consumer.start_link(
    subscribe_to: [{producer, max_demand: 500}]
  )

  # Get results
  MCStage.Consumer.get_results(consumer)
  ```
  """

  defmodule Producer do
    @moduledoc "GenStage producer for Monte Carlo samples."
    use GenStage

    defstruct [:simulation_fn, :params, :batch_size, :iteration, :max_iterations, :seed]

    @spec start_link(keyword()) :: GenServer.on_start()
    @doc """
    Starts link given opts.

    iex> Consumer.start_link([])
    result

    iex> Consumer.start_link([])
    result

    iex> Consumer.start_link([])
    result
    """
    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts, name: Keyword.get(opts, :name))
    end

    @impl true
    @spec init(list()) :: {:ok, term()} | {:error, term()}
    @doc """
    Initializes  given opts.

    iex> Consumer.init([])
    result

    iex> Consumer.init([])
    result

    iex> Consumer.init([])
    result
    """
    def init(opts) do
      state = %__MODULE__{
        simulation_fn: Keyword.fetch!(opts, :simulation_fn),
        params: Keyword.get(opts, :params, %{}),
        batch_size: Keyword.get(opts, :batch_size, 100),
        iteration: 0,
        max_iterations: Keyword.get(opts, :max_iterations, :infinity),
        seed: Keyword.get(opts, :seed)
      }

      if state.seed, do: :rand.seed(:exsplus, {state.seed, state.seed, state.seed})

      {:producer, state}
    end

    @impl true
    @spec handle_demand(term(), map() | term()) :: term()
    @doc """
    Handles demand given demand and given state.

    iex> Consumer.handle_demand(arg_1, %{})
    result

    iex> Consumer.handle_demand(arg_2, %{})
    result

    iex> Consumer.handle_demand(arg_3, %{})
    result
    """
    def handle_demand(demand, state) when demand > 0 do
      samples_to_generate = min(demand, state.batch_size)

      {samples, new_iteration} =
        generate_samples(
          state.simulation_fn,
          state.params,
          state.iteration,
          samples_to_generate,
          state.max_iterations
        )

      {:noreply, samples, %{state | iteration: new_iteration}}
    end

    defp generate_samples(_fn, _params, iteration, _count, max) when iteration >= max,
      do: {[], iteration}

    defp generate_samples(simulation_fn, params, iteration, count, max) do
      actual_count = if max == :infinity, do: count, else: min(count, max - iteration)

      samples =
        for i <- 1..actual_count do
          %{
            iteration: iteration + i,
            value: simulation_fn.(iteration + i, params),
            timestamp: System.monotonic_time(:microsecond)
          }
        end

      {samples, iteration + actual_count}
    end
  end

  defmodule ProducerConsumer do
    @moduledoc "GenStage producer-consumer for Monte Carlo transformations."
    use GenStage

    defstruct [:transform_fn, :state]

    @spec start_link(keyword()) :: GenServer.on_start()
    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts, name: Keyword.get(opts, :name))
    end

    @impl true
    def init(opts) do
      state = %__MODULE__{
        transform_fn: Keyword.get(opts, :transform_fn, & &1),
        state: Keyword.get(opts, :initial_state, %{})
      }

      subscribe_to = Keyword.get(opts, :subscribe_to, [])
      {:producer_consumer, state, subscribe_to: subscribe_to}
    end

    @impl true
    @spec handle_events(list(), term(), map() | term()) :: {:noreply, Phoenix.LiveView.Socket.t()}
    @doc """
    Handles events given events and given  from and given state.

    iex> Consumer.handle_events(arg_1, arg_1, %{})
    result

    iex> Consumer.handle_events(arg_2, arg_2, %{})
    result

    iex> Consumer.handle_events(arg_3, arg_3, %{})
    result
    """
    def handle_events(events, _from, state) do
      transformed =
        Enum.map(events, fn event ->
          Map.update!(event, :value, state.transform_fn)
        end)

      {:noreply, transformed, state}
    end
  end

  defmodule Consumer do
    @moduledoc "GenStage consumer for Monte Carlo aggregation."
    use GenStage

    defstruct [:samples, :statistics, :callback, :max_samples]

    @spec start_link(keyword()) :: GenServer.on_start()
    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts, name: Keyword.get(opts, :name))
    end

    @spec get_results(GenServer.server()) :: map()
    @doc """
    Gets results given consumer.

    iex> Consumer.get_results(arg_1)
    {:ok, result}

    iex> Consumer.get_results(arg_2)
    {:ok, result}

    iex> Consumer.get_results(arg_3)
    {:ok, result}
    """
    def get_results(consumer) do
      GenStage.call(consumer, :get_results)
    end

    @spec get_statistics(GenServer.server()) :: map()
    @doc """
    Gets statistics given consumer.

    iex> Consumer.get_statistics(arg_1)
    {:ok, result}

    iex> Consumer.get_statistics(arg_2)
    {:ok, result}

    iex> Consumer.get_statistics(arg_3)
    {:ok, result}
    """
    def get_statistics(consumer) do
      GenStage.call(consumer, :get_statistics)
    end

    @impl true
    def init(opts) do
      state = %__MODULE__{
        samples: [],
        statistics: nil,
        callback: Keyword.get(opts, :callback),
        max_samples: Keyword.get(opts, :max_samples, 100_000)
      }

      subscribe_to = Keyword.get(opts, :subscribe_to, [])
      {:consumer, state, subscribe_to: subscribe_to}
    end

    @impl true
    def handle_events(events, _from, state) do
      new_samples = Enum.take(state.samples ++ events, state.max_samples)

      if state.callback do
        state.callback.(events, length(new_samples))
      end

      {:noreply, [], %{state | samples: new_samples}}
    end

    @impl true
    @spec handle_call(atom(), term(), map() | term()) ::
            {:reply, term(), term()} | {:noreply, term()}
    @doc """
    Handles call given  from and given state.

    iex> Consumer.handle_call(:value, arg_1, %{})
    result

    iex> Consumer.handle_call(:value, arg_2, %{})
    result

    iex> Consumer.handle_call(:value, arg_3, %{})
    result
    """
    def handle_call(:get_results, _from, state) do
      {:reply, state.samples, [], state}
    end

    @impl true
    def handle_call(:get_statistics, _from, state) do
      values = Enum.map(state.samples, & &1.value)
      stats = PrismaticMonteCarlo.compute_statistics(values)
      {:reply, stats, [], %{state | statistics: stats}}
    end
  end

  # Convenience functions

  @doc "Creates a simple producer-consumer pipeline."
  @spec pipeline(keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes pipeline.

    iex> Consumer.pipeline([])
    result

    iex> Consumer.pipeline([])
    result

    iex> Consumer.pipeline([])
    result
  """
  def pipeline(opts) do
    simulation_fn = Keyword.fetch!(opts, :simulation_fn)
    params = Keyword.get(opts, :params, %{})
    iterations = Keyword.get(opts, :iterations, 10_000)
    batch_size = Keyword.get(opts, :batch_size, 500)

    {:ok, producer} =
      Producer.start_link(
        simulation_fn: simulation_fn,
        params: params,
        batch_size: batch_size,
        max_iterations: iterations
      )

    {:ok, consumer} =
      Consumer.start_link(
        subscribe_to: [{producer, max_demand: batch_size}],
        max_samples: iterations
      )

    # Wait for completion
    wait_for_completion(consumer, iterations, 30_000)
  end

  defp wait_for_completion(consumer, expected, timeout) do
    start = System.monotonic_time(:millisecond)

    Stream.repeatedly(fn ->
      results = Consumer.get_results(consumer)
      {length(results), results}
    end)
    |> Stream.take_while(fn {count, _} ->
      count < expected and System.monotonic_time(:millisecond) - start < timeout
    end)
    |> Stream.run()

    stats = Consumer.get_statistics(consumer)
    {:ok, %{statistics: stats, samples: Consumer.get_results(consumer)}}
  end
end
