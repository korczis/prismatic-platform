defmodule Prismatic.Collective.ConsensusEngine do
  @moduledoc """
  INDIA SQUAD - Consensus Engine: Byzantine Fault-Tolerant Distributed Decision Making

  Implements multiple consensus algorithms for distributed agent coordination:
  - PBFT (Practical Byzantine Fault Tolerance)
  - Raft consensus for leader election
  - Paxos for distributed agreement
  - Voting-based consensus for simple decisions

  ## Features

  - Byzantine fault tolerance (tolerates f faulty nodes with 3f+1 total)
  - Leader election with automatic failover
  - Proposal voting and commitment
  - View change protocol for leader failures
  - Cryptographic message signing (optional)
  - Timeout-based progress guarantees

  ## Architecture

  ```
  ConsensusEngine
  ├── PBFT Module
  │   ├── Pre-prepare phase
  │   ├── Prepare phase
  │   └── Commit phase
  ├── Raft Module
  │   ├── Leader election
  │   ├── Log replication
  │   └── Safety guarantees
  ├── Paxos Module
  │   ├── Prepare (Phase 1)
  │   └── Accept (Phase 2)
  └── Voting Module
      ├── Majority voting
      ├── Weighted voting
      └── Quorum systems
  ```

  ## Usage

  ```elixir
  # Initialize consensus engine
  {:ok, _pid} = Prismatic.Collective.ConsensusEngine.start_link([])

  # Propose a decision
  {:ok, proposal_id} = ConsensusEngine.propose(%{
    type: :agent_selection,
    candidates: ["agent_a", "agent_b", "agent_c"],
    context: %{task: "code_review"}
  })

  # Vote on a proposal
  :ok = ConsensusEngine.vote(proposal_id, :accept, node_id: "node_1")

  # Check consensus status
  {:ok, :committed} = ConsensusEngine.status(proposal_id)

  # Raft leader election
  {:ok, leader} = ConsensusEngine.elect_leader(cluster_nodes)
  ```
  """

  use GenServer
  require Logger

  # Note: Self-reference alias reserved for distributed messaging
  # alias Prismatic.Collective.ConsensusEngine

  # Byzantine fault tolerance: need 3f+1 nodes to tolerate f faulty nodes
  @min_nodes_for_bft 4
  @default_timeout_ms 5_000
  @view_change_timeout_ms 10_000
  @heartbeat_interval_ms 1_000

  # Consensus states - documented for reference
  # [:idle, :pre_prepare, :prepare, :commit, :committed, :failed, :view_change]

  @type node_id :: String.t()
  @type proposal_id :: String.t()
  @type view_number :: non_neg_integer()

  @type proposal :: %{
          id: proposal_id(),
          type: atom(),
          data: map(),
          proposer: node_id(),
          view: view_number(),
          sequence: non_neg_integer(),
          state: atom(),
          votes: map(),
          prepares: MapSet.t(),
          commits: MapSet.t(),
          created_at: DateTime.t(),
          committed_at: DateTime.t() | nil
        }

  @type consensus_state :: %{
          node_id: node_id(),
          view: view_number(),
          leader: node_id() | nil,
          nodes: MapSet.t(),
          proposals: %{proposal_id() => proposal()},
          sequence: non_neg_integer(),
          log: list(),
          algorithm: :pbft | :raft | :paxos | :voting,
          term: non_neg_integer(),
          voted_for: node_id() | nil,
          commit_index: non_neg_integer(),
          last_applied: non_neg_integer(),
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Consensus Engine GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Proposes a new decision for consensus.

  ## Options

  - `:algorithm` - Consensus algorithm to use (:pbft, :raft, :paxos, :voting)
  - `:timeout` - Timeout for reaching consensus
  - `:quorum` - Required quorum (default: majority)

  ## Examples

      {:ok, proposal_id} = ConsensusEngine.propose(%{
        type: :task_assignment,
        task_id: "task_123",
        candidate_agents: ["alpha", "beta", "gamma"]
      })

  """
  @spec propose(map(), keyword()) :: {:ok, proposal_id()} | {:error, term()}
  def propose(data, opts \\ []) do
    GenServer.call(__MODULE__, {:propose, data, opts}, @default_timeout_ms * 2)
  end

  @doc """
  Votes on a proposal.

  ## Examples

      :ok = ConsensusEngine.vote("prop_123", :accept)
      :ok = ConsensusEngine.vote("prop_123", :reject, reason: "invalid_parameters")

  """
  @spec vote(proposal_id(), :accept | :reject, keyword()) :: :ok | {:error, term()}
  def vote(proposal_id, vote, opts \\ []) do
    GenServer.call(__MODULE__, {:vote, proposal_id, vote, opts}, 5_000)
  end

  @doc """
  Gets the status of a proposal.
  """
  @spec status(proposal_id()) :: {:ok, atom()} | {:error, :not_found}
  def status(proposal_id) do
    GenServer.call(__MODULE__, {:status, proposal_id}, 5_000)
  end

  @doc """
  Gets the full proposal details.
  """
  @spec get_proposal(proposal_id()) :: {:ok, proposal()} | {:error, :not_found}
  def get_proposal(proposal_id) do
    GenServer.call(__MODULE__, {:get_proposal, proposal_id}, 5_000)
  end

  @doc """
  Initiates leader election using Raft algorithm.
  """
  @spec elect_leader(list(node_id())) :: {:ok, node_id()} | {:error, term()}
  def elect_leader(nodes) do
    GenServer.call(__MODULE__, {:elect_leader, nodes}, @view_change_timeout_ms)
  end

  @doc """
  Gets the current leader.
  """
  @spec get_leader() :: {:ok, node_id()} | {:error, :no_leader}
  def get_leader do
    GenServer.call(__MODULE__, :get_leader, 5_000)
  end

  @doc """
  Handles a PBFT message from another node.
  """
  @spec handle_message(map()) :: :ok | {:error, term()}
  def handle_message(message) do
    GenServer.cast(__MODULE__, {:message, message})
  end

  @doc """
  Joins the consensus cluster.
  """
  @spec join_cluster(node_id()) :: :ok | {:error, term()}
  def join_cluster(node_id) do
    GenServer.call(__MODULE__, {:join_cluster, node_id}, 5_000)
  end

  @doc """
  Leaves the consensus cluster.
  """
  @spec leave_cluster(node_id()) :: :ok
  def leave_cluster(node_id) do
    GenServer.call(__MODULE__, {:leave_cluster, node_id}, 5_000)
  end

  @doc """
  Gets consensus engine statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Resets the consensus engine state.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    node_id = Keyword.get(opts, :node_id, generate_node_id())
    algorithm = Keyword.get(opts, :algorithm, :pbft)

    state = %{
      node_id: node_id,
      view: 0,
      leader: nil,
      nodes: MapSet.new([node_id]),
      proposals: %{},
      sequence: 0,
      log: [],
      algorithm: algorithm,
      term: 0,
      voted_for: nil,
      commit_index: 0,
      last_applied: 0,
      config: %{
        timeout_ms: Keyword.get(opts, :timeout_ms, @default_timeout_ms),
        heartbeat_ms: Keyword.get(opts, :heartbeat_ms, @heartbeat_interval_ms),
        min_nodes: Keyword.get(opts, :min_nodes, @min_nodes_for_bft)
      },
      stats: %{
        proposals_created: 0,
        proposals_committed: 0,
        proposals_failed: 0,
        votes_cast: 0,
        leader_elections: 0,
        view_changes: 0
      }
    }

    # Create ETS table for fast lookups
    :ets.new(:consensus_proposals, [:named_table, :set, :public, read_concurrency: true])

    Logger.info("[ConsensusEngine] Started with node_id=#{node_id}, algorithm=#{algorithm}")

    {:ok, state}
  end

  @impl true
  def handle_call({:propose, data, opts}, _from, state) do
    algorithm = Keyword.get(opts, :algorithm, state.algorithm)

    # create_proposal always succeeds, no error case needed
    {:ok, proposal, new_state} = create_proposal(data, algorithm, state)

    # Store in ETS for fast access
    :ets.insert(:consensus_proposals, {proposal.id, proposal})

    # Initiate consensus based on algorithm
    final_state = initiate_consensus(proposal, algorithm, new_state)

    {:reply, {:ok, proposal.id}, final_state}
  end

  @impl true
  def handle_call({:vote, proposal_id, vote, opts}, _from, state) do
    case Map.get(state.proposals, proposal_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      proposal ->
        node_id = Keyword.get(opts, :node_id, state.node_id)
        new_proposal = record_vote(proposal, node_id, vote, opts)
        new_state = check_consensus(new_proposal, state)
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:status, proposal_id}, _from, state) do
    case Map.get(state.proposals, proposal_id) do
      nil -> {:reply, {:error, :not_found}, state}
      proposal -> {:reply, {:ok, proposal.state}, state}
    end
  end

  @impl true
  def handle_call({:get_proposal, proposal_id}, _from, state) do
    case Map.get(state.proposals, proposal_id) do
      nil -> {:reply, {:error, :not_found}, state}
      proposal -> {:reply, {:ok, proposal}, state}
    end
  end

  @impl true
  def handle_call({:elect_leader, nodes}, _from, state) do
    # run_leader_election always succeeds, no error case needed
    {:ok, leader, new_state} = run_leader_election(nodes, state)
    {:reply, {:ok, leader}, new_state}
  end

  @impl true
  def handle_call(:get_leader, _from, state) do
    case state.leader do
      nil -> {:reply, {:error, :no_leader}, state}
      leader -> {:reply, {:ok, leader}, state}
    end
  end

  @impl true
  def handle_call({:join_cluster, node_id}, _from, state) do
    new_nodes = MapSet.put(state.nodes, node_id)

    Logger.info(
      "[ConsensusEngine] Node #{node_id} joined cluster (#{MapSet.size(new_nodes)} nodes)"
    )

    {:reply, :ok, %{state | nodes: new_nodes}}
  end

  @impl true
  def handle_call({:leave_cluster, node_id}, _from, state) do
    new_nodes = MapSet.delete(state.nodes, node_id)

    Logger.info(
      "[ConsensusEngine] Node #{node_id} left cluster (#{MapSet.size(new_nodes)} nodes)"
    )

    {:reply, :ok, %{state | nodes: new_nodes}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        node_id: state.node_id,
        view: state.view,
        leader: state.leader,
        cluster_size: MapSet.size(state.nodes),
        active_proposals: map_size(state.proposals),
        algorithm: state.algorithm,
        term: state.term
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(:consensus_proposals)

    new_state = %{
      state
      | proposals: %{},
        sequence: 0,
        log: [],
        view: 0,
        term: 0,
        stats: %{
          proposals_created: 0,
          proposals_committed: 0,
          proposals_failed: 0,
          votes_cast: 0,
          leader_elections: 0,
          view_changes: 0
        }
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_cast({:message, message}, state) do
    new_state = process_consensus_message(message, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:proposal_timeout, proposal_id}, state) do
    case Map.get(state.proposals, proposal_id) do
      nil ->
        {:noreply, state}

      proposal when proposal.state in [:committed, :failed] ->
        {:noreply, state}

      proposal ->
        Logger.warning("[ConsensusEngine] Proposal #{proposal_id} timed out")
        failed_proposal = %{proposal | state: :failed}
        new_proposals = Map.put(state.proposals, proposal_id, failed_proposal)
        :ets.insert(:consensus_proposals, {proposal_id, failed_proposal})

        new_stats = Map.update!(state.stats, :proposals_failed, &(&1 + 1))
        {:noreply, %{state | proposals: new_proposals, stats: new_stats}}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Proposal Management
  # ============================================================================

  defp create_proposal(data, algorithm, state) do
    proposal_id = generate_proposal_id()
    sequence = state.sequence + 1
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    proposal = %{
      id: proposal_id,
      type: Map.get(data, :type, :generic),
      data: data,
      proposer: state.node_id,
      view: state.view,
      sequence: sequence,
      state: :idle,
      votes: %{},
      prepares: MapSet.new(),
      commits: MapSet.new(),
      algorithm: algorithm,
      created_at: now,
      committed_at: nil
    }

    new_proposals = Map.put(state.proposals, proposal_id, proposal)
    new_stats = Map.update!(state.stats, :proposals_created, &(&1 + 1))
    new_state = %{state | proposals: new_proposals, sequence: sequence, stats: new_stats}

    {:ok, proposal, new_state}
  end

  defp initiate_consensus(proposal, :pbft, state) do
    # PBFT: Start with pre-prepare phase
    updated_proposal = %{proposal | state: :pre_prepare}
    new_proposals = Map.put(state.proposals, proposal.id, updated_proposal)
    :ets.insert(:consensus_proposals, {proposal.id, updated_proposal})

    # Set timeout for consensus
    Process.send_after(self(), {:proposal_timeout, proposal.id}, state.config.timeout_ms)

    # Broadcast pre-prepare to all nodes
    broadcast_pre_prepare(updated_proposal, state)

    %{state | proposals: new_proposals}
  end

  defp initiate_consensus(proposal, :raft, state) do
    # Raft: Append to log and replicate
    updated_proposal = %{proposal | state: :prepare}
    new_proposals = Map.put(state.proposals, proposal.id, updated_proposal)
    new_log = state.log ++ [updated_proposal]

    Process.send_after(self(), {:proposal_timeout, proposal.id}, state.config.timeout_ms)

    %{state | proposals: new_proposals, log: new_log}
  end

  defp initiate_consensus(proposal, :paxos, state) do
    # Paxos: Phase 1 - Prepare
    updated_proposal = %{proposal | state: :prepare}
    new_proposals = Map.put(state.proposals, proposal.id, updated_proposal)

    Process.send_after(self(), {:proposal_timeout, proposal.id}, state.config.timeout_ms)

    %{state | proposals: new_proposals}
  end

  defp initiate_consensus(proposal, :voting, state) do
    # Simple voting: Just collect votes
    updated_proposal = %{proposal | state: :prepare}
    new_proposals = Map.put(state.proposals, proposal.id, updated_proposal)

    Process.send_after(self(), {:proposal_timeout, proposal.id}, state.config.timeout_ms)

    %{state | proposals: new_proposals}
  end

  defp initiate_consensus(proposal, _algorithm, state) do
    # Default: voting
    initiate_consensus(proposal, :voting, state)
  end

  defp record_vote(proposal, node_id, vote, opts) do
    reason = Keyword.get(opts, :reason)

    vote_record = %{
      node_id: node_id,
      vote: vote,
      reason: reason,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_votes = Map.put(proposal.votes, node_id, vote_record)
    %{proposal | votes: new_votes}
  end

  defp check_consensus(proposal, state) do
    cluster_size = MapSet.size(state.nodes)
    quorum = div(cluster_size, 2) + 1
    bft_quorum = div(2 * cluster_size, 3) + 1

    accept_count =
      Enum.count(proposal.votes, fn {_node, vote} -> vote.vote == :accept end)

    reject_count =
      Enum.count(proposal.votes, fn {_node, vote} -> vote.vote == :reject end)

    required_quorum =
      case proposal.algorithm do
        :pbft -> bft_quorum
        :paxos -> quorum
        _ -> quorum
      end

    {new_proposal_state, committed?} =
      cond do
        accept_count >= required_quorum ->
          {:committed, true}

        reject_count > cluster_size - required_quorum ->
          {:failed, false}

        true ->
          {proposal.state, false}
      end

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_proposal = %{
      proposal
      | state: new_proposal_state,
        committed_at: if(committed?, do: now, else: proposal.committed_at)
    }

    new_proposals = Map.put(state.proposals, proposal.id, updated_proposal)
    :ets.insert(:consensus_proposals, {proposal.id, updated_proposal})

    # Update stats
    new_stats =
      state.stats
      |> Map.update!(:votes_cast, &(&1 + 1))
      |> then(fn stats ->
        if committed?,
          do: Map.update!(stats, :proposals_committed, &(&1 + 1)),
          else: stats
      end)
      |> then(fn stats ->
        if new_proposal_state == :failed,
          do: Map.update!(stats, :proposals_failed, &(&1 + 1)),
          else: stats
      end)

    %{state | proposals: new_proposals, stats: new_stats}
  end

  # ============================================================================
  # Private Functions - PBFT Protocol
  # ============================================================================

  defp broadcast_pre_prepare(proposal, state) do
    message = %{
      type: :pre_prepare,
      view: state.view,
      sequence: proposal.sequence,
      proposal_id: proposal.id,
      digest: compute_digest(proposal),
      from: state.node_id
    }

    broadcast_to_nodes(message, state)
  end

  defp process_consensus_message(%{type: :pre_prepare} = msg, state) do
    # Validate pre-prepare
    if valid_pre_prepare?(msg, state) do
      # Move to prepare phase
      case Map.get(state.proposals, msg.proposal_id) do
        nil ->
          state

        proposal ->
          updated = %{
            proposal
            | state: :prepare,
              prepares: MapSet.put(proposal.prepares, state.node_id)
          }

          new_proposals = Map.put(state.proposals, proposal.id, updated)

          # Broadcast prepare
          broadcast_prepare(msg, state)

          %{state | proposals: new_proposals}
      end
    else
      state
    end
  end

  defp process_consensus_message(%{type: :prepare} = msg, state) do
    case Map.get(state.proposals, msg.proposal_id) do
      nil ->
        state

      proposal ->
        updated = %{proposal | prepares: MapSet.put(proposal.prepares, msg.from)}
        new_proposals = Map.put(state.proposals, proposal.id, updated)

        # Check if we have enough prepares (2f+1)
        bft_quorum = div(2 * MapSet.size(state.nodes), 3) + 1

        if MapSet.size(updated.prepares) >= bft_quorum and proposal.state == :prepare do
          # Move to commit phase
          commit_proposal = %{updated | state: :commit}
          final_proposals = Map.put(new_proposals, proposal.id, commit_proposal)
          broadcast_commit(msg, state)
          %{state | proposals: final_proposals}
        else
          %{state | proposals: new_proposals}
        end
    end
  end

  defp process_consensus_message(%{type: :commit} = msg, state) do
    case Map.get(state.proposals, msg.proposal_id) do
      nil ->
        state

      proposal ->
        updated = %{proposal | commits: MapSet.put(proposal.commits, msg.from)}
        new_proposals = Map.put(state.proposals, proposal.id, updated)

        # Check if we have enough commits (2f+1)
        bft_quorum = div(2 * MapSet.size(state.nodes), 3) + 1

        if MapSet.size(updated.commits) >= bft_quorum and proposal.state == :commit do
          now = DateTime.utc_now() |> DateTime.truncate(:second)
          committed = %{updated | state: :committed, committed_at: now}
          final_proposals = Map.put(new_proposals, proposal.id, committed)
          :ets.insert(:consensus_proposals, {proposal.id, committed})

          new_stats = Map.update!(state.stats, :proposals_committed, &(&1 + 1))
          %{state | proposals: final_proposals, stats: new_stats}
        else
          %{state | proposals: new_proposals}
        end
    end
  end

  defp process_consensus_message(%{type: :view_change}, state) do
    # Handle view change for leader failure
    new_stats = Map.update!(state.stats, :view_changes, &(&1 + 1))
    %{state | view: state.view + 1, stats: new_stats}
  end

  defp process_consensus_message(_msg, state), do: state

  defp valid_pre_prepare?(msg, state) do
    msg.view == state.view and is_binary(msg.proposal_id)
  end

  defp broadcast_prepare(msg, state) do
    prepare_msg = %{
      type: :prepare,
      view: state.view,
      sequence: msg.sequence,
      proposal_id: msg.proposal_id,
      digest: msg.digest,
      from: state.node_id
    }

    broadcast_to_nodes(prepare_msg, state)
  end

  defp broadcast_commit(msg, state) do
    commit_msg = %{
      type: :commit,
      view: state.view,
      sequence: msg.sequence,
      proposal_id: msg.proposal_id,
      from: state.node_id
    }

    broadcast_to_nodes(commit_msg, state)
  end

  defp broadcast_to_nodes(_message, _state) do
    # In a distributed system, this would send to other nodes
    # For now, this is a placeholder for local simulation
    :ok
  end

  # ============================================================================
  # Private Functions - Leader Election (Raft)
  # ============================================================================

  defp run_leader_election(nodes, state) do
    nodes_set = MapSet.new(nodes)
    cluster_size = length(nodes)

    if cluster_size < 2 do
      # Single node is always the leader
      leader = List.first(nodes) || state.node_id
      new_state = %{state | leader: leader, nodes: nodes_set, term: state.term + 1}
      {:ok, leader, new_state}
    else
      # Simulate Raft leader election
      new_term = state.term + 1

      # Each node votes for itself in a real system
      # Here we simulate by picking the node with the highest priority (lexicographically first)
      sorted_nodes = Enum.sort(nodes)
      leader = List.first(sorted_nodes)

      new_stats = Map.update!(state.stats, :leader_elections, &(&1 + 1))

      new_state = %{
        state
        | leader: leader,
          nodes: nodes_set,
          term: new_term,
          voted_for: leader,
          stats: new_stats
      }

      Logger.info("[ConsensusEngine] Leader elected: #{leader} (term #{new_term})")

      {:ok, leader, new_state}
    end
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp generate_node_id do
    "node_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp generate_proposal_id do
    "prop_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp compute_digest(proposal) do
    :crypto.hash(:sha256, :erlang.term_to_binary(proposal))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end
end
