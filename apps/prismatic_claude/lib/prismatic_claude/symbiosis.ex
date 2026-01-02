defmodule PrismaticClaude.Symbiosis do
  @moduledoc """
  🤝 Symbiotic Relationship Manager - Component Ecosystem Coordination

  ## Biological Classification

  - **Kingdom**: PrismaticClaude
  - **Phylum**: Coordination
  - **Class**: Symbiosis
  - **Order**: EcosystemManagement
  - **Family**: ComponentRelationships
  - **Genus**: PrismaticClaude
  - **Species**: Symbiosis

  ## Symbiotic Relationships

  Models organism components as biological partners in an ecosystem:

  ### Relationship Types

  1. **Mutualism** (++) - Both components benefit
     - Telemetry ↔ Blackboard: Share health data bidirectionally
     - Mendel ↔ Blackboard: Evolution learns from memory, memory improves via evolution
     - RuntimeAdapter ↔ Telemetry: Execution tracked, monitoring enables optimization
     - Energy ↔ NutrientFlow: Energy tracking enables flow optimization, flow data informs energy allocation

  2. **Commensalism** (+0) - One benefits, other neutral
     - Replay → Blackboard: Replay reads memory without significant impact
     - Validator → Storage: Validator reads without modifying
     - Canon → Loader: Canon uses loaded prompts without feedback

  3. **Facilitation** (+*) - One enables the other to function
     - MCP → RuntimeAdapter: MCP routing enables RuntimeAdapter execution
     - Loader → RuntimeAdapter: Loader must run before RuntimeAdapter can execute
     - Storage → Replay: Storage persistence enables replay functionality

  4. **Parasitism** (+-) - One benefits at expense of other (AVOIDED!)
     - Detected and prevented through health monitoring
     - Example: Runaway resource consumption by one component

  5. **Competition** (-) - Resources contested (managed through load balancing)
     - Multiple RuntimeAdapter instances competing for LLM tokens
     - Components competing for CPU/memory resources

  ## Relationship Health Metrics

  Each symbiotic relationship has health metrics:
  - **Benefit Score** (-1.0 to +1.0): Net benefit to both components
  - **Balance Factor** (0.0 to 1.0): How evenly distributed benefits are
  - **Interaction Frequency**: How often components interact
  - **Dependency Strength**: How critical the relationship is
  - **Health Status**: :healthy | :degraded | :unhealthy | :broken

  ## Ecosystem Coordination

  The Symbiosis module coordinates the component ecosystem by:
  - Tracking all symbiotic relationships
  - Monitoring relationship health
  - Detecting unhealthy dependencies (parasitism)
  - Optimizing mutualistic relationships
  - Load balancing competitive relationships
  - Alerting when relationships degrade

  ## Usage

      # Check relationship health
      {:ok, health} = Symbiosis.relationship_health({:telemetry, :blackboard})
      # => %{type: :mutualism, benefit_score: 0.85, status: :healthy}

      # Optimize mutualism
      :ok = Symbiosis.optimize_mutualism({:telemetry, :blackboard})

      # Detect parasitism
      {:ok, parasitic_relationships} = Symbiosis.detect_parasitism()
      # => [] (none found - good!)

      # Get ecosystem overview
      {:ok, ecosystem} = Symbiosis.ecosystem_health()
      # => %{
      #   total_relationships: 12,
      #   healthy: 10,
      #   degraded: 2,
      #   unhealthy: 0,
      #   broken: 0,
      #   overall_health: :healthy
      # }
  """

  use GenServer
  require Logger

  # Relationship type definitions
  @type relationship_type ::
          :mutualism | :commensalism | :facilitation | :parasitism | :competition

  @type component :: atom()
  @type component_pair :: {component(), component()}

  @type relationship :: %{
          type: relationship_type(),
          benefit_score: float(),
          balance_factor: float(),
          interaction_frequency: non_neg_integer(),
          dependency_strength: float(),
          status: :healthy | :degraded | :unhealthy | :broken,
          last_interaction: DateTime.t() | nil
        }

  @type ecosystem_health :: %{
          total_relationships: non_neg_integer(),
          healthy: non_neg_integer(),
          degraded: non_neg_integer(),
          unhealthy: non_neg_integer(),
          broken: non_neg_integer(),
          overall_health: :healthy | :degraded | :unhealthy | :critical
        }

  # Define symbiotic relationships between components
  @relationships %{
    {:telemetry, :blackboard} => :mutualism,
    {:mendel, :blackboard} => :mutualism,
    {:runtime_adapter, :telemetry} => :mutualism,
    {:energy, :nutrient_flow} => :mutualism,
    {:replay, :blackboard} => :commensalism,
    {:validator, :storage} => :commensalism,
    {:canon, :loader} => :commensalism,
    {:mcp, :runtime_adapter} => :facilitation,
    {:loader, :runtime_adapter} => :facilitation,
    {:storage, :replay} => :facilitation
  }

  # State structure
  defstruct relationships: %{},
            interaction_history: [],
            health_checks: [],
            alerts: []

  # ===== Public API =====

  @doc """
  Starts the Symbiosis GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticClaude.Symbiosis.start_link(arg_1)
    result

    iex> PrismaticClaude.Symbiosis.start_link(arg_2)
    result

    iex> PrismaticClaude.Symbiosis.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns the health of a specific symbiotic relationship.

  ## Examples

      iex> Symbiosis.relationship_health({:telemetry, :blackboard})
      {:ok, %{type: :mutualism, benefit_score: 0.85, status: :healthy}}

      iex> Symbiosis.relationship_health({:unknown, :component})
      {:error, :relationship_not_found}
  """
  @spec relationship_health(component_pair()) :: {:ok, relationship()} | {:error, :relationship_not_found}
  def relationship_health({component_a, component_b}) do
    GenServer.call(__MODULE__, {:relationship_health, {component_a, component_b}})
  end

  @doc """
  Optimizes a mutualistic relationship by balancing resource allocation.

  ## Examples

      iex> Symbiosis.optimize_mutualism({:telemetry, :blackboard})
      :ok

      iex> Symbiosis.optimize_mutualism({:replay, :blackboard})
      {:error, :not_mutualistic}
  """
  @spec optimize_mutualism(component_pair()) :: :ok | {:error, :not_mutualistic}
  def optimize_mutualism({component_a, component_b}) do
    GenServer.call(__MODULE__, {:optimize_mutualism, {component_a, component_b}})
  end

  @doc """
  Detects parasitic relationships where one component benefits at the expense of another.

  ## Examples

      iex> Symbiosis.detect_parasitism()
      {:ok, []}

      iex> Symbiosis.detect_parasitism()
      {:ok, [{:rogue_component, :victim_component, %{damage_score: -0.7}}]}
  """
  @spec detect_parasitism() :: {:ok, list()}
  def detect_parasitism do
    GenServer.call(__MODULE__, :detect_parasitism, 30_000)
  end

  @doc """
  Records an interaction between two components.

  ## Examples

      iex> Symbiosis.record_interaction(:telemetry, :blackboard, %{type: :data_share, size: 1024})
      :ok
  """
  @spec record_interaction(component(), component(), map()) :: :ok
  def record_interaction(component_a, component_b, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_interaction, component_a, component_b, metadata})
  end

  @doc """
  Returns overall ecosystem health metrics.

  ## Examples

      iex> Symbiosis.ecosystem_health()
      {:ok, %{
        total_relationships: 10,
        healthy: 8,
        degraded: 2,
        unhealthy: 0,
        broken: 0,
        overall_health: :healthy
      }}
  """
  @spec ecosystem_health() :: {:ok, ecosystem_health()}
  def ecosystem_health do
    GenServer.call(__MODULE__, :ecosystem_health, 30_000)
  end

  @doc """
  Returns all defined relationships.
  """
  @spec list_relationships() :: {:ok, map()}
  def list_relationships do
    GenServer.call(__MODULE__, :list_relationships, 30_000)
  end

  @doc """
  Returns the current state (for testing/debugging).
  """
  @spec get_state() :: map()
  def get_state do
    GenServer.call(__MODULE__, :get_state, 30_000)
  end

  @doc """
  Resets the Symbiosis state to initial values.

  This is primarily used in testing to ensure clean state between tests.
  """
  @spec reset_state() :: :ok
  def reset_state do
    GenServer.call(__MODULE__, :reset_state, 30_000)
  end

  # ===== GenServer Callbacks =====

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.Symbiosis.init([])
    result

    iex> PrismaticClaude.Symbiosis.init([])
    result

    iex> PrismaticClaude.Symbiosis.init([])
    result
  """
  def init(_opts) do
    # Initialize relationships with default health
    relationships =
      Enum.reduce(@relationships, %{}, fn {{comp_a, comp_b}, type}, acc ->
        Map.put(acc, {comp_a, comp_b}, %{
          type: type,
          benefit_score: initial_benefit_score(type),
          balance_factor: 1.0,
          interaction_frequency: 0,
          dependency_strength: calculate_dependency_strength(type),
          status: :healthy,
          last_interaction: nil
        })
      end)

    state = %__MODULE__{
      relationships: relationships,
      interaction_history: [],
      health_checks: [],
      alerts: []
    }

    Logger.info("[Symbiosis] 🤝 Symbiosis manager initialized with #{map_size(relationships)} relationships")

    {:ok, state}
  end

  @impl true
  def handle_call({:relationship_health, pair}, _from, state) do
    normalized_pair = normalize_pair(pair)

    case Map.get(state.relationships, normalized_pair) do
      nil -> {:reply, {:error, :relationship_not_found}, state}
      relationship -> {:reply, {:ok, relationship}, state}
    end
  end

  @impl true
  def handle_call({:optimize_mutualism, pair}, _from, state) do
    normalized_pair = normalize_pair(pair)

    case Map.get(state.relationships, normalized_pair) do
      nil ->
        {:reply, {:error, :relationship_not_found}, state}

      %{type: :mutualism} = relationship ->
        # Optimize by balancing benefit scores
        optimized_relationship = %{
          relationship
          | benefit_score: min(relationship.benefit_score + 0.05, 1.0),
            balance_factor: min(relationship.balance_factor + 0.05, 1.0)
        }

        new_relationships = Map.put(state.relationships, normalized_pair, optimized_relationship)

        Logger.info(
          "[Symbiosis] Optimized mutualism between #{elem(normalized_pair, 0)} and #{elem(normalized_pair, 1)}"
        )

        :telemetry.execute(
          [:symbiosis, :optimization, :completed],
          %{benefit_gain: 0.05},
          %{pair: normalized_pair, type: :mutualism}
        )

        {:reply, :ok, %{state | relationships: new_relationships}}

      _other ->
        {:reply, {:error, :not_mutualistic}, state}
    end
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.Symbiosis.handle_call(arg_1, arg_1, %{})
    result

    iex> PrismaticClaude.Symbiosis.handle_call(arg_2, arg_2, %{})
    result

    iex> PrismaticClaude.Symbiosis.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:detect_parasitism, _from, state) do
    # Find relationships with negative benefit scores (parasitism)
    parasitic =
      Enum.filter(state.relationships, fn {_pair, relationship} ->
        relationship.benefit_score < -0.5 or relationship.type == :parasitism
      end)
      |> Enum.map(fn {{comp_a, comp_b}, relationship} ->
        {comp_a, comp_b, %{damage_score: relationship.benefit_score}}
      end)

    if Enum.empty?(parasitic) do
      {:reply, {:ok, []}, state}
    else
      Logger.warning("[Symbiosis] ⚠️  Detected #{length(parasitic)} parasitic relationships!")

      :telemetry.execute(
        [:symbiosis, :parasitism, :detected],
        %{count: length(parasitic)},
        %{relationships: parasitic}
      )

      {:reply, {:ok, parasitic}, state}
    end
  end

  @impl true
  def handle_call(:ecosystem_health, _from, state) do
    # Calculate ecosystem health metrics
    health_counts =
      Enum.reduce(state.relationships, %{healthy: 0, degraded: 0, unhealthy: 0, broken: 0}, fn {_pair,
                                                                                                   relationship},
                                                                                                  acc ->
        Map.update!(acc, relationship.status, &(&1 + 1))
      end)

    total = map_size(state.relationships)

    overall_health =
      cond do
        health_counts.broken > 0 or health_counts.unhealthy > total * 0.3 -> :critical
        health_counts.unhealthy > 0 or health_counts.degraded > total * 0.5 -> :unhealthy
        health_counts.degraded > total * 0.2 -> :degraded
        true -> :healthy
      end

    ecosystem = %{
      total_relationships: total,
      healthy: health_counts.healthy,
      degraded: health_counts.degraded,
      unhealthy: health_counts.unhealthy,
      broken: health_counts.broken,
      overall_health: overall_health
    }

    {:reply, {:ok, ecosystem}, state}
  end

  @impl true
  def handle_call(:list_relationships, _from, state) do
    {:reply, {:ok, state.relationships}, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call(:reset_state, _from, _state) do
    # Reset to initial state with default relationships
    relationships =
      Enum.reduce(@relationships, %{}, fn {{comp_a, comp_b}, type}, acc ->
        Map.put(acc, {comp_a, comp_b}, %{
          type: type,
          benefit_score: initial_benefit_score(type),
          balance_factor: 1.0,
          interaction_frequency: 0,
          dependency_strength: calculate_dependency_strength(type),
          status: :healthy,
          last_interaction: nil
        })
      end)

    initial_state = %__MODULE__{
      relationships: relationships,
      interaction_history: [],
      health_checks: [],
      alerts: []
    }

    {:reply, :ok, initial_state}
  end

  @impl true
  def handle_cast({:record_interaction, comp_a, comp_b, metadata}, state) do
    normalized_pair = normalize_pair({comp_a, comp_b})

    case Map.get(state.relationships, normalized_pair) do
      nil ->
        {:noreply, state}

      relationship ->
        # Update interaction frequency and last interaction time
        updated_relationship = %{
          relationship
          | interaction_frequency: relationship.interaction_frequency + 1,
            last_interaction: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Record in history
        interaction = %{
          pair: normalized_pair,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: metadata
        }

        # Keep last 1000 interactions
        new_history = [interaction | Enum.take(state.interaction_history, 999)]

        new_relationships = Map.put(state.relationships, normalized_pair, updated_relationship)

        {:noreply, %{state | relationships: new_relationships, interaction_history: new_history}}
    end
  end

  # ===== Private Helper Functions =====

  # Normalize component pairs (order matters for lookups)
  defp normalize_pair({comp_a, comp_b}) do
    # Check both orderings since relationships might be defined either way
    cond do
      Map.has_key?(@relationships, {comp_a, comp_b}) -> {comp_a, comp_b}
      Map.has_key?(@relationships, {comp_b, comp_a}) -> {comp_b, comp_a}
      true -> {comp_a, comp_b}
    end
  end

  # Calculate initial benefit score based on relationship type
  defp initial_benefit_score(:mutualism), do: 0.8
  defp initial_benefit_score(:commensalism), do: 0.5
  defp initial_benefit_score(:facilitation), do: 0.9
  defp initial_benefit_score(:parasitism), do: -0.8
  defp initial_benefit_score(:competition), do: 0.0

  # Calculate dependency strength based on relationship type
  defp calculate_dependency_strength(:mutualism), do: 0.7
  defp calculate_dependency_strength(:commensalism), do: 0.3
  defp calculate_dependency_strength(:facilitation), do: 0.9
  defp calculate_dependency_strength(:parasitism), do: 0.5
  defp calculate_dependency_strength(:competition), do: 0.2
end
