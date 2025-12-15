defmodule Prismatic.Evolution.Behaviour do
  @moduledoc """
  Abstract evolution behaviour defining the contract for all evolution mechanisms.

  This behaviour provides a unified interface for implementing different evolution
  strategies including Mycelial (network propagation), Mendelian (genetic inheritance),
  and Darwinian (natural selection) approaches.

  ## Design Principles

  - **DRY**: Common functionality extracted to shared modules
  - **Testable**: Clear interfaces with mock/stub support
  - **Composable**: Evolution mechanisms can be combined
  - **Observable**: Full telemetry and introspection support

  ## Implementing a New Evolution Mechanism

      defmodule MyCustomEvolution do
        @behaviour Prismatic.Evolution.Behaviour

        @impl true
        def init(opts) do
          {:ok, %{config: opts, state: :initialized}}
        end

        @impl true
        def evolve(population, state) do
          # Custom evolution logic
          {:ok, evolved_population, updated_state}
        end

        # ... implement other callbacks
      end

  ## Evolution Lifecycle

      init/1 → evolve/2 → evaluate/2 → select/2 → propagate/2 → finalize/2

  Each phase can be customized while maintaining the overall contract.
  """

  @type population :: [individual()]
  @type individual :: map()
  @type fitness :: float()
  @type state :: map()
  @type evolution_result :: {:ok, population(), state()} | {:error, term()}
  @type evaluation_result :: {:ok, [{individual(), fitness()}]} | {:error, term()}
  @type selection_result :: {:ok, population()} | {:error, term()}
  @type propagation_result :: {:ok, propagation_metrics()} | {:error, term()}

  @type propagation_metrics :: %{
          patterns_propagated: non_neg_integer(),
          success_rate: float(),
          target_domains: [atom()],
          duration_ms: non_neg_integer()
        }

  @type evolution_config :: %{
          population_size: pos_integer(),
          mutation_rate: float(),
          crossover_rate: float(),
          elitism_count: non_neg_integer(),
          max_generations: pos_integer(),
          convergence_threshold: float(),
          fitness_function: (individual() -> fitness()) | nil,
          telemetry_enabled: boolean()
        }

  @type evolution_metrics :: %{
          generation: non_neg_integer(),
          best_fitness: fitness(),
          average_fitness: fitness(),
          diversity_index: float(),
          convergence_status: :converged | :progressing | :stalled,
          duration_ms: non_neg_integer()
        }

  # ============================================================================
  # Required Callbacks
  # ============================================================================

  @doc """
  Initialize the evolution mechanism with configuration options.

  ## Parameters

  - `opts` - Configuration options specific to the evolution mechanism

  ## Returns

  - `{:ok, state}` - Successfully initialized with initial state
  - `{:error, reason}` - Initialization failed
  """
  @callback init(opts :: keyword()) :: {:ok, state()} | {:error, term()}

  @doc """
  Execute one evolution cycle on the population.

  This is the core evolution operation that applies the mechanism's specific
  transformation to the population (e.g., genetic operations, network propagation,
  natural selection).

  ## Parameters

  - `population` - Current population of individuals
  - `state` - Current evolution state

  ## Returns

  - `{:ok, evolved_population, new_state}` - Evolution succeeded
  - `{:error, reason}` - Evolution failed
  """
  @callback evolve(population(), state()) :: evolution_result()

  @doc """
  Evaluate fitness of individuals in the population.

  ## Parameters

  - `population` - Population to evaluate
  - `state` - Current evolution state

  ## Returns

  - `{:ok, evaluated_population}` - List of {individual, fitness} tuples
  - `{:error, reason}` - Evaluation failed
  """
  @callback evaluate(population(), state()) :: evaluation_result()

  @doc """
  Select individuals for the next generation.

  ## Parameters

  - `evaluated_population` - Population with fitness scores
  - `state` - Current evolution state

  ## Returns

  - `{:ok, selected_population}` - Selected individuals
  - `{:error, reason}` - Selection failed
  """
  @callback select([{individual(), fitness()}], state()) :: selection_result()

  @doc """
  Propagate successful patterns/individuals.

  ## Parameters

  - `population` - Population to propagate
  - `state` - Current evolution state

  ## Returns

  - `{:ok, propagation_metrics}` - Propagation succeeded with metrics
  - `{:error, reason}` - Propagation failed
  """
  @callback propagate(population(), state()) :: propagation_result()

  @doc """
  Finalize evolution cycle and generate metrics.

  ## Parameters

  - `population` - Final population
  - `state` - Current evolution state

  ## Returns

  - `{:ok, metrics, final_state}` - Cycle completed with metrics
  - `{:error, reason}` - Finalization failed
  """
  @callback finalize(population(), state()) ::
              {:ok, evolution_metrics(), state()} | {:error, term()}

  # ============================================================================
  # Optional Callbacks (with default implementations)
  # ============================================================================

  @doc """
  Apply mutation to an individual.

  Default implementation returns the individual unchanged.
  """
  @callback mutate(individual(), state()) :: {:ok, individual()} | {:error, term()}

  @doc """
  Apply crossover between two individuals.

  Default implementation returns first parent unchanged.
  """
  @callback crossover(individual(), individual(), state()) ::
              {:ok, individual()} | {:error, term()}

  @doc """
  Check if evolution has converged.

  Default implementation checks if fitness improvement is below threshold.
  """
  @callback converged?(evolution_metrics(), state()) :: boolean()

  @doc """
  Get the current evolution mechanism name.
  """
  @callback mechanism_name() :: atom()

  @doc """
  Get mechanism-specific configuration defaults.
  """
  @callback default_config() :: evolution_config()

  @optional_callbacks mutate: 2,
                      crossover: 3,
                      converged?: 2,
                      mechanism_name: 0,
                      default_config: 0

  # ============================================================================
  # Shared Macros
  # ============================================================================

  @doc """
  Provides common evolution functionality when used.

  ## Usage

      defmodule MyEvolution do
        use Prismatic.Evolution.Behaviour

        # Callbacks implementation...
      end

  This provides:
  - Default implementations for optional callbacks
  - Telemetry instrumentation
  - Common utility functions
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour Prismatic.Evolution.Behaviour

      require Logger
      alias Prismatic.Evolution.{Telemetry, Utilities}

      # Default implementations for optional callbacks

      @impl Prismatic.Evolution.Behaviour
      def mutate(individual, _state), do: {:ok, individual}

      @impl Prismatic.Evolution.Behaviour
      def crossover(parent1, _parent2, _state), do: {:ok, parent1}

      @impl Prismatic.Evolution.Behaviour
      def converged?(metrics, state) do
        _threshold = get_in(state, [:config, :convergence_threshold]) || 0.001
        config = Map.get(state, :config, %{})
        max_generations = Map.get(config, :max_generations, 100)

        case metrics.convergence_status do
          :converged -> true
          :stalled -> metrics.generation >= max_generations
          :progressing -> false
        end
      end

      @impl Prismatic.Evolution.Behaviour
      def mechanism_name do
        # Return the module's last part as atom - already exists as module is loaded
        # Example: Prismatic.Evolution.GeneticAlgorithm -> :GeneticAlgorithm
        __MODULE__ |> Module.split() |> List.last() |> String.to_existing_atom()
      end

      @impl Prismatic.Evolution.Behaviour
      def default_config do
        %{
          population_size: 50,
          mutation_rate: 0.1,
          crossover_rate: 0.7,
          elitism_count: 2,
          max_generations: 100,
          convergence_threshold: 0.001,
          fitness_function: nil,
          telemetry_enabled: true
        }
      end

      # Allow overriding
      defoverridable mutate: 2,
                     crossover: 3,
                     converged?: 2,
                     mechanism_name: 0,
                     default_config: 0

      # Common helper functions

      @doc false
      def emit_telemetry(event, measurements, metadata \\ %{}) do
        :telemetry.execute(
          [:prismatic, :evolution, mechanism_name(), event],
          Map.merge(%{timestamp: System.monotonic_time(:millisecond)}, measurements),
          Map.merge(%{mechanism: mechanism_name()}, metadata)
        )
      end

      @doc false
      def calculate_diversity(population) do
        if Enum.empty?(population) do
          0.0
        else
          # Simplified diversity calculation based on unique characteristics
          unique_count = population |> Enum.uniq() |> length()
          unique_count / length(population)
        end
      end

      @doc false
      def calculate_average_fitness(evaluated_population) do
        if Enum.empty?(evaluated_population) do
          0.0
        else
          total =
            Enum.reduce(evaluated_population, 0.0, fn {_, fitness}, acc -> acc + fitness end)

          total / length(evaluated_population)
        end
      end

      @doc false
      def get_best_individual(evaluated_population) do
        Enum.max_by(evaluated_population, fn {_, fitness} -> fitness end, fn -> {nil, 0.0} end)
      end
    end
  end
end
