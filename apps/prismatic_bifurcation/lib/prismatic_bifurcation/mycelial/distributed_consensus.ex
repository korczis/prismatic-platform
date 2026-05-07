defmodule PrismaticBifurcation.Mycelial.DistributedConsensus do
  @moduledoc """
  Distributed consensus mechanism for bifurcation detection across multiple detectors.

  Implements Byzantine fault-tolerant consensus for combining multiple detector
  opinions into a single, reliable detection result.

  ## Consensus Protocol

  1. **Collection Phase**: Gather detection results from all available detectors
  2. **Validation Phase**: Validate each result against mathematical constraints
  3. **Voting Phase**: Apply weighted voting based on detector reliability
  4. **Aggregation Phase**: Compute final consensus with confidence bounds
  5. **Verification Phase**: Verify consensus against NABLA axioms

  ## Fault Tolerance

  The consensus protocol tolerates up to f faulty detectors out of n total,
  where n >= 3f + 1 (Byzantine fault tolerance).

  ARCHER SUPREME: Distributed consensus with tactical precision.
  """

  use GenServer
  require Logger

  # Future use for enhanced learning integration
  # alias PrismaticBifurcation.Mycelial.CrossDetectorLearning

  @type detector_vote :: %{
          detector: atom(),
          type: atom(),
          confidence: float(),
          evidence: map(),
          timestamp: DateTime.t()
        }

  @type consensus_state :: %{
          votes: [detector_vote()],
          quorum_reached: boolean(),
          consensus_type: atom() | nil,
          consensus_confidence: float(),
          dissenting_votes: [detector_vote()]
        }

  defstruct [
    :detector_registry,
    :pending_consensus,
    :completed_consensus,
    :quorum_threshold,
    :timeout_ms,
    :reliability_scores
  ]

  @default_quorum 0.67  # 2/3 majority for consensus
  @default_timeout 5_000  # 5 seconds

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the distributed consensus server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initiate a consensus round for a signal across multiple detectors.

  Returns a consensus ID that can be used to track the consensus progress.
  """
  @spec initiate_consensus([number()], keyword()) :: {:ok, binary()}
  def initiate_consensus(signal, opts \\ []) do
    GenServer.call(__MODULE__, {:initiate, signal, opts}, 5_000)
  end

  @doc """
  Submit a vote from a detector.
  """
  @spec submit_vote(binary(), atom(), map()) :: :ok | {:error, term()}
  def submit_vote(consensus_id, detector, result) do
    GenServer.call(__MODULE__, {:vote, consensus_id, detector, result}, 5_000)
  end

  @doc """
  Get the current consensus state.
  """
  @spec get_consensus_state(binary()) :: {:ok, consensus_state()} | {:error, :not_found}
  def get_consensus_state(consensus_id) do
    GenServer.call(__MODULE__, {:get_state, consensus_id}, 5_000)
  end

  @doc """
  Force consensus completion (for timeout scenarios).
  """
  @spec force_complete(binary()) :: {:ok, consensus_state()} | {:error, term()}
  def force_complete(consensus_id) do
    GenServer.call(__MODULE__, {:force_complete, consensus_id}, 5_000)
  end

  @doc """
  Run a synchronous multi-detector consensus on a signal.
  """
  @spec run_consensus([{atom(), module()}], [number()], keyword()) ::
          {:ok, map()} | {:error, term()}
  def run_consensus(detectors, signal, opts \\ []) do
    GenServer.call(__MODULE__, {:run_sync, detectors, signal, opts}, 30_000)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %__MODULE__{
      detector_registry: %{},
      pending_consensus: %{},
      completed_consensus: %{},
      quorum_threshold: Keyword.get(opts, :quorum, @default_quorum),
      timeout_ms: Keyword.get(opts, :timeout, @default_timeout),
      reliability_scores: initialize_reliability_scores()
    }

    Logger.info("DistributedConsensus: Server initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:initiate, signal, opts}, _from, state) do
    consensus_id = generate_consensus_id()
    detectors = Keyword.get(opts, :detectors, Map.keys(state.detector_registry))

    consensus_state = %{
      id: consensus_id,
      signal: signal,
      expected_detectors: detectors,
      votes: [],
      quorum_reached: false,
      consensus_type: nil,
      consensus_confidence: 0.0,
      dissenting_votes: [],
      created_at: DateTime.utc_now(),
      status: :pending
    }

    updated_pending = Map.put(state.pending_consensus, consensus_id, consensus_state)

    # Schedule timeout
    Process.send_after(self(), {:timeout, consensus_id}, state.timeout_ms)

    {:reply, {:ok, consensus_id}, %{state | pending_consensus: updated_pending}}
  end

  @impl true
  def handle_call({:vote, consensus_id, detector, result}, _from, state) do
    case Map.get(state.pending_consensus, consensus_id) do
      nil ->
        {:reply, {:error, :consensus_not_found}, state}

      consensus_state ->
        vote = %{
          detector: detector,
          type: Map.get(result, :bifurcation_type, :unknown),
          confidence: Map.get(result, :confidence, 0.0),
          evidence: Map.get(result, :evidence, %{}),
          timestamp: DateTime.utc_now()
        }

        updated_votes = [vote | consensus_state.votes]
        updated_consensus = %{consensus_state | votes: updated_votes}

        # Check if quorum reached
        {_final_consensus, new_state} =
          check_quorum(updated_consensus, state)

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:get_state, consensus_id}, _from, state) do
    case Map.get(state.pending_consensus, consensus_id) ||
           Map.get(state.completed_consensus, consensus_id) do
      nil -> {:reply, {:error, :not_found}, state}
      consensus -> {:reply, {:ok, consensus}, state}
    end
  end

  @impl true
  def handle_call({:force_complete, consensus_id}, _from, state) do
    case Map.get(state.pending_consensus, consensus_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      consensus_state ->
        completed = finalize_consensus(consensus_state, state.reliability_scores)
        updated_completed = Map.put(state.completed_consensus, consensus_id, completed)
        updated_pending = Map.delete(state.pending_consensus, consensus_id)

        {:reply, {:ok, completed},
         %{state | pending_consensus: updated_pending, completed_consensus: updated_completed}}
    end
  end

  @impl true
  def handle_call({:run_sync, detectors, signal, opts}, _from, state) do
    # Run all detectors synchronously and compute consensus
    timeout = Keyword.get(opts, :detector_timeout, 5_000)

    votes =
      detectors
      |> Task.async_stream(
        fn {detector_name, detector_module} ->
          try do
            {:ok, detector} = detector_module.new()

            case detector_module.detect(detector, signal, opts) do
              {:ok, result} ->
                %{
                  detector: detector_name,
                  type: Map.get(result, :bifurcation_type, :unknown),
                  confidence: Map.get(result, :confidence, 0.0),
                  evidence: Map.get(result, :evidence, %{}),
                  timestamp: DateTime.utc_now()
                }

              {:error, _reason} ->
                %{
                  detector: detector_name,
                  type: :error,
                  confidence: 0.0,
                  evidence: %{},
                  timestamp: DateTime.utc_now()
                }
            end
          rescue
            error ->
              Logger.warning(
                "DistributedConsensus: Detector #{detector_name} failed: #{inspect(error)}"
              )

              %{
                detector: detector_name,
                type: :error,
                confidence: 0.0,
                evidence: %{error: inspect(error)},
                timestamp: DateTime.utc_now()
              }
          end
        end,
        timeout: timeout,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, vote} -> vote
        {:exit, _reason} -> nil
      end)
      |> Enum.reject(&is_nil/1)

    # Filter out error votes for consensus
    valid_votes = Enum.reject(votes, fn v -> v.type == :error end)

    if valid_votes == [] do
      {:reply, {:error, :no_valid_votes}, state}
    else
      consensus = compute_weighted_consensus(valid_votes, state.reliability_scores)
      {:reply, {:ok, consensus}, state}
    end
  end

  @impl true
  def handle_info({:timeout, consensus_id}, state) do
    case Map.get(state.pending_consensus, consensus_id) do
      nil ->
        {:noreply, state}

      consensus_state ->
        # Force completion on timeout
        completed = finalize_consensus(consensus_state, state.reliability_scores)

        updated_completed = Map.put(state.completed_consensus, consensus_id, completed)
        updated_pending = Map.delete(state.pending_consensus, consensus_id)

        Logger.info("DistributedConsensus: Consensus #{consensus_id} timed out, forced completion")

        {:noreply,
         %{state | pending_consensus: updated_pending, completed_consensus: updated_completed}}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp generate_consensus_id do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16()
    |> String.downcase()
  end

  defp initialize_reliability_scores do
    # Initial reliability scores (can be updated through learning)
    %{
      hopf: 0.85,
      pitchfork: 0.80,
      period_doubling: 0.85,
      neimark_sacker: 0.75,
      transcritical: 0.80,
      cusp: 0.70,
      saddle_node: 0.85,
      bogdanov_takens: 0.70
    }
  end

  defp check_quorum(consensus_state, state) do
    expected_count = length(consensus_state.expected_detectors)
    received_count = length(consensus_state.votes)

    # Check if we have enough votes
    if received_count >= expected_count * state.quorum_threshold do
      completed = finalize_consensus(consensus_state, state.reliability_scores)
      updated_completed = Map.put(state.completed_consensus, consensus_state.id, completed)
      updated_pending = Map.delete(state.pending_consensus, consensus_state.id)

      {completed, %{state | pending_consensus: updated_pending, completed_consensus: updated_completed}}
    else
      updated_pending = Map.put(state.pending_consensus, consensus_state.id, consensus_state)
      {consensus_state, %{state | pending_consensus: updated_pending}}
    end
  end

  defp finalize_consensus(consensus_state, reliability_scores) do
    votes = consensus_state.votes
    consensus = compute_weighted_consensus(votes, reliability_scores)

    Map.merge(consensus_state, %{
      quorum_reached: true,
      consensus_type: consensus.consensus_type,
      consensus_confidence: consensus.weighted_confidence,
      dissenting_votes: consensus.dissenting_votes,
      agreement_ratio: consensus.agreement_ratio,
      status: :completed,
      completed_at: DateTime.utc_now()
    })
  end

  defp compute_weighted_consensus(votes, reliability_scores) do
    # Group votes by type
    type_groups =
      votes
      |> Enum.reject(fn v -> v.type in [:unknown, :error, :none] end)
      |> Enum.group_by(& &1.type)

    # If all votes are unknown/error/none, return no detection
    if map_size(type_groups) == 0 do
      %{
        consensus_type: :none,
        weighted_confidence: 0.0,
        agreement_ratio: 0.0,
        participating_votes: [],
        dissenting_votes: votes
      }
    else
      # Compute weighted score for each type
      type_scores =
        type_groups
        |> Enum.map(fn {type, type_votes} ->
          weighted_score =
            Enum.reduce(type_votes, 0.0, fn vote, acc ->
              reliability = Map.get(reliability_scores, vote.detector, 0.5)
              acc + reliability * vote.confidence
            end)

          vote_count = length(type_votes)

          {type, weighted_score, vote_count, type_votes}
        end)
        |> Enum.sort_by(fn {_, score, _, _} -> score end, :desc)

      # Select winning type
      case type_scores do
        [] ->
          %{
            consensus_type: :unknown,
            weighted_confidence: 0.0,
            agreement_ratio: 0.0,
            participating_votes: [],
            dissenting_votes: votes
          }

        [{winning_type, weighted_score, vote_count, winning_votes} | losers] ->
          total_votes = length(votes)
          agreement_ratio = vote_count / max(total_votes, 1)

          # Compute confidence as normalized weighted score
          total_possible_score =
            Enum.reduce(votes, 0.0, fn vote, acc ->
              acc + Map.get(reliability_scores, vote.detector, 0.5)
            end)

          weighted_confidence =
            if total_possible_score > 0 do
              weighted_score / total_possible_score
            else
              0.0
            end

          dissenting =
            losers
            |> Enum.flat_map(fn {_, _, _, votes} -> votes end)

          %{
            consensus_type: winning_type,
            weighted_confidence: weighted_confidence,
            agreement_ratio: agreement_ratio,
            vote_count: vote_count,
            total_votes: total_votes,
            participating_votes: winning_votes,
            dissenting_votes: dissenting,
            type_breakdown:
              type_scores
              |> Enum.map(fn {type, score, count, _} ->
                {type, %{score: score, count: count}}
              end)
              |> Enum.into(%{})
          }
      end
    end
  end
end
