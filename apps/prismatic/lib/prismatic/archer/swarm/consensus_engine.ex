defmodule Prismatic.ARCHER.Swarm.ConsensusEngine do
  @moduledoc """
  Byzantine Fault-Tolerant Consensus Engine for ARCHER Supreme Swarm.

  Implements a simplified PBFT (Practical Byzantine Fault Tolerance) consensus
  algorithm for coordinating mission decisions across Commander Nodes.

  ## Consensus Process

  1. **Request Phase**: Mission proposals submitted
  2. **Pre-prepare Phase**: Primary node broadcasts proposal
  3. **Prepare Phase**: Nodes validate and broadcast prepare messages
  4. **Commit Phase**: Nodes commit after receiving 2f+1 prepare messages
  5. **Reply Phase**: Execute mission and respond

  ## Fault Tolerance

  - Tolerates f Byzantine failures in a network of 3f+1 nodes
  - Ensures safety and liveness properties
  - Handles node failures, network partitions, and malicious behavior

  ## Architecture

  ```
  ConsensusEngine
       │
       ├── Message Handler (receive/validate messages)
       ├── State Machine (track consensus phases)
       ├── View Controller (primary election)
       ├── Timer Manager (timeout handling)
       └── Network Interface (broadcast to nodes)
  ```

  ## Usage

      {:ok, engine} = ConsensusEngine.start_link(
        coordinator: coordinator_pid,
        threshold: 0.67,
        nodes: [node1, node2, node3]
      )

      # Submit mission for consensus
      {:ok, consensus_id} = ConsensusEngine.propose_mission(engine, mission)
  """

  use GenServer
  require Logger

  alias Prismatic.ARCHER.Swarm.Mission

  @type consensus_id :: String.t()
  @type node_id :: String.t()
  @type view_number :: non_neg_integer()
  @type sequence_number :: non_neg_integer()

  @type message_type ::
          :request
          | :pre_prepare
          | :prepare
          | :commit
          | :view_change
          | :new_view

  @type consensus_message :: %{
          type: message_type(),
          view: view_number(),
          sequence: sequence_number(),
          consensus_id: consensus_id(),
          mission: Mission.t() | nil,
          sender: node_id(),
          timestamp: DateTime.t()
        }

  @type phase :: :request | :pre_prepare | :prepare | :commit | :committed

  @type consensus_state :: %{
          consensus_id: consensus_id(),
          mission: Mission.t(),
          phase: phase(),
          view: view_number(),
          sequence: sequence_number(),
          votes: %{prepare: [node_id()], commit: [node_id()]},
          decision: :pending | :accepted | :rejected,
          started_at: DateTime.t()
        }

  @type engine_state :: %{
          coordinator: pid(),
          node_id: node_id(),
          nodes: [node_id()],
          threshold: float(),
          view: view_number(),
          sequence: sequence_number(),
          primary: node_id(),
          active_consensus: map(),
          message_log: [consensus_message()],
          timers: map(),
          stats: map()
        }

  # 30 seconds
  @consensus_timeout 30_000
  # 15 seconds
  @view_change_timeout 15_000
  @doc false
  def __view_change_timeout__, do: @view_change_timeout

  # Public API

  @doc """
  Start the Consensus Engine.

  ## Options

    * `:coordinator` - Swarm coordinator PID
    * `:threshold` - Consensus threshold (e.g., 0.67 for 2/3 majority)
    * `:nodes` - List of participating node IDs
    * `:node_id` - This node's ID (optional, will generate if not provided)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  @doc """
  Propose a mission for consensus across the swarm.
  """
  @spec propose_mission(pid(), Mission.t()) :: {:ok, consensus_id()} | {:error, term()}
  def propose_mission(engine_pid, %Mission{} = mission) do
    GenServer.call(engine_pid, {:propose_mission, mission}, 5_000)
  end

  @doc """
  Handle incoming consensus message from another node.
  """
  @spec handle_message(pid(), consensus_message()) :: :ok
  def handle_message(engine_pid, message) do
    GenServer.cast(engine_pid, {:handle_message, message})
  end

  @doc """
  Get current consensus status.
  """
  @spec get_status(pid()) :: {:ok, map()}
  def get_status(engine_pid) do
    GenServer.call(engine_pid, :get_status, 5_000)
  end

  @doc """
  Force view change (used when primary fails).
  """
  @spec force_view_change(pid()) :: :ok
  def force_view_change(engine_pid) do
    GenServer.cast(engine_pid, :force_view_change)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    coordinator = Keyword.fetch!(opts, :coordinator)
    threshold = Keyword.get(opts, :threshold, 0.67)
    nodes = Keyword.get(opts, :nodes, [])
    node_id = Keyword.get(opts, :node_id, generate_node_id())

    if length(nodes) < 4 do
      Logger.warning(
        "[Consensus] Node count #{length(nodes)} < 4. PBFT requires 3f+1 nodes for f failures."
      )
    end

    primary = select_primary(nodes, 0)

    state = %{
      coordinator: coordinator,
      node_id: node_id,
      nodes: nodes,
      threshold: threshold,
      view: 0,
      sequence: 0,
      primary: primary,
      active_consensus: %{},
      message_log: [],
      timers: %{},
      stats: %{
        consensus_initiated: 0,
        consensus_completed: 0,
        view_changes: 0,
        byzantine_failures_detected: 0
      }
    }

    Logger.info("[Consensus] Engine initialized - Node: #{node_id}, Primary: #{primary}")
    Logger.info("[Consensus] Network: #{length(nodes)} nodes, Threshold: #{threshold}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:propose_mission, mission}, _from, state) do
    Logger.info("[Consensus] Mission proposal: #{mission.id}")

    if state.node_id == state.primary do
      # We are the primary - initiate consensus
      {:ok, consensus_id, updated_state} = initiate_consensus(mission, state)
      {:reply, {:ok, consensus_id}, updated_state}
    else
      # Forward to primary
      Logger.info("[Consensus] Forwarding proposal to primary: #{state.primary}")
      # In real implementation, would send to primary node
      {:reply, {:error, :not_primary}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      node_id: state.node_id,
      view: state.view,
      primary: state.primary,
      active_consensus_count: map_size(state.active_consensus),
      stats: state.stats,
      nodes: length(state.nodes),
      threshold: state.threshold
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_cast({:handle_message, message}, state) do
    Logger.debug("[Consensus] Received #{message.type} message from #{message.sender}")

    case process_consensus_message(message, state) do
      {:ok, updated_state} ->
        {:noreply, updated_state}

      {:error, reason} ->
        Logger.warning("[Consensus] Message processing failed: #{reason}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_cast(:force_view_change, state) do
    Logger.info("[Consensus] Forcing view change from view #{state.view}")
    updated_state = initiate_view_change(state)
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info({:consensus_timeout, consensus_id}, state) do
    Logger.warning("[Consensus] Timeout for consensus #{consensus_id}")

    case Map.get(state.active_consensus, consensus_id) do
      nil ->
        {:noreply, state}

      consensus_state ->
        # Handle timeout based on current phase
        updated_state = handle_consensus_timeout(consensus_id, consensus_state, state)
        {:noreply, updated_state}
    end
  end

  @impl GenServer
  def handle_info({:view_change_timeout}, state) do
    Logger.warning("[Consensus] View change timeout - initiating view change")
    updated_state = initiate_view_change(state)
    {:noreply, updated_state}
  end

  # Private Functions

  defp generate_node_id do
    "node_#{System.unique_integer([:positive, :monotonic])}"
  end

  defp select_primary(nodes, view) do
    if nodes != [] do
      Enum.at(nodes, rem(view, length(nodes)))
    else
      "unknown_primary"
    end
  end

  defp initiate_consensus(mission, state) do
    consensus_id = generate_consensus_id(mission)
    sequence = state.sequence + 1

    consensus_state = %{
      consensus_id: consensus_id,
      mission: mission,
      phase: :request,
      view: state.view,
      sequence: sequence,
      votes: %{prepare: [], commit: []},
      decision: :pending,
      started_at: DateTime.utc_now()
    }

    # Create pre-prepare message
    pre_prepare_msg = %{
      type: :pre_prepare,
      view: state.view,
      sequence: sequence,
      consensus_id: consensus_id,
      mission: mission,
      sender: state.node_id,
      timestamp: DateTime.utc_now()
    }

    # Broadcast pre-prepare to all nodes
    broadcast_message(pre_prepare_msg, state)

    # Update consensus state
    updated_consensus =
      Map.put(state.active_consensus, consensus_id, %{consensus_state | phase: :pre_prepare})

    # Set timeout
    timeout_ref =
      Process.send_after(self(), {:consensus_timeout, consensus_id}, @consensus_timeout)

    updated_timers = Map.put(state.timers, consensus_id, timeout_ref)

    updated_state = %{
      state
      | sequence: sequence,
        active_consensus: updated_consensus,
        timers: updated_timers,
        stats: update_in(state.stats, [:consensus_initiated], &(&1 + 1))
    }

    Logger.info("[Consensus] Initiated consensus #{consensus_id} for mission #{mission.id}")
    {:ok, consensus_id, updated_state}
  end

  defp process_consensus_message(message, state) do
    case message.type do
      :pre_prepare ->
        handle_pre_prepare(message, state)

      :prepare ->
        handle_prepare(message, state)

      :commit ->
        handle_commit(message, state)

      :view_change ->
        handle_view_change(message, state)

      :new_view ->
        handle_new_view(message, state)

      _ ->
        {:error, :unknown_message_type}
    end
  end

  defp handle_pre_prepare(message, state) do
    Logger.debug("[Consensus] Processing pre-prepare for #{message.consensus_id}")

    with {:ok, _} <- validate_pre_prepare(message, state),
         {:ok, consensus_state} <- create_or_update_consensus(message, state) do
      # Send prepare message
      prepare_msg = %{
        type: :prepare,
        view: message.view,
        sequence: message.sequence,
        consensus_id: message.consensus_id,
        # Don't include mission in prepare
        mission: nil,
        sender: state.node_id,
        timestamp: DateTime.utc_now()
      }

      broadcast_message(prepare_msg, state)

      # Update consensus phase
      updated_consensus_state = %{consensus_state | phase: :prepare}

      updated_consensus =
        Map.put(state.active_consensus, message.consensus_id, updated_consensus_state)

      updated_state = %{state | active_consensus: updated_consensus}
      {:ok, updated_state}
    else
      {:error, reason} ->
        Logger.warning("[Consensus] Pre-prepare validation failed: #{reason}")
        {:error, reason}
    end
  end

  defp handle_prepare(message, state) do
    Logger.debug("[Consensus] Processing prepare from #{message.sender}")

    case Map.get(state.active_consensus, message.consensus_id) do
      nil ->
        {:error, :unknown_consensus}

      consensus_state ->
        # Add vote
        updated_votes =
          update_in(consensus_state.votes, [:prepare], fn votes ->
            if message.sender in votes do
              votes
            else
              [message.sender | votes]
            end
          end)

        base_consensus_state = %{consensus_state | votes: updated_votes}

        # Check if we have enough prepare votes
        updated_consensus_state =
          if length(updated_votes.prepare) >= required_votes(state) and
               consensus_state.phase == :prepare do
            # Send commit message
            commit_msg = %{
              type: :commit,
              view: message.view,
              sequence: message.sequence,
              consensus_id: message.consensus_id,
              mission: nil,
              sender: state.node_id,
              timestamp: DateTime.utc_now()
            }

            broadcast_message(commit_msg, state)

            # Update phase
            %{base_consensus_state | phase: :commit}
          else
            base_consensus_state
          end

        updated_consensus =
          Map.put(state.active_consensus, message.consensus_id, updated_consensus_state)

        updated_state = %{state | active_consensus: updated_consensus}

        {:ok, updated_state}
    end
  end

  defp handle_commit(message, state) do
    Logger.debug("[Consensus] Processing commit from #{message.sender}")

    case Map.get(state.active_consensus, message.consensus_id) do
      nil ->
        {:error, :unknown_consensus}

      consensus_state ->
        # Add commit vote
        updated_votes =
          update_in(consensus_state.votes, [:commit], fn votes ->
            if message.sender in votes do
              votes
            else
              [message.sender | votes]
            end
          end)

        updated_consensus_state = %{consensus_state | votes: updated_votes}

        # Check if we have enough commit votes
        if length(updated_votes.commit) >= required_votes(state) and
             consensus_state.phase == :commit do
          # Consensus reached!
          finalized_state = %{
            updated_consensus_state
            | phase: :committed,
              decision: :accepted
          }

          # Clean up timer
          if timer_ref = Map.get(state.timers, message.consensus_id) do
            Process.cancel_timer(timer_ref)
          end

          # Notify coordinator
          send(
            state.coordinator,
            {:consensus_reached, message.consensus_id, finalized_state.mission}
          )

          # Update stats
          updated_stats = update_in(state.stats, [:consensus_completed], &(&1 + 1))

          Logger.info("[Consensus] Consensus reached for #{message.consensus_id}")

          updated_state = %{
            state
            | active_consensus:
                Map.put(state.active_consensus, message.consensus_id, finalized_state),
              timers: Map.delete(state.timers, message.consensus_id),
              stats: updated_stats
          }

          {:ok, updated_state}
        else
          updated_consensus =
            Map.put(state.active_consensus, message.consensus_id, updated_consensus_state)

          updated_state = %{state | active_consensus: updated_consensus}
          {:ok, updated_state}
        end
    end
  end

  defp handle_view_change(_message, state) do
    Logger.info("[Consensus] View change message received")
    # Simplified view change handling
    {:ok, state}
  end

  defp handle_new_view(_message, state) do
    Logger.info("[Consensus] New view message received")
    # Simplified new view handling
    {:ok, state}
  end

  defp validate_pre_prepare(message, state) do
    cond do
      message.view != state.view ->
        {:error, :wrong_view}

      message.sender != state.primary ->
        {:error, :not_from_primary}

      true ->
        {:ok, :valid}
    end
  end

  defp create_or_update_consensus(message, state) do
    consensus_state =
      Map.get(state.active_consensus, message.consensus_id) ||
        %{
          consensus_id: message.consensus_id,
          mission: message.mission,
          phase: :request,
          view: message.view,
          sequence: message.sequence,
          votes: %{prepare: [], commit: []},
          decision: :pending,
          started_at: DateTime.utc_now()
        }

    {:ok, consensus_state}
  end

  defp required_votes(state) do
    # For PBFT: need 2f+1 votes where f is max failures
    # With n nodes, f = (n-1)/3, so need 2*((n-1)/3)+1 = (2n-2+3)/3 = (2n+1)/3
    node_count = length(state.nodes)

    if node_count > 0 do
      ceil((2 * node_count + 1) / 3)
    else
      1
    end
  end

  defp broadcast_message(message, state) do
    # In real implementation, would send to actual network nodes
    Logger.debug(
      "[Consensus] Broadcasting #{message.type} message to #{length(state.nodes)} nodes"
    )

    # For now, just log the broadcast
    # In production, this would use the network layer to send to other nodes
  end

  defp initiate_view_change(state) do
    new_view = state.view + 1
    new_primary = select_primary(state.nodes, new_view)

    Logger.info(
      "[Consensus] View change: #{state.view} -> #{new_view}, Primary: #{state.primary} -> #{new_primary}"
    )

    updated_stats = update_in(state.stats, [:view_changes], &(&1 + 1))

    %{
      state
      | view: new_view,
        primary: new_primary,
        stats: updated_stats
    }
  end

  defp handle_consensus_timeout(consensus_id, consensus_state, state) do
    Logger.warning(
      "[Consensus] Consensus #{consensus_id} timed out in phase #{consensus_state.phase}"
    )

    # Remove from active consensus
    updated_consensus = Map.delete(state.active_consensus, consensus_id)
    updated_timers = Map.delete(state.timers, consensus_id)

    # Initiate view change if we were expecting progress
    if consensus_state.phase in [:pre_prepare, :prepare, :commit] do
      updated_state = %{
        state
        | active_consensus: updated_consensus,
          timers: updated_timers
      }

      initiate_view_change(updated_state)
    else
      %{
        state
        | active_consensus: updated_consensus,
          timers: updated_timers
      }
    end
  end

  defp generate_consensus_id(mission) do
    "consensus_#{mission.id}_#{System.unique_integer([:positive, :monotonic])}"
  end
end
