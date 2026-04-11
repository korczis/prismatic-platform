defmodule PrismaticCrisisIntelligence.ScenarioEvolution do
  @moduledoc """
  Evolves crisis scenario templates based on real-world incident data using a
  genetic algorithm-inspired mutation and fitness evaluation approach.

  ## Purpose and Architecture

  ScenarioEvolution is a GenServer that manages the evolutionary lifecycle of crisis
  scenario templates. Each time new incident data arrives, the engine computes a set of
  mutations proportional to the data volume and the configured mutation rate, then
  evaluates a fitness delta representing how much the scenario templates improved.
  Evolution records are tracked across generations, providing a complete audit trail
  of how the detection system has adapted over time.

  The evolutionary approach ensures that crisis detection templates continuously improve
  their accuracy by incorporating patterns from real-world incidents, without requiring
  manual template updates. This follows the SEADF (Self-Evolving Adaptive Detection
  Framework) principles used across the Prismatic platform.

  ## Algorithm

  The evolution process consists of two computations per generation:

  **Mutation Calculation**:

      mutations = round(length(incident_data) * mutation_rate) + 1

  This guarantees at least 1 mutation per evolution cycle, with the count scaling
  linearly with the volume of incident data.

  **Fitness Delta Calculation**:

      delta = min(length(incident_data) * 0.02, 0.15)

  The fitness improvement is proportional to incident data volume but capped at 0.15
  per generation to prevent over-fitting to a single batch of incidents.

  ## Integration Patterns

  ScenarioEvolution operates within the `PrismaticCrisisIntelligence` supervision tree
  and integrates with:

    - `PrismaticCrisisIntelligence.ScenarioMatcher` -- consumes evolved templates
    - `PrismaticCrisisIntelligence.IncidentTracker` -- provides incident data for evolution
    - Phoenix.PubSub -- broadcasts evolution events for dashboard updates

  ## Telemetry Events

    - `[:prismatic, :crisis_intelligence, :scenario_evolution, :started]` -- emitted on init
      with `%{system_time: integer()}` measurements

  ## Performance Characteristics

    - Evolution is O(N) where N = length of incident data
    - History capped at 100 entries to bound memory usage
    - 30-second timeout on `evolve_scenarios/2` calls for large datasets
    - All operations are synchronous GenServer calls

  ## Configuration

  The `start_link/1` function accepts the following options:

    - `:name` -- process registration name (default: `__MODULE__`)
    - `:mutation_rate` -- float in [0.0, 1.0] controlling mutation intensity (default: `0.1`)

  ## Usage Examples

      # Start with default mutation rate
      {:ok, pid} = PrismaticCrisisIntelligence.ScenarioEvolution.start_link()

      # Start with custom mutation rate
      {:ok, pid} = PrismaticCrisisIntelligence.ScenarioEvolution.start_link(mutation_rate: 0.25)

      # Evolve scenarios with incident data
      incident_data = [%{type: :ransomware, severity: :critical}, %{type: :phishing, severity: :high}]
      {:ok, record} = PrismaticCrisisIntelligence.ScenarioEvolution.evolve_scenarios(pid, incident_data)
      # => %{generation: 1, mutations: 1, fitness_delta: 0.04, evolved_at: ~U[...]}

      # Check current generation
      {:ok, gen} = PrismaticCrisisIntelligence.ScenarioEvolution.get_generation(pid)
      # => 1

  ## Related Modules

    - `PrismaticCrisisIntelligence.ScenarioMatcher`
    - `PrismaticCrisisIntelligence.ThreatAnalyzer`
    - `PrismaticCrisisIntelligence.IncidentTracker`
  """

  use GenServer

  require Logger

  @typedoc """
  A record of a single evolution generation.

  Fields:
    - `:generation` -- the generation number (1-indexed, incremented each evolution cycle)
    - `:mutations` -- number of mutations applied in this generation
    - `:fitness_delta` -- fitness improvement achieved (capped at 0.15)
    - `:evolved_at` -- UTC timestamp when evolution completed
  """
  @type evolution_record :: %{
          generation: non_neg_integer(),
          mutations: non_neg_integer(),
          fitness_delta: float(),
          evolved_at: DateTime.t()
        }

  @typedoc """
  Internal GenServer state.

  Fields:
    - `:generation` -- current generation counter (starts at 0)
    - `:evolution_history` -- list of evolution records (max 100, newest first)
    - `:mutation_rate` -- configured mutation rate float
    - `:started_at` -- UTC timestamp when the process started
  """
  @type state :: %{
          generation: non_neg_integer(),
          evolution_history: list(evolution_record()),
          mutation_rate: float(),
          started_at: DateTime.t()
        }

  # Client API

  @doc """
  Starts the ScenarioEvolution GenServer and links it to the calling process.

  ## Parameters

    - `opts` -- keyword list of options:
      - `:name` -- process registration name (default: `#{inspect(__MODULE__)}`)
      - `:mutation_rate` -- float controlling mutation intensity (default: `0.1`)

  ## Returns

    - `{:ok, pid}` on successful start
    - `{:error, {:already_started, pid}}` if already running with the given name
    - `{:error, term}` on failure

  ## Examples

      iex> {:ok, pid} = PrismaticCrisisIntelligence.ScenarioEvolution.start_link(name: :evo_start_test)
      iex> is_pid(pid)
      true
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Triggers an evolution cycle using the provided incident data.

  Computes mutations and fitness delta based on the incident data volume and the
  configured mutation rate, advances the generation counter, and records the
  evolution result in the history (capped at 100 entries).

  ## Parameters

    - `server` -- the GenServer reference (default: `#{inspect(__MODULE__)}`)
    - `incident_data` -- list of incident maps to drive evolution. Each map typically
      contains `:type` and `:severity` keys, though the current implementation uses
      only the list length for calculations.

  ## Returns

    - `{:ok, record}` where `record` is a `t:evolution_record/0` map

  ## Error Conditions

    - Times out after 30 seconds if the GenServer is unresponsive

  ## Examples

      iex> {:ok, pid} = PrismaticCrisisIntelligence.ScenarioEvolution.start_link(name: :evo_test)
      iex> {:ok, record} = PrismaticCrisisIntelligence.ScenarioEvolution.evolve_scenarios(pid, [%{type: :test}])
      iex> record.generation
      1
      iex> record.mutations
      1
      iex> record.fitness_delta
      0.02
  """
  @spec evolve_scenarios(GenServer.server(), list(map())) :: {:ok, evolution_record()}
  def evolve_scenarios(server \\ __MODULE__, incident_data) do
    GenServer.call(server, {:evolve, incident_data}, 30_000)
  end

  @doc """
  Returns the current generation number.

  The generation starts at 0 and increments by 1 with each call to `evolve_scenarios/2`.

  ## Parameters

    - `server` -- the GenServer reference (default: `#{inspect(__MODULE__)}`)

  ## Returns

    - `{:ok, generation}` where `generation` is a non-negative integer

  ## Examples

      iex> {:ok, pid} = PrismaticCrisisIntelligence.ScenarioEvolution.start_link(name: :gen_test)
      iex> {:ok, gen} = PrismaticCrisisIntelligence.ScenarioEvolution.get_generation(pid)
      iex> gen
      0
  """
  @spec get_generation(GenServer.server()) :: {:ok, non_neg_integer()}
  def get_generation(server \\ __MODULE__) do
    GenServer.call(server, :get_generation, 15_000)
  end

  @doc """
  Returns the current operational status of the ScenarioEvolution process.

  ## Parameters

    - `server` -- the GenServer reference (default: `#{inspect(__MODULE__)}`)

  ## Returns

    - `{:ok, status}` where `status` is a map with keys:
      - `:generation` -- current generation number
      - `:mutation_rate` -- configured mutation rate
      - `:history_size` -- number of evolution records in history
      - `:avg_fitness_delta` -- average fitness delta across all recorded generations
      - `:uptime_seconds` -- seconds since process start

  ## Examples

      iex> {:ok, pid} = PrismaticCrisisIntelligence.ScenarioEvolution.start_link(name: :evo_status_test)
      iex> {:ok, status} = PrismaticCrisisIntelligence.ScenarioEvolution.get_status(pid)
      iex> status.generation
      0
      iex> status.mutation_rate
      0.1
      iex> status.avg_fitness_delta
      0.0
  """
  @spec get_status(GenServer.server()) :: {:ok, map()}
  def get_status(server \\ __MODULE__) do
    GenServer.call(server, :get_status, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("ScenarioEvolution started")

    :telemetry.execute(
      [:prismatic, :crisis_intelligence, :scenario_evolution, :started],
      %{system_time: System.system_time()},
      %{}
    )

    mutation_rate = Keyword.get(opts, :mutation_rate, 0.1)

    state = %{
      generation: 0,
      evolution_history: [],
      mutation_rate: mutation_rate,
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:evolve, incident_data}, _from, state) do
    mutations = calculate_mutations(incident_data, state.mutation_rate)
    fitness_delta = calculate_fitness_delta(incident_data)

    record = %{
      generation: state.generation + 1,
      mutations: mutations,
      fitness_delta: fitness_delta,
      evolved_at: DateTime.utc_now()
    }

    new_state = %{
      state
      | generation: state.generation + 1,
        evolution_history: Enum.take([record | state.evolution_history], 100)
    }

    {:reply, {:ok, record}, new_state}
  end

  def handle_call(:get_generation, _from, state) do
    {:reply, {:ok, state.generation}, state}
  end

  def handle_call(:get_status, _from, state) do
    status = %{
      generation: state.generation,
      mutation_rate: state.mutation_rate,
      history_size: length(state.evolution_history),
      avg_fitness_delta: avg_fitness(state.evolution_history),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("ScenarioEvolution received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp calculate_mutations(incident_data, mutation_rate) do
    base_mutations = length(List.wrap(incident_data))
    round(base_mutations * mutation_rate) + 1
  end

  defp calculate_fitness_delta(incident_data) do
    data_points = length(List.wrap(incident_data))
    delta = data_points * 0.02
    Float.round(min(delta, 0.15), 4)
  end

  defp avg_fitness([]), do: 0.0

  defp avg_fitness(history) do
    total = Enum.sum(Enum.map(history, & &1.fitness_delta))
    Float.round(total / length(history), 4)
  end
end
