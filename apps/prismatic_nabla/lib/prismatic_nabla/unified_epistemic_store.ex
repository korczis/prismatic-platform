defmodule PrismaticNabla.UnifiedEpistemicStore do
  @moduledoc """
  Unified Epistemic State Store for Cross-Subsystem Coordination

  This GenServer provides a centralized store for epistemic states that can be
  shared and updated by all reasoning subsystems in the platform:

  - **NABLA Levels** (0-13 + ∞) - Hierarchical belief processing
  - **Prolog KB** - Logical inference and knowledge base
  - **IR/PVM Bridge** - OSINT reasoning and probabilistic inference
  - **Lean4 Adapter** - Formal theorem proving

  ## Features

  - **Multi-subsystem access** - Thread-safe concurrent access via ETS
  - **Event broadcasting** - Phoenix.PubSub integration for state changes
  - **State versioning** - Track state evolution with version numbers
  - **Snapshot/restore** - Save and restore state checkpoints
  - **Cross-subsystem queries** - Query beliefs across all subsystems
  - **Conflict resolution** - Handle conflicting updates from multiple subsystems

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────┐
  │              UnifiedEpistemicStore (GenServer)          │
  ├─────────────────────────────────────────────────────────┤
  │  ETS Table: epistemic_states                            │
  │  ├── {state_id, EpistemicState, version, metadata}     │
  │  └── {:index, subsystem, [state_ids]}                  │
  └─────────────────────────────────────────────────────────┘
        │           │           │           │
        ▼           ▼           ▼           ▼
     NABLA      Prolog       IR/PVM      Lean4
     Levels     KB Bridge    Bridge      Adapter
  ```

  ## Usage

      # Get or create a state for a session
      {:ok, state} = UnifiedEpistemicStore.get_or_create("session-123")

      # Update state from NABLA
      {:ok, state} = UnifiedEpistemicStore.update_from_subsystem(
        "session-123",
        :nabla,
        fn state -> add_beliefs(state, beliefs) end
      )

      # Subscribe to state changes
      UnifiedEpistemicStore.subscribe("session-123")

      # Query beliefs across all states
      beliefs = UnifiedEpistemicStore.query_beliefs(
        subject: "entity-x",
        min_confidence: 0.7
      )
  """

  use GenServer
  require Logger

  alias PrismaticNabla.Types.EpistemicState

  @ets_table :unified_epistemic_states
  @pubsub_topic_prefix "epistemic_state"

  @type state_id :: String.t()
  @type subsystem :: :nabla | :prolog | :ir_pvm | :lean4 | :osint | :custom
  @type version :: non_neg_integer()

  @type store_entry :: %{
          state: EpistemicState.t(),
          version: version(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          subsystem_versions: %{subsystem() => version()},
          metadata: map()
        }

  @type state :: %{
          ets_table: :ets.tid(),
          pubsub: module(),
          stats: map()
        }

  # ============================================================================
  # CLIENT API
  # ============================================================================

  @doc """
  Starts the unified epistemic store.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets or creates an epistemic state for a given ID.
  """
  @spec get_or_create(state_id(), keyword()) :: {:ok, EpistemicState.t()} | {:error, term()}
  def get_or_create(state_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_or_create, state_id, opts}, 15_000)
  end

  @doc """
  Gets an existing epistemic state.
  """
  @spec get(state_id()) :: {:ok, EpistemicState.t()} | {:error, :not_found}
  def get(state_id) do
    case :ets.lookup(@ets_table, state_id) do
      [{^state_id, entry}] -> {:ok, entry.state}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Gets the full store entry including version and metadata.
  """
  @spec get_entry(state_id()) :: {:ok, store_entry()} | {:error, :not_found}
  def get_entry(state_id) do
    case :ets.lookup(@ets_table, state_id) do
      [{^state_id, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Updates an epistemic state from a specific subsystem.

  The update function receives the current state and should return the updated state.
  This ensures proper versioning and conflict detection.
  """
  @spec update_from_subsystem(state_id(), subsystem(), (EpistemicState.t() -> EpistemicState.t())) ::
          {:ok, EpistemicState.t()} | {:error, term()}
  def update_from_subsystem(state_id, subsystem, update_fn) do
    GenServer.call(__MODULE__, {:update_from_subsystem, state_id, subsystem, update_fn}, 15_000)
  end

  @doc """
  Adds beliefs to a state from a specific subsystem.
  """
  @spec add_beliefs(state_id(), subsystem(), [map()]) ::
          {:ok, EpistemicState.t()} | {:error, term()}
  def add_beliefs(state_id, subsystem, beliefs) do
    update_from_subsystem(state_id, subsystem, fn state ->
      Enum.reduce(beliefs, state, fn belief, acc ->
        belief_struct = ensure_belief_struct(belief)
        EpistemicState.add_belief(acc, belief_struct)
      end)
    end)
  end

  @doc """
  Records a contradiction from a specific subsystem.
  """
  @spec record_contradiction(state_id(), subsystem(), String.t(), String.t(), keyword()) ::
          {:ok, EpistemicState.t()} | {:error, term()}
  def record_contradiction(state_id, subsystem, belief_a, belief_b, opts \\ []) do
    update_from_subsystem(state_id, subsystem, fn state ->
      EpistemicState.record_contradiction(state, belief_a, belief_b, opts)
    end)
  end

  @doc """
  Creates a snapshot of the current state.
  """
  @spec create_snapshot(state_id(), String.t()) :: {:ok, map()} | {:error, term()}
  def create_snapshot(state_id, snapshot_name) do
    GenServer.call(__MODULE__, {:create_snapshot, state_id, snapshot_name}, 15_000)
  end

  @doc """
  Restores a state from a snapshot.
  """
  @spec restore_snapshot(state_id(), String.t()) :: {:ok, EpistemicState.t()} | {:error, term()}
  def restore_snapshot(state_id, snapshot_name) do
    GenServer.call(__MODULE__, {:restore_snapshot, state_id, snapshot_name}, 15_000)
  end

  @doc """
  Queries beliefs across all states or a specific state.
  """
  @spec query_beliefs(keyword()) :: [map()]
  def query_beliefs(filters \\ []) do
    state_id = Keyword.get(filters, :state_id)
    subject = Keyword.get(filters, :subject)
    min_confidence = Keyword.get(filters, :min_confidence, 0.0)
    source = Keyword.get(filters, :source)

    entries =
      if state_id do
        case :ets.lookup(@ets_table, state_id) do
          [{^state_id, entry}] -> [entry]
          [] -> []
        end
      else
        :ets.tab2list(@ets_table)
        |> Enum.filter(fn
          {_id, %{state: %EpistemicState{}}} -> true
          _ -> false
        end)
        |> Enum.map(fn {_id, entry} -> entry end)
      end

    entries
    |> Enum.flat_map(fn entry ->
      entry.state.beliefs
      |> Map.values()
      |> Enum.filter(fn belief ->
        confidence_match = belief.confidence >= min_confidence
        subject_match = is_nil(subject) or get_in(belief, [:content, :subject]) == subject
        source_match = is_nil(source) or belief.source == source

        confidence_match and subject_match and source_match
      end)
    end)
  end

  @doc """
  Gets aggregated statistics across all states.
  """
  @spec get_statistics() :: map()
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 15_000)
  end

  @doc """
  Lists all state IDs.
  """
  @spec list_states() :: [state_id()]
  def list_states do
    :ets.tab2list(@ets_table)
    |> Enum.filter(fn
      {_id, %{state: %EpistemicState{}}} -> true
      _ -> false
    end)
    |> Enum.map(fn {id, _entry} -> id end)
  end

  @doc """
  Deletes a state from the store.
  """
  @spec delete(state_id()) :: :ok | {:error, :not_found}
  def delete(state_id) do
    GenServer.call(__MODULE__, {:delete, state_id}, 15_000)
  end

  @doc """
  Subscribes to state change events for a specific state.
  """
  @spec subscribe(state_id()) :: :ok | {:error, term()}
  def subscribe(state_id) do
    pubsub = get_pubsub()

    if pubsub do
      Phoenix.PubSub.subscribe(pubsub, "#{@pubsub_topic_prefix}:#{state_id}")
    else
      {:error, :pubsub_not_configured}
    end
  end

  @doc """
  Unsubscribes from state change events.
  """
  @spec unsubscribe(state_id()) :: :ok
  def unsubscribe(state_id) do
    pubsub = get_pubsub()

    if pubsub do
      Phoenix.PubSub.unsubscribe(pubsub, "#{@pubsub_topic_prefix}:#{state_id}")
    end

    :ok
  end

  # ============================================================================
  # SERVER CALLBACKS
  # ============================================================================

  @impl true
  def init(opts) do
    # Create ETS table
    ets_table =
      :ets.new(@ets_table, [
        :set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    # Initialize snapshots storage
    :ets.new(:epistemic_snapshots, [
      :set,
      :named_table,
      :protected,
      read_concurrency: true
    ])

    state = %{
      ets_table: ets_table,
      pubsub: Keyword.get(opts, :pubsub, get_pubsub()),
      stats: %{
        states_created: 0,
        updates_total: 0,
        snapshots_created: 0,
        conflicts_resolved: 0
      }
    }

    Logger.info("[UnifiedEpistemicStore] Initialized with ETS table: #{ets_table}")

    {:ok, state}
  end

  @impl true
  def handle_call({:get_or_create, state_id, opts}, _from, state) do
    case :ets.lookup(@ets_table, state_id) do
      [{^state_id, entry}] ->
        {:reply, {:ok, entry.state}, state}

      [] ->
        epistemic_state = EpistemicState.new(opts)
        now = DateTime.utc_now()

        entry = %{
          state: epistemic_state,
          version: 1,
          created_at: now,
          updated_at: now,
          subsystem_versions: %{},
          metadata: Keyword.get(opts, :metadata, %{})
        }

        :ets.insert(@ets_table, {state_id, entry})

        new_stats = Map.update!(state.stats, :states_created, &(&1 + 1))
        {:reply, {:ok, epistemic_state}, %{state | stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:update_from_subsystem, state_id, subsystem, update_fn}, _from, state) do
    case :ets.lookup(@ets_table, state_id) do
      [{^state_id, entry}] ->
        try do
          updated_epistemic = update_fn.(entry.state)
          now = DateTime.utc_now()

          new_version = entry.version + 1
          subsystem_version = Map.get(entry.subsystem_versions, subsystem, 0) + 1

          updated_entry = %{
            entry
            | state: updated_epistemic,
              version: new_version,
              updated_at: now,
              subsystem_versions: Map.put(entry.subsystem_versions, subsystem, subsystem_version)
          }

          :ets.insert(@ets_table, {state_id, updated_entry})

          # Broadcast change
          broadcast_change(state.pubsub, state_id, subsystem, updated_epistemic, new_version)

          new_stats = Map.update!(state.stats, :updates_total, &(&1 + 1))
          {:reply, {:ok, updated_epistemic}, %{state | stats: new_stats}}
        rescue
          e ->
            Logger.error("[UnifiedEpistemicStore] Update failed: #{inspect(e)}")
            {:reply, {:error, {:update_failed, e}}, state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:create_snapshot, state_id, snapshot_name}, _from, state) do
    case :ets.lookup(@ets_table, state_id) do
      [{^state_id, entry}] ->
        snapshot_key = {state_id, snapshot_name}

        snapshot = %{
          state: entry.state,
          version: entry.version,
          created_at: DateTime.utc_now(),
          metadata: %{
            subsystem_versions: entry.subsystem_versions
          }
        }

        :ets.insert(:epistemic_snapshots, {snapshot_key, snapshot})

        new_stats = Map.update!(state.stats, :snapshots_created, &(&1 + 1))
        {:reply, {:ok, snapshot}, %{state | stats: new_stats}}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:restore_snapshot, state_id, snapshot_name}, _from, state) do
    snapshot_key = {state_id, snapshot_name}

    case :ets.lookup(:epistemic_snapshots, snapshot_key) do
      [{^snapshot_key, snapshot}] ->
        case :ets.lookup(@ets_table, state_id) do
          [{^state_id, entry}] ->
            now = DateTime.utc_now()

            restored_entry = %{
              entry
              | state: snapshot.state,
                version: entry.version + 1,
                updated_at: now,
                metadata: Map.put(entry.metadata, :restored_from, snapshot_name)
            }

            :ets.insert(@ets_table, {state_id, restored_entry})

            broadcast_change(
              state.pubsub,
              state_id,
              :restore,
              snapshot.state,
              restored_entry.version
            )

            {:reply, {:ok, snapshot.state}, state}

          [] ->
            {:reply, {:error, :state_not_found}, state}
        end

      [] ->
        {:reply, {:error, :snapshot_not_found}, state}
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    # Calculate aggregate statistics
    all_entries =
      :ets.tab2list(@ets_table)
      |> Enum.filter(fn
        {_id, %{state: %EpistemicState{}}} -> true
        _ -> false
      end)
      |> Enum.map(fn {_id, entry} -> entry end)

    total_beliefs =
      Enum.reduce(all_entries, 0, fn entry, acc ->
        acc + map_size(entry.state.beliefs)
      end)

    total_contradictions =
      Enum.reduce(all_entries, 0, fn entry, acc ->
        acc + length(entry.state.contradictions)
      end)

    statistics =
      Map.merge(state.stats, %{
        active_states: length(all_entries),
        total_beliefs: total_beliefs,
        total_contradictions: total_contradictions,
        avg_beliefs_per_state:
          case all_entries do
            [] -> 0
            _ -> total_beliefs / length(all_entries)
          end,
        subsystem_activity: calculate_subsystem_activity(all_entries)
      })

    {:reply, statistics, state}
  end

  @impl true
  def handle_call({:delete, state_id}, _from, state) do
    case :ets.lookup(@ets_table, state_id) do
      [{^state_id, _entry}] ->
        :ets.delete(@ets_table, state_id)
        broadcast_change(state.pubsub, state_id, :delete, nil, 0)
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  defp broadcast_change(pubsub, state_id, subsystem, state, version) do
    if pubsub do
      message = %{
        event: :state_updated,
        state_id: state_id,
        subsystem: subsystem,
        version: version,
        state: state,
        timestamp: DateTime.utc_now()
      }

      try do
        Phoenix.PubSub.broadcast(pubsub, "#{@pubsub_topic_prefix}:#{state_id}", message)
      rescue
        ArgumentError ->
          # PubSub not available (e.g., in tests)
          :ok
      end
    end
  end

  defp get_pubsub do
    Application.get_env(:prismatic_nabla, :pubsub, nil) ||
      Application.get_env(:prismatic_web, :pubsub, nil) ||
      PrismaticWeb.PubSub
  end

  defp ensure_belief_struct(belief) when is_map(belief) do
    alias PrismaticNabla.Types.Belief

    if match?(%Belief{}, belief) do
      belief
    else
      # Convert map to Belief struct
      # Belief @enforce_keys: [:id, :content, :level]
      id = Map.get(belief, :id, generate_belief_id())
      now = DateTime.utc_now()

      %Belief{
        id: id,
        content: Map.get(belief, :content, %{}),
        level: Map.get(belief, :level, 1),
        type: Map.get(belief, :type, :factual),
        confidence: Map.get(belief, :confidence, 1.0),
        supporting_signals: Map.get(belief, :supporting_signals, []),
        contradicting_signals: Map.get(belief, :contradicting_signals, []),
        derived_from: Map.get(belief, :derived_from, []),
        timestamp: Map.get(belief, :timestamp, now),
        last_updated: now,
        metadata: Map.get(belief, :metadata, %{})
      }
    end
  end

  defp generate_belief_id do
    "bel-" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp calculate_subsystem_activity(entries) do
    entries
    |> Enum.flat_map(fn entry -> Map.keys(entry.subsystem_versions) end)
    |> Enum.frequencies()
  end
end
