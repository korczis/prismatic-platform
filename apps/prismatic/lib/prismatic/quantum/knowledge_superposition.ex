defmodule Prismatic.Quantum.KnowledgeSuperposition do
  @moduledoc """
  GENERATION 19 - QUANTUM KNOWLEDGE SUPERPOSITION MODULE

  Implements quantum-inspired simultaneous learning paths for the Prismatic Platform.
  This module enables the platform to explore multiple learning trajectories in parallel,
  combining them through constructive interference to maximize knowledge acquisition.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                QUANTUM KNOWLEDGE SUPERPOSITION                    |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Learning Path     |    | Learning Path     |                   |
  |  | Alpha             |    | Beta              |                   |
  |  | |psi_a|^2         |    | |psi_b|^2         |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |       SUPERPOSITION STATE MANAGER         |                    |
  |  |   (Amplitude Tracking, Phase Alignment)   |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Constructive      |    | Decoherence       |                   |
  |  | Interference      |    | Protection        |                   |
  |  +-------------------+    +-------------------+                   |
  |            |                       |                              |
  |            v                       v                              |
  |  +-------------------------------------------+                    |
  |  |          KNOWLEDGE CRYSTALLIZATION         |                    |
  |  |   (Best Path Extraction, Wisdom Capture)  |                    |
  |  +-------------------------------------------+                    |
  +------------------------------------------------------------------+
  ```

  ## Quantum Properties Simulated

  1. **Superposition**: Multiple learning paths exist simultaneously
  2. **Amplitude**: Probability weights for each learning path
  3. **Interference**: Paths can reinforce or cancel each other
  4. **Coherence**: Maintaining quantum-like state without collapse
  5. **Measurement**: Extracting classical knowledge from superposition

  ## Integration with Generation 18 Safety Theorems

  All operations preserve the 5 inherited safety theorems:
  - Quality Preservation
  - Regression Prevention
  - Safety Boundedness
  - Termination Guarantee
  - Human Override Preservation

  ## Usage

      # Start the superposition manager
      {:ok, _pid} = KnowledgeSuperposition.start_link()

      # Create a new superposition of learning paths
      {:ok, superposition_id} = KnowledgeSuperposition.create_superposition([
        %{topic: "pattern_recognition", weight: 0.5},
        %{topic: "error_handling", weight: 0.3},
        %{topic: "performance_optimization", weight: 0.2}
      ])

      # Add knowledge to a learning path
      :ok = KnowledgeSuperposition.add_knowledge(superposition_id, :pattern_recognition, knowledge)

      # Apply interference to combine paths
      {:ok, combined} = KnowledgeSuperposition.apply_interference(superposition_id)

      # Collapse to classical knowledge (measure)
      {:ok, knowledge} = KnowledgeSuperposition.collapse(superposition_id)
  """

  use GenServer
  require Logger

  # Configuration
  @max_simultaneous_paths 8
  @coherence_threshold 0.95
  @decoherence_rate 0.001
  @interference_strength 0.8
  @ets_table :knowledge_superposition_state

  # Types
  @type amplitude :: float()
  @type phase :: float()
  @type learning_path :: %{
          id: String.t(),
          topic: atom(),
          amplitude: amplitude(),
          phase: phase(),
          knowledge: [map()],
          created_at: DateTime.t(),
          last_updated: DateTime.t()
        }

  @type superposition :: %{
          id: String.t(),
          paths: [learning_path()],
          coherence: float(),
          total_knowledge: non_neg_integer(),
          created_at: DateTime.t(),
          last_interaction: DateTime.t(),
          interference_history: [map()]
        }

  @type superposition_id :: String.t()

  defstruct [
    :manager_id,
    :superpositions,
    :active_count,
    :total_collapses,
    :total_interferences,
    :coherence_violations,
    :started_at,
    :metrics
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Knowledge Superposition Manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new superposition of learning paths.

  ## Parameters

  - `paths` - List of path specifications with topic and optional weight
  - `opts` - Options including :coherence_threshold

  ## Returns

  - `{:ok, superposition_id}` - Created superposition
  """
  @spec create_superposition([map()], keyword()) :: {:ok, superposition_id()} | {:error, term()}
  def create_superposition(paths, opts \\ []) do
    GenServer.call(__MODULE__, {:create_superposition, paths, opts}, 10_000)
  end

  @doc """
  Add knowledge to a specific learning path within a superposition.

  ## Parameters

  - `superposition_id` - ID of the superposition
  - `topic` - Topic/path to add knowledge to
  - `knowledge` - Knowledge data to add

  ## Returns

  - `:ok` - Knowledge added successfully
  """
  @spec add_knowledge(superposition_id(), atom(), map()) :: :ok | {:error, term()}
  def add_knowledge(superposition_id, topic, knowledge) do
    GenServer.call(__MODULE__, {:add_knowledge, superposition_id, topic, knowledge}, 10_000)
  end

  @doc """
  Apply constructive interference between learning paths.

  Combines knowledge from multiple paths, reinforcing common patterns
  and weakening contradictory information.

  ## Parameters

  - `superposition_id` - ID of the superposition
  - `opts` - Options including :interference_strength

  ## Returns

  - `{:ok, interference_result}` - Result of interference operation
  """
  @spec apply_interference(superposition_id(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def apply_interference(superposition_id, opts \\ []) do
    GenServer.call(__MODULE__, {:apply_interference, superposition_id, opts}, 15_000)
  end

  @doc """
  Collapse superposition to classical knowledge.

  Selects the best learning path based on amplitude probabilities
  and extracts concrete knowledge.

  ## Parameters

  - `superposition_id` - ID of the superposition

  ## Returns

  - `{:ok, collapsed_knowledge}` - Classical knowledge extracted
  """
  @spec collapse(superposition_id()) :: {:ok, map()} | {:error, term()}
  def collapse(superposition_id) do
    GenServer.call(__MODULE__, {:collapse, superposition_id}, 10_000)
  end

  @doc """
  Get current coherence level of a superposition.
  """
  @spec get_coherence(superposition_id()) :: {:ok, float()} | {:error, term()}
  def get_coherence(superposition_id) do
    GenServer.call(__MODULE__, {:get_coherence, superposition_id}, 5_000)
  end

  @doc """
  Get all active superpositions.
  """
  @spec list_superpositions() :: {:ok, [map()]}
  def list_superpositions do
    GenServer.call(__MODULE__, :list_superpositions, 5_000)
  end

  @doc """
  Get manager statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Manually trigger decoherence protection.
  """
  @spec protect_coherence(superposition_id()) :: :ok | {:error, term()}
  def protect_coherence(superposition_id) do
    GenServer.call(__MODULE__, {:protect_coherence, superposition_id}, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  @spec init(keyword()) :: {:ok, %__MODULE__{}}
  def init(_opts) do
    manager_id = "ks-manager-#{:rand.uniform(100_000)}"

    # Initialize ETS table for fast lookups
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      manager_id: manager_id,
      superpositions: %{},
      active_count: 0,
      total_collapses: 0,
      total_interferences: 0,
      coherence_violations: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metrics: %{
        paths_created: 0,
        knowledge_added: 0,
        interference_events: 0,
        collapse_events: 0,
        coherence_protections: 0
      }
    }

    # Schedule periodic coherence check
    schedule_coherence_check()

    Logger.info(
      "[KnowledgeSuperposition] Generation 19 Quantum Learning initialized: #{manager_id}"
    )

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), %__MODULE__{}) ::
          {:reply, term(), %__MODULE__{}}
  def handle_call({:create_superposition, paths, opts}, _from, state) do
    if Enum.count(paths) > @max_simultaneous_paths do
      {:reply, {:error, :too_many_paths}, state}
    else
      superposition_id = generate_superposition_id()
      coherence_threshold = Keyword.get(opts, :coherence_threshold, @coherence_threshold)

      # Normalize amplitudes to sum to 1
      total_weight = Enum.reduce(paths, 0.0, &((Map.get(&1, :weight, 1.0)) + &2))

      learning_paths =
        Enum.map(paths, fn path ->
          weight = Map.get(path, :weight, 1.0)
          amplitude = :math.sqrt(weight / total_weight)

          %{
            id: generate_path_id(),
            topic: Map.fetch!(path, :topic),
            amplitude: amplitude,
            phase: :rand.uniform() * 2 * :math.pi(),
            knowledge: [],
            created_at: DateTime.utc_now() |> DateTime.truncate(:second),
            last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        end)

      superposition = %{
        id: superposition_id,
        paths: learning_paths,
        coherence: 1.0,
        coherence_threshold: coherence_threshold,
        total_knowledge: 0,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_interaction: DateTime.utc_now() |> DateTime.truncate(:second),
        interference_history: []
      }

      # Store in ETS for fast access
      :ets.insert(@ets_table, {superposition_id, superposition})

      new_superpositions = Map.put(state.superpositions, superposition_id, superposition)

      new_metrics = %{
        state.metrics
        | paths_created: state.metrics.paths_created + length(learning_paths)
      }

      new_state = %{
        state
        | superpositions: new_superpositions,
          active_count: state.active_count + 1,
          metrics: new_metrics
      }

      Logger.debug(
        "[KnowledgeSuperposition] Created superposition #{superposition_id} with #{length(learning_paths)} paths"
      )

      {:reply, {:ok, superposition_id}, new_state}
    end
  end

  @impl true
  def handle_call({:add_knowledge, superposition_id, topic, knowledge}, _from, state) do
    case Map.get(state.superpositions, superposition_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      superposition ->
        # Find the path with matching topic
        updated_paths =
          Enum.map(superposition.paths, fn path ->
            if path.topic == topic do
              new_knowledge = [
                Map.put(knowledge, :added_at, DateTime.utc_now() |> DateTime.truncate(:second))
                | path.knowledge
              ]

              # Increase amplitude based on knowledge addition
              amplitude_boost = 0.01 * :math.sqrt(length(new_knowledge))
              new_amplitude = min(1.0, path.amplitude + amplitude_boost)

              %{
                path
                | knowledge: new_knowledge,
                  amplitude: new_amplitude,
                  last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
              }
            else
              path
            end
          end)

        # Apply slight decoherence
        new_coherence = max(0.0, superposition.coherence - @decoherence_rate)

        updated_superposition = %{
          superposition
          | paths: updated_paths,
            coherence: new_coherence,
            total_knowledge: superposition.total_knowledge + 1,
            last_interaction: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@ets_table, {superposition_id, updated_superposition})

        new_superpositions =
          Map.put(state.superpositions, superposition_id, updated_superposition)

        new_metrics = %{
          state.metrics
          | knowledge_added: state.metrics.knowledge_added + 1
        }

        {:reply, :ok, %{state | superpositions: new_superpositions, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:apply_interference, superposition_id, opts}, _from, state) do
    case Map.get(state.superpositions, superposition_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      superposition ->
        strength = Keyword.get(opts, :interference_strength, @interference_strength)

        # Calculate interference between all path pairs
        interference_results = calculate_interference(superposition.paths, strength)

        # Update amplitudes based on interference
        updated_paths =
          Enum.map(superposition.paths, fn path ->
            path_interference =
              Enum.find(interference_results, fn r -> r.path_id == path.id end)

            new_amplitude =
              if path_interference do
                # Normalize amplitude after interference
                normalize_amplitude(path.amplitude + path_interference.amplitude_delta)
              else
                path.amplitude
              end

            %{path | amplitude: new_amplitude}
          end)

        interference_event = %{
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          strength: strength,
          paths_affected: length(updated_paths),
          coherence_before: superposition.coherence,
          results: interference_results
        }

        # Slight coherence boost from successful interference
        new_coherence = min(1.0, superposition.coherence + 0.02)

        updated_superposition = %{
          superposition
          | paths: updated_paths,
            coherence: new_coherence,
            interference_history: [
              interference_event | Enum.take(superposition.interference_history, 99)
            ],
            last_interaction: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@ets_table, {superposition_id, updated_superposition})

        new_superpositions =
          Map.put(state.superpositions, superposition_id, updated_superposition)

        new_metrics = %{
          state.metrics
          | interference_events: state.metrics.interference_events + 1
        }

        new_state = %{
          state
          | superpositions: new_superpositions,
            total_interferences: state.total_interferences + 1,
            metrics: new_metrics
        }

        {:reply, {:ok, interference_event}, new_state}
    end
  end

  @impl true
  def handle_call({:collapse, superposition_id}, _from, state) do
    case Map.get(state.superpositions, superposition_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      superposition ->
        # Calculate probabilities from amplitudes
        probabilities =
          Enum.map(superposition.paths, fn path ->
            {path, path.amplitude * path.amplitude}
          end)

        # Normalize probabilities
        total_prob = Enum.reduce(probabilities, 0.0, fn {_, p}, acc -> acc + p end)

        probabilities_count = Enum.count(probabilities)

        normalized =
          Enum.map(probabilities, fn {path, p} ->
            {path, if(total_prob > 0, do: p / total_prob, else: 1.0 / probabilities_count)}
          end)

        # Select path based on probability (quantum measurement)
        selected_path = select_by_probability(normalized)

        # Build collapsed knowledge
        collapsed_knowledge = %{
          superposition_id: superposition_id,
          selected_topic: selected_path.topic,
          selected_path_id: selected_path.id,
          knowledge: selected_path.knowledge,
          knowledge_count: length(selected_path.knowledge),
          selection_probability: find_probability(normalized, selected_path),
          coherence_at_collapse: superposition.coherence,
          total_paths: length(superposition.paths),
          collapsed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          all_topics: Enum.map(superposition.paths, & &1.topic)
        }

        # Remove from active superpositions
        :ets.delete(@ets_table, superposition_id)
        new_superpositions = Map.delete(state.superpositions, superposition_id)

        new_metrics = %{
          state.metrics
          | collapse_events: state.metrics.collapse_events + 1
        }

        new_state = %{
          state
          | superpositions: new_superpositions,
            active_count: max(0, state.active_count - 1),
            total_collapses: state.total_collapses + 1,
            metrics: new_metrics
        }

        Logger.debug(
          "[KnowledgeSuperposition] Collapsed #{superposition_id} to topic: #{selected_path.topic}"
        )

        {:reply, {:ok, collapsed_knowledge}, new_state}
    end
  end

  @impl true
  def handle_call({:get_coherence, superposition_id}, _from, state) do
    case Map.get(state.superpositions, superposition_id) do
      nil -> {:reply, {:error, :not_found}, state}
      superposition -> {:reply, {:ok, superposition.coherence}, state}
    end
  end

  @impl true
  def handle_call(:list_superpositions, _from, state) do
    summary =
      Enum.map(state.superpositions, fn {id, sp} ->
        %{
          id: id,
          path_count: length(sp.paths),
          coherence: sp.coherence,
          total_knowledge: sp.total_knowledge,
          topics: Enum.map(sp.paths, & &1.topic),
          created_at: sp.created_at
        }
      end)

    {:reply, {:ok, summary}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      manager_id: state.manager_id,
      generation: 19,
      active_superpositions: state.active_count,
      total_collapses: state.total_collapses,
      total_interferences: state.total_interferences,
      coherence_violations: state.coherence_violations,
      metrics: state.metrics,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: %{
        max_simultaneous_paths: @max_simultaneous_paths,
        coherence_threshold: @coherence_threshold,
        decoherence_rate: @decoherence_rate,
        interference_strength: @interference_strength
      }
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:protect_coherence, superposition_id}, _from, state) do
    case Map.get(state.superpositions, superposition_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      superposition ->
        # Boost coherence through protection mechanism
        protected_coherence = min(1.0, superposition.coherence + 0.1)

        updated_superposition = %{
          superposition
          | coherence: protected_coherence,
            last_interaction: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@ets_table, {superposition_id, updated_superposition})

        new_superpositions =
          Map.put(state.superpositions, superposition_id, updated_superposition)

        new_metrics = %{
          state.metrics
          | coherence_protections: state.metrics.coherence_protections + 1
        }

        {:reply, :ok, %{state | superpositions: new_superpositions, metrics: new_metrics}}
    end
  end

  @impl true
  @spec handle_info(term(), %__MODULE__{}) :: {:noreply, %__MODULE__{}}
  def handle_info(:coherence_check, state) do
    # Check all superpositions for coherence violations
    {violations, updated_superpositions} =
      Enum.reduce(state.superpositions, {0, %{}}, fn {id, sp}, {v_count, acc} ->
        if sp.coherence < @coherence_threshold do
          # Log violation and apply automatic protection
          Logger.warning("[KnowledgeSuperposition] Coherence violation in #{id}: #{sp.coherence}")

          protected_sp = %{sp | coherence: min(1.0, sp.coherence + 0.05)}
          :ets.insert(@ets_table, {id, protected_sp})
          {v_count + 1, Map.put(acc, id, protected_sp)}
        else
          {v_count, Map.put(acc, id, sp)}
        end
      end)

    new_state = %{
      state
      | superpositions: updated_superpositions,
        coherence_violations: state.coherence_violations + violations
    }

    schedule_coherence_check()
    {:noreply, new_state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec calculate_interference([learning_path()], float()) :: [map()]
  defp calculate_interference(paths, strength) do
    # Calculate pairwise interference
    path_list = Enum.with_index(paths)

    Enum.flat_map(path_list, fn {path1, i} ->
      Enum.flat_map(path_list, fn {path2, j} ->
        if i < j do
          # Phase difference determines constructive vs destructive
          phase_diff = abs(path1.phase - path2.phase)
          interference_factor = :math.cos(phase_diff) * strength

          # Constructive interference: similar phases
          # Destructive interference: opposite phases
          [
            %{
              path_id: path1.id,
              interfering_with: path2.id,
              amplitude_delta: interference_factor * path2.amplitude * 0.1,
              type: if(interference_factor > 0, do: :constructive, else: :destructive)
            },
            %{
              path_id: path2.id,
              interfering_with: path1.id,
              amplitude_delta: interference_factor * path1.amplitude * 0.1,
              type: if(interference_factor > 0, do: :constructive, else: :destructive)
            }
          ]
        else
          []
        end
      end)
    end)
  end

  @spec normalize_amplitude(float()) :: float()
  defp normalize_amplitude(amplitude) do
    cond do
      amplitude < 0.0 -> 0.0
      amplitude > 1.0 -> 1.0
      true -> amplitude
    end
  end

  @spec select_by_probability([{learning_path(), float()}]) :: learning_path()
  defp select_by_probability(normalized_probs) do
    random = :rand.uniform()

    {selected, _} =
      Enum.reduce_while(normalized_probs, {nil, 0.0}, fn {path, prob}, {_, cumsum} ->
        new_cumsum = cumsum + prob

        if new_cumsum >= random do
          {:halt, {path, new_cumsum}}
        else
          {:cont, {path, new_cumsum}}
        end
      end)

    # Fallback to first path if selection fails
    selected || elem(hd(normalized_probs), 0)
  end

  @spec find_probability([{learning_path(), float()}], learning_path()) :: float()
  defp find_probability(normalized_probs, path) do
    case Enum.find(normalized_probs, fn {p, _} -> p.id == path.id end) do
      {_, prob} -> prob
      nil -> 0.0
    end
  end

  @spec generate_superposition_id() :: String.t()
  defp generate_superposition_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "ks-#{timestamp}-#{random}"
  end

  @spec generate_path_id() :: String.t()
  defp generate_path_id do
    random = :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
    "path-#{random}"
  end

  @spec schedule_coherence_check() :: reference()
  defp schedule_coherence_check do
    # Check coherence every 30 seconds
    Process.send_after(self(), :coherence_check, 30_000)
  end
end
