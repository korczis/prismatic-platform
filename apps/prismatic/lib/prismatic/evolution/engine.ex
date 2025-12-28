defmodule Prismatic.Evolution.Engine do
  @moduledoc """
  Generic evolution engine that orchestrates evolution cycles using pluggable mechanisms.

  The engine provides a unified interface for running evolution cycles regardless
  of the specific evolution mechanism (Mycelial, Mendelian, Darwinian).

  ## Architecture

      +-------------------+
      |  Evolution Engine |
      +--------+----------+
               |
      +--------v----------+
      | Evolution Context |
      |  - Population     |
      |  - Configuration  |
      |  - Metrics        |
      +--------+----------+
               |
      +--------v----------+
      |  Mechanism Adapter|  <- Mycelial, Mendelian, or Darwinian
      +-------------------+

  ## Usage

      # Run a single evolution cycle
      {:ok, result} = Engine.run_cycle(MycelialEvolution, population, opts)

      # Run multiple generations
      {:ok, result} = Engine.run_generations(MendelianEvolution, population, generations: 10)

      # Run until convergence
      {:ok, result} = Engine.run_until_convergence(DarwinianEvolution, population)

  ## Features

  - Pluggable evolution mechanisms
  - Automatic telemetry and metrics collection
  - Convergence detection
  - Quality gate integration
  - Parallel population processing support
  """

  use GenServer
  require Logger

  # Reserved for future integration:
  # alias Prismatic.Evolution.{Context, Telemetry}

  @type mechanism :: module()
  @type population :: [map()]
  @type engine_result :: {:ok, evolution_result()} | {:error, term()}

  @type evolution_result :: %{
          population: population(),
          metrics: map(),
          generations_run: non_neg_integer(),
          converged: boolean(),
          duration_ms: non_neg_integer()
        }

  @type run_opts :: [
          generations: pos_integer(),
          parallel: boolean(),
          quality_gates: boolean(),
          telemetry: boolean(),
          on_generation: (map() -> :ok | :halt)
        ]

  defstruct [
    :mechanism,
    :mechanism_state,
    :population,
    :config,
    :generation,
    :metrics_history,
    :started_at,
    :status
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the evolution engine as a supervised process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Run a single evolution cycle using the specified mechanism.

  ## Parameters

  - `mechanism` - Module implementing `Prismatic.Evolution.Behaviour`
  - `population` - Initial population
  - `opts` - Evolution options

  ## Returns

  - `{:ok, result}` - Evolution completed successfully
  - `{:error, reason}` - Evolution failed
  """
  @spec run_cycle(mechanism(), population(), keyword()) :: engine_result()
  def run_cycle(mechanism, population, opts \\ []) do
    with {:ok, state} <- initialize_mechanism(mechanism, opts),
         {:ok, evaluated} <- mechanism.evaluate(population, state),
         {:ok, selected} <- mechanism.select(evaluated, state),
         {:ok, evolved, new_state} <- mechanism.evolve(selected, state),
         {:ok, _propagation} <- mechanism.propagate(evolved, new_state),
         {:ok, metrics, final_state} <- mechanism.finalize(evolved, new_state) do
      {:ok,
       %{
         population: evolved,
         metrics: metrics,
         generations_run: 1,
         converged: false,
         duration_ms: metrics.duration_ms,
         state: final_state
       }}
    end
  end

  @doc """
  Run evolution for a specified number of generations.

  ## Parameters

  - `mechanism` - Module implementing `Prismatic.Evolution.Behaviour`
  - `population` - Initial population
  - `opts` - Options including `:generations` count

  ## Options

  - `:generations` - Number of generations to run (default: 10)
  - `:parallel` - Run evaluations in parallel (default: false)
  - `:quality_gates` - Enable quality gate checks (default: true)
  - `:on_generation` - Callback after each generation

  ## Returns

  - `{:ok, result}` - All generations completed
  - `{:error, reason}` - Evolution failed
  """
  @spec run_generations(mechanism(), population(), run_opts()) :: engine_result()
  def run_generations(mechanism, population, opts \\ []) do
    generations = Keyword.get(opts, :generations, 10)
    start_time = System.monotonic_time(:millisecond)

    with {:ok, state} <- initialize_mechanism(mechanism, opts) do
      result =
        Enum.reduce_while(1..generations, {population, state, []}, fn gen, {pop, st, history} ->
          case run_single_generation(mechanism, pop, st, gen, opts) do
            {:ok, new_pop, new_state, metrics} ->
              # Check for early termination
              if should_halt?(mechanism, metrics, new_state, opts) do
                {:halt, {:ok, new_pop, new_state, [metrics | history], true}}
              else
                {:cont, {new_pop, new_state, [metrics | history]}}
              end

            {:error, reason} ->
              {:halt, {:error, reason}}
          end
        end)

      case result do
        {:ok, final_pop, final_state, history, converged} ->
          duration = System.monotonic_time(:millisecond) - start_time

          {:ok,
           %{
             population: final_pop,
             metrics: aggregate_metrics(history),
             generations_run: length(history),
             converged: converged,
             duration_ms: duration,
             state: final_state
           }}

        {final_pop, final_state, history} ->
          duration = System.monotonic_time(:millisecond) - start_time

          {:ok,
           %{
             population: final_pop,
             metrics: aggregate_metrics(history),
             generations_run: length(history),
             converged: false,
             duration_ms: duration,
             state: final_state
           }}

        {:error, _} = error ->
          error
      end
    end
  end

  @doc """
  Run evolution until convergence is detected.

  ## Parameters

  - `mechanism` - Module implementing `Prismatic.Evolution.Behaviour`
  - `population` - Initial population
  - `opts` - Options including max generations

  ## Options

  - `:max_generations` - Maximum generations before forced stop (default: 100)
  - `:convergence_threshold` - Fitness improvement threshold (default: 0.001)

  ## Returns

  - `{:ok, result}` - Converged or reached max generations
  - `{:error, reason}` - Evolution failed
  """
  @spec run_until_convergence(mechanism(), population(), keyword()) :: engine_result()
  def run_until_convergence(mechanism, population, opts \\ []) do
    max_generations = Keyword.get(opts, :max_generations, 100)
    opts = Keyword.put(opts, :generations, max_generations)

    run_generations(mechanism, population, opts)
  end

  @doc """
  Run evolution asynchronously.

  Returns immediately with a reference that can be used to query progress.
  """
  @spec run_async(mechanism(), population(), keyword()) :: {:ok, reference()}
  def run_async(mechanism, population, opts \\ []) do
    ref = make_ref()
    caller = self()

    spawn(fn ->
      result = run_generations(mechanism, population, opts)
      send(caller, {:evolution_complete, ref, result})
    end)

    {:ok, ref}
  end

  @doc """
  Get current evolution progress for an async run.
  """
  @spec get_progress(reference()) ::
          {:ok, map()} | {:error, :not_found | {:feature_disabled, atom(), String.t()}}
  def get_progress(_ref) do
    # Would be implemented with ETS or process state tracking
    {:error,
     {:feature_disabled, :evolution_progress_tracking,
      "Evolution progress tracking requires ETS-based state management."}}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %__MODULE__{
      mechanism: nil,
      mechanism_state: nil,
      population: [],
      config: Keyword.get(opts, :config, %{}),
      generation: 0,
      metrics_history: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :idle
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:run, mechanism, population, opts}, _from, state) do
    result = run_generations(mechanism, population, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      mechanism: state.mechanism,
      generation: state.generation,
      status: state.status,
      population_size: length(state.population),
      metrics_history_length: length(state.metrics_history)
    }

    {:reply, {:ok, status}, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @spec initialize_mechanism(mechanism(), keyword()) :: {:ok, map()} | {:error, term()}
  defp initialize_mechanism(mechanism, opts) do
    case mechanism.init(opts) do
      {:ok, state} ->
        Logger.debug("[Engine] Initialized mechanism: #{mechanism}")
        {:ok, state}

      {:error, reason} ->
        Logger.error("[Engine] Failed to initialize mechanism: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec run_single_generation(mechanism(), population(), map(), non_neg_integer(), keyword()) ::
          {:ok, population(), map(), map()} | {:error, term()}
  defp run_single_generation(mechanism, population, state, generation, opts) do
    start_time = System.monotonic_time(:millisecond)

    Logger.debug("[Engine] Running generation #{generation}")

    with {:ok, evaluated} <- evaluate_population(mechanism, population, state, opts),
         {:ok, selected} <- mechanism.select(evaluated, state),
         {:ok, evolved, new_state} <- mechanism.evolve(selected, state),
         {:ok, _propagation} <- maybe_propagate(mechanism, evolved, new_state, opts) do
      duration = System.monotonic_time(:millisecond) - start_time

      {_best_individual, best_fitness} = get_best(evaluated)
      avg_fitness = calculate_average_fitness(evaluated)

      metrics = %{
        generation: generation,
        best_fitness: best_fitness,
        average_fitness: avg_fitness,
        diversity_index: calculate_diversity(evolved),
        population_size: length(evolved),
        duration_ms: duration,
        convergence_status: determine_convergence_status(best_fitness, state)
      }

      # Emit telemetry
      emit_generation_telemetry(mechanism, metrics)

      # Call generation callback if provided
      case Keyword.get(opts, :on_generation) do
        nil -> :ok
        callback -> callback.(metrics)
      end

      {:ok, evolved, %{new_state | generation: generation, best_fitness: best_fitness}, metrics}
    end
  end

  @spec evaluate_population(mechanism(), population(), map(), keyword()) ::
          {:ok, [{map(), float()}]} | {:error, term()}
  defp evaluate_population(mechanism, population, state, opts) do
    if Keyword.get(opts, :parallel, false) do
      evaluate_parallel(mechanism, population, state)
    else
      mechanism.evaluate(population, state)
    end
  end

  @spec evaluate_parallel(mechanism(), population(), map()) ::
          {:ok, [{map(), float()}]} | {:error, term()}
  defp evaluate_parallel(mechanism, population, state) do
    results =
      population
      |> Task.async_stream(
        fn individual ->
          case mechanism.evaluate([individual], state) do
            {:ok, [{_, fitness}]} -> {:ok, {individual, fitness}}
            {:ok, []} -> {:ok, {individual, 0.0}}
            error -> error
          end
        end,
        max_concurrency: System.schedulers_online() * 2,
        timeout: 30_000
      )
      |> Enum.map(fn
        {:ok, {:ok, result}} -> result
        {:ok, {:error, _}} -> nil
        {:exit, _} -> nil
      end)
      |> Enum.reject(&is_nil/1)

    {:ok, results}
  end

  @spec maybe_propagate(mechanism(), population(), map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  defp maybe_propagate(mechanism, population, state, opts) do
    if Keyword.get(opts, :propagate, true) do
      mechanism.propagate(population, state)
    else
      {:ok, %{patterns_propagated: 0, success_rate: 1.0, target_domains: [], duration_ms: 0}}
    end
  end

  @spec should_halt?(mechanism(), map(), map(), keyword()) :: boolean()
  defp should_halt?(mechanism, metrics, state, opts) do
    cond do
      # Check mechanism convergence
      function_exported?(mechanism, :converged?, 2) and mechanism.converged?(metrics, state) ->
        true

      # Check callback halt
      Map.get(opts, :on_generation) == :halt ->
        true

      # Check quality gate failure
      Keyword.get(opts, :quality_gates, true) and quality_gate_failed?(metrics) ->
        true

      true ->
        false
    end
  end

  @spec quality_gate_failed?(map()) :: boolean()
  defp quality_gate_failed?(metrics) do
    # Check for quality regressions - only fail on very low values
    Map.get(metrics, :best_fitness) < 0.1 or Map.get(metrics, :diversity_index) < 0.05
  end

  @spec aggregate_metrics([map()]) :: map()
  defp aggregate_metrics([]), do: %{}

  defp aggregate_metrics(history) do
    latest = hd(history)
    fitness_history = Enum.map(history, & &1.best_fitness)

    %{
      final_best_fitness: latest.best_fitness,
      final_average_fitness: latest.average_fitness,
      final_diversity: latest.diversity_index,
      total_generations: length(history),
      total_duration_ms: Enum.sum(Enum.map(history, & &1.duration_ms)),
      fitness_improvement: calculate_improvement(fitness_history),
      convergence_status: latest.convergence_status
    }
  end

  @spec calculate_improvement([float()]) :: float()
  defp calculate_improvement([]), do: 0.0
  defp calculate_improvement([_]), do: 0.0

  defp calculate_improvement(fitness_history) do
    first = List.last(fitness_history)
    last = hd(fitness_history)

    if first > 0 do
      (last - first) / first
    else
      0.0
    end
  end

  @spec get_best([{map(), float()}]) :: {map() | nil, float()}
  defp get_best([]), do: {nil, 0.0}
  defp get_best(evaluated), do: Enum.max_by(evaluated, fn {_, f} -> f end)

  @spec calculate_average_fitness([{map(), float()}]) :: float()
  defp calculate_average_fitness([]), do: 0.0

  defp calculate_average_fitness(evaluated) do
    total = Enum.reduce(evaluated, 0.0, fn {_, f}, acc -> acc + f end)
    total / length(evaluated)
  end

  @spec calculate_diversity(population()) :: float()
  defp calculate_diversity([]), do: 0.0

  defp calculate_diversity(population) do
    unique = Enum.uniq_by(population, &Map.get(&1, :genome, &1))
    length(unique) / length(population)
  end

  @spec determine_convergence_status(float(), map()) :: atom()
  defp determine_convergence_status(current_fitness, state) do
    previous_fitness = Map.get(state, :best_fitness, 0.0)
    threshold = get_in(state, [:config, :convergence_threshold]) || 0.001

    improvement = abs(current_fitness - previous_fitness)

    cond do
      improvement < threshold and current_fitness > 0.9 -> :converged
      improvement < threshold * 0.1 -> :stalled
      true -> :progressing
    end
  end

  @spec emit_generation_telemetry(mechanism(), map()) :: :ok
  defp emit_generation_telemetry(mechanism, metrics) do
    :telemetry.execute(
      [:prismatic, :evolution, :generation, :completed],
      %{
        duration_ms: metrics.duration_ms,
        best_fitness: metrics.best_fitness,
        average_fitness: metrics.average_fitness,
        diversity_index: metrics.diversity_index
      },
      %{
        mechanism: mechanism,
        generation: metrics.generation,
        convergence_status: metrics.convergence_status
      }
    )

    :ok
  end
end
