defmodule Prismatic.EvoStats.TelemetryBridge do
  @moduledoc """
  Unified telemetry for Monte Carlo and Genetics systems.

  Emits events for:
  - Evolution lifecycle (start, complete, error)
  - Generation progress
  - Fitness evaluations
  - Convergence detection
  - Monte Carlo simulations

  ## Event Structure

  All events follow the pattern `[:evo_stats, domain, action]`:

  - `[:evo_stats, :evolution, :start]`
  - `[:evo_stats, :evolution, :complete]`
  - `[:evo_stats, :evolution, :error]`
  - `[:evo_stats, :generation, :complete]`
  - `[:evo_stats, :fitness, :evaluated]`
  - `[:evo_stats, :convergence, :detected]`
  - `[:evo_stats, :mc, :simulation, :complete]`

  ## Metrics

  Aggregates counters, gauges, and histograms for monitoring:

  - `evo_stats.evolution.count` - Total evolutions
  - `evo_stats.generation.duration` - Generation time histogram
  - `evo_stats.fitness.best` - Best fitness gauge
  - `evo_stats.cache.hit_rate` - Cache hit rate
  """

  use GenServer

  require Logger

  @type metrics :: %{
          evolution_count: non_neg_integer(),
          generation_count: non_neg_integer(),
          fitness_evaluations: non_neg_integer(),
          convergences_detected: non_neg_integer(),
          mc_simulations: non_neg_integer(),
          total_duration_ms: non_neg_integer(),
          best_fitness_ever: float() | nil
        }

  # Client API

  @doc """
  Starts the TelemetryBridge GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Emits evolution start event.
  """
  @spec emit_evolution_start(keyword()) :: :ok
  def emit_evolution_start(opts) do
    :telemetry.execute(
      [:evo_stats, :evolution, :start],
      %{system_time: System.system_time()},
      %{
        generations: Keyword.get(opts, :generations),
        population_size: Keyword.get(opts, :population_size),
        mc_iterations: Keyword.get(opts, :mc_iterations)
      }
    )

    GenServer.cast(__MODULE__, :evolution_started)
  end

  @doc """
  Emits evolution complete event.
  """
  @spec emit_evolution_complete(map(), non_neg_integer()) :: :ok
  def emit_evolution_complete(result, duration_ms) do
    :telemetry.execute(
      [:evo_stats, :evolution, :complete],
      %{duration_ms: duration_ms, best_fitness: result.best_fitness},
      %{
        generations: result.generations,
        final_population_size: result.final_population_size
      }
    )

    GenServer.cast(__MODULE__, {:evolution_completed, result.best_fitness, duration_ms})
  end

  @doc """
  Emits evolution error event.
  """
  @spec emit_evolution_error(term()) :: :ok
  def emit_evolution_error(reason) do
    :telemetry.execute(
      [:evo_stats, :evolution, :error],
      %{system_time: System.system_time()},
      %{reason: inspect(reason)}
    )

    GenServer.cast(__MODULE__, :evolution_error)
  end

  @doc """
  Emits generation complete event.
  """
  @spec emit_generation_complete(map()) :: :ok
  def emit_generation_complete(gen_record) do
    :telemetry.execute(
      [:evo_stats, :generation, :complete],
      %{
        best_fitness: gen_record.best_fitness,
        avg_fitness: gen_record.avg_fitness,
        diversity: gen_record.diversity
      },
      %{generation: gen_record.generation}
    )

    GenServer.cast(__MODULE__, {:generation_completed, gen_record.best_fitness})
  end

  @doc """
  Emits fitness evaluated event.
  """
  @spec emit_fitness_evaluated(float(), map(), non_neg_integer()) :: :ok
  def emit_fitness_evaluated(fitness, params, sample_size) do
    :telemetry.execute(
      [:evo_stats, :fitness, :evaluated],
      %{fitness: fitness, sample_size: sample_size},
      %{params: params}
    )

    GenServer.cast(__MODULE__, :fitness_evaluated)
  end

  @doc """
  Emits convergence detected event.
  """
  @spec emit_convergence_detected(atom(), non_neg_integer(), float()) :: :ok
  def emit_convergence_detected(type, generation, fitness) do
    :telemetry.execute(
      [:evo_stats, :convergence, :detected],
      %{generation: generation, fitness: fitness},
      %{type: type}
    )

    GenServer.cast(__MODULE__, :convergence_detected)
  end

  @doc """
  Emits MC simulation complete event.
  """
  @spec emit_mc_simulation_complete(map(), non_neg_integer()) :: :ok
  def emit_mc_simulation_complete(stats, iterations) do
    :telemetry.execute(
      [:evo_stats, :mc, :simulation, :complete],
      %{
        mean: Map.get(stats, :mean),
        std_dev: Map.get(stats, :std_dev),
        iterations: iterations
      },
      %{}
    )

    GenServer.cast(__MODULE__, :mc_simulation_completed)
  end

  @doc """
  Returns current metrics.
  """
  @spec get_metrics() :: metrics()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Resets all metrics.
  """
  @spec reset_metrics() :: :ok
  def reset_metrics do
    GenServer.call(__MODULE__, :reset_metrics, 5_000)
  end

  @doc """
  Attaches default telemetry handlers for logging.
  """
  @spec attach_default_handlers() :: :ok
  def attach_default_handlers do
    events = [
      [:evo_stats, :evolution, :start],
      [:evo_stats, :evolution, :complete],
      [:evo_stats, :evolution, :error],
      [:evo_stats, :generation, :complete],
      [:evo_stats, :convergence, :detected]
    ]

    :telemetry.attach_many(
      "evo-stats-logger",
      events,
      &__MODULE__.handle_event/4,
      nil
    )

    :ok
  end

  # Server callbacks

  @impl true
  def init(opts) do
    _config = Keyword.get(opts, :config, %{})

    state = %{
      evolution_count: 0,
      generation_count: 0,
      fitness_evaluations: 0,
      convergences_detected: 0,
      mc_simulations: 0,
      total_duration_ms: 0,
      best_fitness_ever: nil,
      started_at: DateTime.utc_now()
    }

    # Attach default handlers
    attach_default_handlers()

    Logger.info("[EvoStats.TelemetryBridge] Started")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      evolution_count: state.evolution_count,
      generation_count: state.generation_count,
      fitness_evaluations: state.fitness_evaluations,
      convergences_detected: state.convergences_detected,
      mc_simulations: state.mc_simulations,
      total_duration_ms: state.total_duration_ms,
      best_fitness_ever: state.best_fitness_ever,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:reset_metrics, _from, state) do
    new_state = %{
      state
      | evolution_count: 0,
        generation_count: 0,
        fitness_evaluations: 0,
        convergences_detected: 0,
        mc_simulations: 0,
        total_duration_ms: 0,
        best_fitness_ever: nil
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_cast(:evolution_started, state) do
    {:noreply, state}
  end

  @impl true
  def handle_cast({:evolution_completed, best_fitness, duration_ms}, state) do
    new_best =
      case state.best_fitness_ever do
        nil -> best_fitness
        current -> max(current, best_fitness)
      end

    new_state = %{
      state
      | evolution_count: state.evolution_count + 1,
        total_duration_ms: state.total_duration_ms + duration_ms,
        best_fitness_ever: new_best
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:evolution_error, state) do
    {:noreply, state}
  end

  @impl true
  def handle_cast({:generation_completed, best_fitness}, state) do
    new_best =
      case state.best_fitness_ever do
        nil -> best_fitness
        current -> max(current, best_fitness)
      end

    new_state = %{
      state
      | generation_count: state.generation_count + 1,
        best_fitness_ever: new_best
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:fitness_evaluated, state) do
    {:noreply, %{state | fitness_evaluations: state.fitness_evaluations + 1}}
  end

  @impl true
  def handle_cast(:convergence_detected, state) do
    {:noreply, %{state | convergences_detected: state.convergences_detected + 1}}
  end

  @impl true
  def handle_cast(:mc_simulation_completed, state) do
    {:noreply, %{state | mc_simulations: state.mc_simulations + 1}}
  end

  # Telemetry handler

  @doc false
  def handle_event([:evo_stats, :evolution, :start], _measurements, metadata, _config) do
    Logger.info(
      "[EvoStats] Evolution started: generations=#{metadata.generations}, " <>
        "population=#{metadata.population_size}, mc_iterations=#{metadata.mc_iterations}"
    )
  end

  @doc false
  def handle_event([:evo_stats, :evolution, :complete], measurements, metadata, _config) do
    Logger.info(
      "[EvoStats] Evolution complete: best_fitness=#{Float.round(measurements.best_fitness, 4)}, " <>
        "duration=#{measurements.duration_ms}ms, generations=#{metadata.generations}"
    )
  end

  @doc false
  def handle_event([:evo_stats, :evolution, :error], _measurements, metadata, _config) do
    Logger.error("[EvoStats] Evolution error: #{metadata.reason}")
  end

  @doc false
  def handle_event([:evo_stats, :generation, :complete], measurements, metadata, _config) do
    Logger.debug(
      "[EvoStats] Generation #{metadata.generation}: " <>
        "best=#{Float.round(measurements.best_fitness, 4)}, " <>
        "avg=#{Float.round(measurements.avg_fitness, 4)}, " <>
        "diversity=#{Float.round(measurements.diversity, 4)}"
    )
  end

  @doc false
  def handle_event([:evo_stats, :convergence, :detected], measurements, metadata, _config) do
    Logger.info(
      "[EvoStats] Convergence detected: type=#{metadata.type}, " <>
        "generation=#{measurements.generation}, fitness=#{Float.round(measurements.fitness, 4)}"
    )
  end

  @doc false
  def handle_event(_event, _measurements, _metadata, _config) do
    :ok
  end
end
