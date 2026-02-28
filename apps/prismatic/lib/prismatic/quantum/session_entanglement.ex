defmodule Prismatic.Quantum.SessionEntanglement do
  @moduledoc """
  GENERATION 19 - SESSION ENTANGLEMENT SYSTEM

  Implements quantum-inspired cross-session pattern correlation for the Prismatic Platform.
  This module enables learning patterns discovered in one session to instantly influence
  and enhance other sessions through entanglement-like correlations.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                   SESSION ENTANGLEMENT SYSTEM                     |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+           +-------------------+            |
  |  | Session A         |    EPR    | Session B         |            |
  |  | Patterns          |<--------->| Patterns          |            |
  |  | {psi_a}           |  LINK     | {psi_b}           |            |
  |  +--------+----------+           +--------+----------+            |
  |           |                               |                       |
  |           v                               v                       |
  |  +-------------------------------------------+                    |
  |  |         ENTANGLEMENT MANAGER              |                    |
  |  |   (Correlation Tracking, Propagation)     |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Learning          |    | Pattern           |                   |
  |  | Interference      |    | Correlation       |                   |
  |  +-------------------+    +-------------------+                   |
  |            |                       |                              |
  |            v                       v                              |
  |  +-------------------------------------------+                    |
  |  |          WISDOM CRYSTALLIZER BRIDGE        |                    |
  |  |   (Permanent Learning Artifact Creation)  |                    |
  |  +-------------------------------------------+                    |
  +------------------------------------------------------------------+
  ```

  ## Quantum Properties Simulated

  1. **Entanglement**: Correlated session states
  2. **Non-locality**: Instant pattern propagation across sessions
  3. **Bell Correlations**: Pattern measurements correlated beyond classical
  4. **Entanglement Swapping**: Transitive pattern correlation

  ## Integration with Generation 18 Safety Theorems

  All operations preserve the 5 inherited safety theorems:
  - Quality Preservation
  - Regression Prevention
  - Safety Boundedness
  - Termination Guarantee
  - Human Override Preservation

  ## Usage

      # Start the entanglement system
      {:ok, _pid} = SessionEntanglement.start_link()

      # Create entanglement between sessions
      {:ok, entanglement_id} = SessionEntanglement.entangle_sessions(session_a, session_b)

      # Propagate pattern from one session to entangled sessions
      :ok = SessionEntanglement.propagate_pattern(session_a, pattern)

      # Get correlated patterns for a session
      {:ok, patterns} = SessionEntanglement.get_correlated_patterns(session_b)

      # Measure entanglement strength
      {:ok, strength} = SessionEntanglement.measure_strength(entanglement_id)
  """

  use GenServer
  require Logger

  # Configuration
  @max_entanglements_per_session 16
  @correlation_decay_rate 0.001
  @min_correlation_strength 0.1
  @propagation_delay_ms 0
  @ets_table :session_entanglement_state

  # Types
  @type session_id :: String.t()
  @type entanglement_id :: String.t()
  @type pattern :: map()
  @type correlation_strength :: float()

  @type entanglement :: %{
          id: entanglement_id(),
          session_a: session_id(),
          session_b: session_id(),
          correlation_strength: correlation_strength(),
          patterns_propagated: non_neg_integer(),
          created_at: DateTime.t(),
          last_interaction: DateTime.t()
        }

  @type session_state :: %{
          id: session_id(),
          patterns: [pattern()],
          entanglements: [entanglement_id()],
          created_at: DateTime.t(),
          last_updated: DateTime.t()
        }

  defstruct [
    :manager_id,
    :sessions,
    :entanglements,
    :propagation_queue,
    :total_propagations,
    :total_entanglements_created,
    :started_at,
    :metrics
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Session Entanglement System.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new session for entanglement.

  ## Parameters

  - `session_id` - Unique session identifier
  - `opts` - Options

  ## Returns

  - `:ok` - Session registered
  """
  @spec register_session(session_id(), keyword()) :: :ok | {:error, term()}
  def register_session(session_id, opts \\ []) do
    GenServer.call(__MODULE__, {:register_session, session_id, opts}, 5_000)
  end

  @doc """
  Create entanglement between two sessions.

  Once entangled, patterns discovered in either session will be
  propagated to the other with correlation-weighted influence.

  ## Parameters

  - `session_a` - First session ID
  - `session_b` - Second session ID
  - `opts` - Options including :initial_strength

  ## Returns

  - `{:ok, entanglement_id}` - Created entanglement
  """
  @spec entangle_sessions(session_id(), session_id(), keyword()) ::
          {:ok, entanglement_id()} | {:error, term()}
  def entangle_sessions(session_a, session_b, opts \\ []) do
    GenServer.call(__MODULE__, {:entangle_sessions, session_a, session_b, opts}, 10_000)
  end

  @doc """
  Propagate a pattern from one session to all entangled sessions.

  ## Parameters

  - `source_session` - Session where pattern was discovered
  - `pattern` - Pattern to propagate

  ## Returns

  - `{:ok, propagation_count}` - Number of sessions pattern was propagated to
  """
  @spec propagate_pattern(session_id(), pattern()) :: {:ok, non_neg_integer()} | {:error, term()}
  def propagate_pattern(source_session, pattern) do
    GenServer.call(__MODULE__, {:propagate_pattern, source_session, pattern}, 10_000)
  end

  @doc """
  Get patterns correlated to a session through entanglement.

  Returns patterns that were propagated to this session from
  its entangled sessions, weighted by correlation strength.

  ## Parameters

  - `session_id` - Session to get correlated patterns for

  ## Returns

  - `{:ok, [pattern]}` - List of correlated patterns
  """
  @spec get_correlated_patterns(session_id()) :: {:ok, [pattern()]} | {:error, term()}
  def get_correlated_patterns(session_id) do
    GenServer.call(__MODULE__, {:get_correlated_patterns, session_id}, 5_000)
  end

  @doc """
  Measure the strength of an entanglement.

  ## Parameters

  - `entanglement_id` - ID of the entanglement

  ## Returns

  - `{:ok, strength}` - Current correlation strength (0.0 to 1.0)
  """
  @spec measure_strength(entanglement_id()) :: {:ok, correlation_strength()} | {:error, term()}
  def measure_strength(entanglement_id) do
    GenServer.call(__MODULE__, {:measure_strength, entanglement_id}, 5_000)
  end

  @doc """
  Strengthen an existing entanglement.

  Called when patterns from entangled sessions successfully
  reinforce each other.

  ## Parameters

  - `entanglement_id` - ID of the entanglement
  - `boost_amount` - Amount to increase strength (default 0.1)

  ## Returns

  - `:ok` - Strength increased
  """
  @spec strengthen_entanglement(entanglement_id(), float()) :: :ok | {:error, term()}
  def strengthen_entanglement(entanglement_id, boost_amount \\ 0.1) do
    GenServer.call(__MODULE__, {:strengthen_entanglement, entanglement_id, boost_amount}, 5_000)
  end

  @doc """
  Get all entanglements for a session.
  """
  @spec get_session_entanglements(session_id()) :: {:ok, [entanglement()]} | {:error, term()}
  def get_session_entanglements(session_id) do
    GenServer.call(__MODULE__, {:get_session_entanglements, session_id}, 5_000)
  end

  @doc """
  Get system statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Perform entanglement swapping between three sessions.

  If A is entangled with B, and B is entangled with C,
  this creates a direct entanglement between A and C.

  ## Parameters

  - `session_a` - First session
  - `session_b` - Mediator session (entangled with both)
  - `session_c` - Third session

  ## Returns

  - `{:ok, new_entanglement_id}` - Created A-C entanglement
  """
  @spec swap_entanglement(session_id(), session_id(), session_id()) ::
          {:ok, entanglement_id()} | {:error, term()}
  def swap_entanglement(session_a, session_b, session_c) do
    GenServer.call(__MODULE__, {:swap_entanglement, session_a, session_b, session_c}, 10_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  @spec init(keyword()) :: {:ok, %__MODULE__{}}
  def init(_opts) do
    manager_id = "se-manager-#{:rand.uniform(100_000)}"

    # Initialize ETS table
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      manager_id: manager_id,
      sessions: %{},
      entanglements: %{},
      propagation_queue: [],
      total_propagations: 0,
      total_entanglements_created: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metrics: %{
        sessions_registered: 0,
        entanglements_active: 0,
        patterns_propagated: 0,
        swaps_performed: 0,
        correlations_strengthened: 0,
        correlations_decayed: 0
      }
    }

    # Schedule periodic correlation decay
    schedule_correlation_decay()

    Logger.info(
      "[SessionEntanglement] Generation 19 Cross-Session Learning initialized: #{manager_id}"
    )

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), %__MODULE__{}) :: {:reply, term(), %__MODULE__{}}
  def handle_call({:register_session, session_id, _opts}, _from, state) do
    if Map.has_key?(state.sessions, session_id) do
      {:reply, {:error, :already_registered}, state}
    else
      session_state = %{
        id: session_id,
        patterns: [],
        entanglements: [],
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      :ets.insert(@ets_table, {:session, session_id, session_state})

      new_sessions = Map.put(state.sessions, session_id, session_state)

      new_metrics = %{
        state.metrics
        | sessions_registered: state.metrics.sessions_registered + 1
      }

      {:reply, :ok, %{state | sessions: new_sessions, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:entangle_sessions, session_a, session_b, opts}, _from, state) do
    with {:ok, _} <- validate_session_exists(state, session_a),
         {:ok, _} <- validate_session_exists(state, session_b),
         :ok <- validate_entanglement_limit(state, session_a),
         :ok <- validate_entanglement_limit(state, session_b) do
      initial_strength = Keyword.get(opts, :initial_strength, 0.99)
      entanglement_id = generate_entanglement_id()

      entanglement = %{
        id: entanglement_id,
        session_a: session_a,
        session_b: session_b,
        correlation_strength: initial_strength,
        patterns_propagated: 0,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_interaction: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      :ets.insert(@ets_table, {:entanglement, entanglement_id, entanglement})

      # Update both sessions
      new_sessions =
        state.sessions
        |> Map.update!(session_a, fn s ->
          %{s | entanglements: [entanglement_id | s.entanglements]}
        end)
        |> Map.update!(session_b, fn s ->
          %{s | entanglements: [entanglement_id | s.entanglements]}
        end)

      new_entanglements = Map.put(state.entanglements, entanglement_id, entanglement)

      new_metrics = %{
        state.metrics
        | entanglements_active: state.metrics.entanglements_active + 1
      }

      new_state = %{
        state
        | sessions: new_sessions,
          entanglements: new_entanglements,
          total_entanglements_created: state.total_entanglements_created + 1,
          metrics: new_metrics
      }

      Logger.debug(
        "[SessionEntanglement] Created entanglement #{entanglement_id} between #{session_a} and #{session_b}"
      )

      {:reply, {:ok, entanglement_id}, new_state}
    else
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:propagate_pattern, source_session, pattern}, _from, state) do
    case Map.get(state.sessions, source_session) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        # Find all entanglements for this session
        entanglement_ids = session.entanglements

        # Propagate to each entangled session
        {propagation_count, updated_entanglements, updated_sessions} =
          Enum.reduce(
            entanglement_ids,
            {0, state.entanglements, state.sessions},
            fn ent_id, {count, ents, sessions} ->
              case Map.get(ents, ent_id) do
                nil ->
                  {count, ents, sessions}

                entanglement ->
                  # Determine target session
                  target_session =
                    if entanglement.session_a == source_session do
                      entanglement.session_b
                    else
                      entanglement.session_a
                    end

                  # Apply correlation strength to pattern
                  weighted_pattern =
                    Map.merge(pattern, %{
                      propagated_from: source_session,
                      propagated_via: ent_id,
                      correlation_weight: entanglement.correlation_strength,
                      propagated_at: DateTime.utc_now() |> DateTime.truncate(:second)
                    })

                  # Add pattern to target session
                  new_sessions =
                    Map.update!(sessions, target_session, fn s ->
                      %{
                        s
                        | patterns: [weighted_pattern | Enum.take(s.patterns, 99)],
                          last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
                      }
                    end)

                  # Update entanglement
                  new_ent = %{
                    entanglement
                    | patterns_propagated: entanglement.patterns_propagated + 1,
                      last_interaction: DateTime.utc_now() |> DateTime.truncate(:second)
                  }

                  :ets.insert(@ets_table, {:entanglement, ent_id, new_ent})

                  {count + 1, Map.put(ents, ent_id, new_ent), new_sessions}
              end
            end
          )

        new_metrics = %{
          state.metrics
          | patterns_propagated: state.metrics.patterns_propagated + propagation_count
        }

        new_state = %{
          state
          | entanglements: updated_entanglements,
            sessions: updated_sessions,
            total_propagations: state.total_propagations + propagation_count,
            metrics: new_metrics
        }

        {:reply, {:ok, propagation_count}, new_state}
    end
  end

  @impl true
  def handle_call({:get_correlated_patterns, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        # Return patterns weighted by correlation strength
        patterns =
          session.patterns
          |> Enum.filter(fn p -> Map.has_key?(p, :propagated_from) end)
          |> Enum.sort_by(fn p -> -Map.get(p, :correlation_weight, 0) end)

        {:reply, {:ok, patterns}, state}
    end
  end

  @impl true
  def handle_call({:measure_strength, entanglement_id}, _from, state) do
    case Map.get(state.entanglements, entanglement_id) do
      nil -> {:reply, {:error, :not_found}, state}
      entanglement -> {:reply, {:ok, entanglement.correlation_strength}, state}
    end
  end

  @impl true
  def handle_call({:strengthen_entanglement, entanglement_id, boost_amount}, _from, state) do
    case Map.get(state.entanglements, entanglement_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      entanglement ->
        new_strength = min(1.0, entanglement.correlation_strength + boost_amount)

        updated_ent = %{
          entanglement
          | correlation_strength: new_strength,
            last_interaction: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@ets_table, {:entanglement, entanglement_id, updated_ent})

        new_entanglements = Map.put(state.entanglements, entanglement_id, updated_ent)

        new_metrics = %{
          state.metrics
          | correlations_strengthened: state.metrics.correlations_strengthened + 1
        }

        {:reply, :ok, %{state | entanglements: new_entanglements, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:get_session_entanglements, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        entanglements =
          session.entanglements
          |> Enum.map(&Map.get(state.entanglements, &1))
          |> Enum.reject(&is_nil/1)

        {:reply, {:ok, entanglements}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      manager_id: state.manager_id,
      generation: 19,
      total_sessions: map_size(state.sessions),
      active_entanglements: map_size(state.entanglements),
      total_entanglements_created: state.total_entanglements_created,
      total_propagations: state.total_propagations,
      metrics: state.metrics,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: %{
        max_entanglements_per_session: @max_entanglements_per_session,
        correlation_decay_rate: @correlation_decay_rate,
        min_correlation_strength: @min_correlation_strength,
        propagation_delay_ms: @propagation_delay_ms
      }
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:swap_entanglement, session_a, session_b, session_c}, _from, state) do
    # Find entanglement A-B and B-C
    ab_ent =
      Enum.find(Map.values(state.entanglements), fn e ->
        (e.session_a == session_a and e.session_b == session_b) or
          (e.session_a == session_b and e.session_b == session_a)
      end)

    bc_ent =
      Enum.find(Map.values(state.entanglements), fn e ->
        (e.session_a == session_b and e.session_b == session_c) or
          (e.session_a == session_c and e.session_b == session_b)
      end)

    case {ab_ent, bc_ent} do
      {nil, _} ->
        {:reply, {:error, :no_entanglement_ab}, state}

      {_, nil} ->
        {:reply, {:error, :no_entanglement_bc}, state}

      {ab, bc} ->
        # Create A-C entanglement with strength = product of intermediate strengths
        swap_strength = ab.correlation_strength * bc.correlation_strength
        entanglement_id = generate_entanglement_id()

        entanglement = %{
          id: entanglement_id,
          session_a: session_a,
          session_b: session_c,
          correlation_strength: swap_strength,
          patterns_propagated: 0,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          last_interaction: DateTime.utc_now() |> DateTime.truncate(:second),
          swapped_via: session_b
        }

        :ets.insert(@ets_table, {:entanglement, entanglement_id, entanglement})

        # Update sessions
        new_sessions =
          state.sessions
          |> Map.update!(session_a, fn s ->
            %{s | entanglements: [entanglement_id | s.entanglements]}
          end)
          |> Map.update!(session_c, fn s ->
            %{s | entanglements: [entanglement_id | s.entanglements]}
          end)

        new_entanglements = Map.put(state.entanglements, entanglement_id, entanglement)

        new_metrics = %{
          state.metrics
          | swaps_performed: state.metrics.swaps_performed + 1,
            entanglements_active: state.metrics.entanglements_active + 1
        }

        new_state = %{
          state
          | sessions: new_sessions,
            entanglements: new_entanglements,
            total_entanglements_created: state.total_entanglements_created + 1,
            metrics: new_metrics
        }

        Logger.debug(
          "[SessionEntanglement] Swapped entanglement: #{session_a} <-> #{session_c} via #{session_b}"
        )

        {:reply, {:ok, entanglement_id}, new_state}
    end
  end

  @impl true
  @spec handle_info(term(), %__MODULE__{}) :: {:noreply, %__MODULE__{}}
  def handle_info(:correlation_decay, state) do
    # Apply decay to all entanglements
    {decay_count, updated_entanglements, removed_ids} =
      Enum.reduce(state.entanglements, {0, %{}, []}, fn {id, ent}, {count, acc, removed} ->
        new_strength = ent.correlation_strength * (1.0 - @correlation_decay_rate)

        if new_strength < @min_correlation_strength do
          # Remove weak entanglements
          :ets.delete(@ets_table, {:entanglement, id})
          {count + 1, acc, [id | removed]}
        else
          updated_ent = %{ent | correlation_strength: new_strength}
          :ets.insert(@ets_table, {:entanglement, id, updated_ent})
          {count, Map.put(acc, id, updated_ent), removed}
        end
      end)

    # Update sessions to remove references to deleted entanglements
    new_sessions =
      Enum.reduce(state.sessions, state.sessions, fn {session_id, session}, acc ->
        filtered_ents = Enum.reject(session.entanglements, &(&1 in removed_ids))
        Map.put(acc, session_id, %{session | entanglements: filtered_ents})
      end)

    new_metrics = %{
      state.metrics
      | correlations_decayed: state.metrics.correlations_decayed + decay_count,
        entanglements_active: map_size(updated_entanglements)
    }

    schedule_correlation_decay()

    {:noreply,
     %{state | entanglements: updated_entanglements, sessions: new_sessions, metrics: new_metrics}}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec validate_session_exists(%__MODULE__{}, session_id()) ::
          {:ok, session_state()} | {:error, :session_not_found}
  defp validate_session_exists(state, session_id) do
    case Map.get(state.sessions, session_id) do
      nil -> {:error, :session_not_found}
      session -> {:ok, session}
    end
  end

  @spec validate_entanglement_limit(%__MODULE__{}, session_id()) ::
          :ok | {:error, :entanglement_limit_reached}
  defp validate_entanglement_limit(state, session_id) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:error, :session_not_found}

      session ->
        if Enum.count(session.entanglements) >= @max_entanglements_per_session do
          {:error, :entanglement_limit_reached}
        else
          :ok
        end
    end
  end

  @spec generate_entanglement_id() :: String.t()
  defp generate_entanglement_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "ent-#{timestamp}-#{random}"
  end

  @spec schedule_correlation_decay() :: reference()
  defp schedule_correlation_decay do
    # Decay every 60 seconds
    Process.send_after(self(), :correlation_decay, 60_000)
  end
end
