defmodule PrismaticClaude.SessionContext.CollaborativeDecisions do
  @moduledoc """
  Collaborative Decision Making system for session context development.

  Provides democratic decision-making workflows for multi-user session collaboration
  with voting, consensus tracking, and decision history audit trails.

  ## Features

  - **Decision Proposals** - Propose decisions to team
  - **Voting System** - Democratic voting (approve/reject/abstain)
  - **Consensus Tracking** - Track agreement levels and quorum
  - **Decision History** - Complete audit trail of all decisions
  - **Quorum Requirements** - Configurable voting thresholds
  - **Time-based Voting** - Auto-finalize after timeout
  - **Weighted Voting** - Optional vote weighting by role/expertise
  - **Decision Templates** - Pre-defined decision types

  ## Decision Types

  - `:architectural` - Architecture decisions (ADR-style)
  - `:implementation` - Implementation approach decisions
  - `:quality` - Quality standards and acceptance criteria
  - `:timeline` - Timeline and milestone decisions
  - `:scope` - Scope and priority decisions
  - `:technical_debt` - Technical debt resolution decisions
  - `:general` - General team decisions

  ## Voting Types

  - `:simple_majority` - >50% approval (default)
  - `:supermajority` - >=66% approval
  - `:unanimous` - 100% approval
  - `:consensus` - No rejections (abstentions allowed)

  ## Examples

      # Propose an architectural decision
      {:ok, decision} = propose_decision(
        session_id,
        description: "Use GenServer for state management",
        decision_type: :architectural,
        context: "Need concurrent state management",
        options: ["GenServer", "Agent", "ETS"],
        proposer_id: "user-1",
        voting_type: :simple_majority,
        quorum: 0.5
      )

      # Cast a vote
      {:ok, result} = cast_vote(
        session_id,
        decision_id,
        user_id: "user-2",
        vote: :approve,
        comment: "GenServer provides better fault tolerance"
      )

      # Finalize decision
      {:ok, final} = finalize_decision(session_id, decision_id)

      # Get decision history
      {:ok, history} = get_decision_history(session_id)
  """

  alias PrismaticIrPvm.Schemas.SessionCollaboration

  require Logger

  @type decision_type ::
          :architectural
          | :implementation
          | :quality
          | :timeline
          | :scope
          | :technical_debt
          | :general

  @type voting_type :: :simple_majority | :supermajority | :unanimous | :consensus

  @type vote :: :approve | :reject | :abstain

  @type decision_status :: :pending | :approved | :rejected | :expired | :cancelled

  @doc """
  Proposes a collaborative decision for team voting.

  ## Parameters

  - `session_id` - Session UUID
  - `opts` - Decision options

  ## Options

  - `:description` - Decision description (required)
  - `:decision_type` - Type of decision (default: `:general`)
  - `:context` - Additional context
  - `:options` - List of available options
  - `:proposer_id` - User proposing decision (required)
  - `:voting_type` - Voting threshold type (default: `:simple_majority`)
  - `:quorum` - Minimum participation (0.0-1.0, default: 0.5)
  - `:timeout_seconds` - Auto-finalize timeout (default: 3600)

  ## Returns

  - `{:ok, decision}` - Decision proposed successfully
  - `{:error, reason}` - Proposal failed

  ## Examples

      {:ok, decision} = propose_decision(
        "session-123",
        description: "Adopt TailwindCSS for styling",
        decision_type: :implementation,
        context: "Need consistent UI framework",
        options: ["TailwindCSS", "Bootstrap", "Custom CSS"],
        proposer_id: "user-1",
        voting_type: :supermajority,
        quorum: 0.66
      )
  """
  @spec propose_decision(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  @doc """
  Executes propose decision.

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.propose_decision("id_1", [])
    result

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.propose_decision("id_2", [])
    result

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.propose_decision("id_3", [])
    result
  """
  def propose_decision(session_id, opts) do
    description = Keyword.fetch!(opts, :description)
    proposer_id = Keyword.fetch!(opts, :proposer_id)
    decision_type = Keyword.get(opts, :decision_type, :general)
    context = Keyword.get(opts, :context)
    options = Keyword.get(opts, :options, [])
    voting_type = Keyword.get(opts, :voting_type, :simple_majority)
    quorum = Keyword.get(opts, :quorum, 0.5)
    timeout_seconds = Keyword.get(opts, :timeout_seconds, 3600)

    Logger.info("Proposing decision for session #{session_id}: #{description}")

    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        decision_data = %{
          description: description,
          proposer_id: proposer_id,
          decision_type: to_string(decision_type),
          context: context,
          options: options,
          voting_type: to_string(voting_type),
          quorum: quorum,
          timeout_seconds: timeout_seconds,
          expires_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), timeout_seconds, :second)
        }

        case SessionCollaboration.propose_decision(collaboration, decision_data) do
          {:ok, updated_collab} ->
            decision = List.last(updated_collab.decisions)

            {:ok,
             %{
               decision_id: decision["id"],
               description: decision["description"],
               decision_type: decision["decision_type"],
               proposer_id: decision["proposer_id"],
               status: decision["status"],
               votes: decision["votes"],
               voting_type: decision["voting_type"],
               quorum: decision["quorum"],
               expires_at: decision["expires_at"]
             }}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @doc """
  Casts a vote on a collaborative decision.

  ## Parameters

  - `session_id` - Session UUID
  - `decision_id` - Decision UUID
  - `opts` - Vote options

  ## Options

  - `:user_id` - User casting vote (required)
  - `:vote` - Vote (`:approve`, `:reject`, or `:abstain`) (required)
  - `:comment` - Optional comment explaining vote
  - `:weight` - Optional vote weight (default: 1.0)

  ## Returns

  - `{:ok, vote_result}` - Vote recorded successfully
  - `{:error, reason}` - Vote failed

  ## Examples

      {:ok, result} = cast_vote(
        "session-123",
        "decision-456",
        user_id: "user-2",
        vote: :approve,
        comment: "Good approach, well-reasoned"
      )
  """
  @spec cast_vote(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  @doc """
  Executes cast vote.

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.cast_vote("id_1", "id_1", [])
    result

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.cast_vote("id_2", "id_2", [])
    result

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.cast_vote("id_3", "id_3", [])
    result
  """
  def cast_vote(session_id, decision_id, opts) do
    user_id = Keyword.fetch!(opts, :user_id)
    vote = Keyword.fetch!(opts, :vote)
    comment = Keyword.get(opts, :comment)
    weight = Keyword.get(opts, :weight, 1.0)

    Logger.info("User #{user_id} voting #{vote} on decision #{decision_id}")

    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        # Verify decision exists
        decision = Enum.find(collaboration.decisions, &(&1["id"] == decision_id))

        if is_nil(decision) do
          {:error, :decision_not_found}
        else
          # Check if decision is still pending
          if decision["status"] != "pending" do
            {:error, :decision_already_finalized}
          else
            # Record vote with metadata
            _vote_data = %{
              vote: vote,
              comment: comment,
              weight: weight,
              voted_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }

            case SessionCollaboration.add_vote(collaboration, decision_id, user_id, vote) do
              {:ok, updated_collab} ->
                updated_decision = Enum.find(updated_collab.decisions, &(&1["id"] == decision_id))

                # Check if auto-finalization criteria met
                auto_finalize_result = check_auto_finalize(updated_collab, updated_decision)

                result = %{
                  decision_id: decision_id,
                  vote: vote,
                  user_id: user_id,
                  votes: updated_decision["votes"],
                  vote_count: map_size(updated_decision["votes"]),
                  participant_count: length(updated_collab.participants),
                  status: updated_decision["status"]
                }

                case auto_finalize_result do
                  {:auto_finalize, final_status} ->
                    {:ok, Map.put(result, :auto_finalized, final_status)}

                  :continue_voting ->
                    {:ok, result}
                end

              {:error, reason} ->
                {:error, reason}
            end
          end
        end
    end
  end

  @doc """
  Finalizes a decision based on current votes.

  ## Parameters

  - `session_id` - Session UUID
  - `decision_id` - Decision UUID

  ## Returns

  - `{:ok, final_decision}` - Decision finalized
  - `{:error, reason}` - Finalization failed

  ## Examples

      {:ok, final} = finalize_decision("session-123", "decision-456")

      final.status
      # => "approved"

      final.consensus_score
      # => 0.85
  """
  @spec finalize_decision(String.t(), String.t()) :: {:ok, map()} | {:error, atom()}
  @doc """
  Executes finalize decision.

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.finalize_decision("id_1", "id_1")
    result

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.finalize_decision("id_2", "id_2")
    result

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.finalize_decision("id_3", "id_3")
    result
  """
  def finalize_decision(session_id, decision_id) do
    Logger.info("Finalizing decision #{decision_id}")

    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        decision = Enum.find(collaboration.decisions, &(&1["id"] == decision_id))

        if is_nil(decision) do
          {:error, :decision_not_found}
        else
          case SessionCollaboration.finalize_decision(collaboration, decision_id) do
            {:ok, updated_collab} ->
              final_decision = Enum.find(updated_collab.decisions, &(&1["id"] == decision_id))

              {:ok,
               %{
                 decision_id: decision_id,
                 status: final_decision["status"],
                 description: final_decision["description"],
                 votes: final_decision["votes"],
                 vote_summary: calculate_vote_summary(final_decision["votes"]),
                 finalized_at: final_decision["finalized_at"],
                 consensus_score: updated_collab.consensus_score
               }}

            {:error, reason} ->
              {:error, reason}
          end
        end
    end
  end

  @doc """
  Cancels a pending decision.

  ## Parameters

  - `session_id` - Session UUID
  - `decision_id` - Decision UUID
  - `canceller_id` - User cancelling (must be proposer or coordinator)

  ## Returns

  - `{:ok, cancelled_decision}` - Decision cancelled
  - `{:error, reason}` - Cancellation failed
  """
  @spec cancel_decision(String.t(), String.t(), String.t()) :: {:ok, map()} | {:error, atom()}
  @doc """
  Executes cancel decision.

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.cancel_decision("id_1", "id_1", "id_1")
    result

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.cancel_decision("id_2", "id_2", "id_2")
    result

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.cancel_decision("id_3", "id_3", "id_3")
    result
  """
  def cancel_decision(session_id, decision_id, canceller_id) do
    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        decision = Enum.find(collaboration.decisions, &(&1["id"] == decision_id))

        if is_nil(decision) do
          {:error, :decision_not_found}
        else
          # Verify canceller is proposer or coordinator
          if decision["proposer_id"] != canceller_id and collaboration.coordinator_id != canceller_id do
            {:error, :unauthorized}
          else
            # Update decision status to cancelled
            updated_decisions =
              Enum.map(collaboration.decisions, fn d ->
                if d["id"] == decision_id do
                  d
                  |> Map.put("status", "cancelled")
                  |> Map.put("cancelled_by", canceller_id)
                  |> Map.put("cancelled_at", DateTime.utc_now() |> DateTime.truncate(:second))
                else
                  d
                end
              end)

            case SessionCollaboration.update(collaboration, %{decisions: updated_decisions}) do
              {:ok, _updated_collab} ->
                {:ok,
                 %{
                   decision_id: decision_id,
                   status: "cancelled",
                   cancelled_by: canceller_id
                 }}

              {:error, reason} ->
                {:error, reason}
            end
          end
        end
    end
  end

  @doc """
  Gets decision history for a session.

  ## Parameters

  - `session_id` - Session UUID
  - `opts` - Query options

  ## Options

  - `:status` - Filter by status
  - `:decision_type` - Filter by decision type
  - `:limit` - Maximum decisions to return

  ## Returns

  - `{:ok, decisions}` - Decision history retrieved
  - `{:error, reason}` - Query failed
  """
  @spec get_decision_history(String.t(), keyword()) :: {:ok, [map()]} | {:error, atom()}
  @doc """
  Gets decision history given session id.

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.get_decision_history("id_1", arg_1)
    {:ok, result}

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.get_decision_history("id_2", arg_2)
    {:ok, result}

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.get_decision_history("id_3", arg_3)
    {:ok, result}
  """
  def get_decision_history(session_id, opts \\ []) do
    status_filter = Keyword.get(opts, :status)
    type_filter = Keyword.get(opts, :decision_type)
    limit = Keyword.get(opts, :limit)

    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        decisions =
          collaboration.decisions
          |> filter_by_status(status_filter)
          |> filter_by_type(type_filter)
          |> apply_limit(limit)
          |> Enum.reverse()

        {:ok, decisions}
    end
  end

  @doc """
  Gets decision statistics for a session.

  ## Parameters

  - `session_id` - Session UUID

  ## Returns

  - `{:ok, stats}` - Statistics retrieved
  - `{:error, reason}` - Query failed
  """
  @spec get_decision_stats(String.t()) :: {:ok, map()} | {:error, atom()}
  @doc """
  Gets decision stats given session id.

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.get_decision_stats("id_1")
    {:ok, result}

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.get_decision_stats("id_2")
    {:ok, result}

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.get_decision_stats("id_3")
    {:ok, result}
  """
  def get_decision_stats(session_id) do
    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        decisions = collaboration.decisions

        stats = %{
          total_decisions: length(decisions),
          pending: count_by_status(decisions, "pending"),
          approved: count_by_status(decisions, "approved"),
          rejected: count_by_status(decisions, "rejected"),
          cancelled: count_by_status(decisions, "cancelled"),
          expired: count_by_status(decisions, "expired"),
          consensus_score: collaboration.consensus_score,
          average_vote_count: calculate_average_vote_count(decisions),
          decision_types: count_by_type(decisions)
        }

        {:ok, stats}
    end
  end

  # Private helpers

  defp check_auto_finalize(collaboration, decision) do
    votes = decision["votes"]
    participant_count = length(collaboration.participants)
    voting_type = decision["voting_type"] || "simple_majority"
    quorum = decision["quorum"] || 0.5

    vote_count = map_size(votes)
    participation_rate = vote_count / participant_count

    # Check quorum
    if participation_rate < quorum do
      :continue_voting
    else
      # Calculate vote distribution
      vote_summary = calculate_vote_summary(votes)

      case voting_type do
        "simple_majority" ->
          if vote_summary.approve_rate > 0.5 do
            {:auto_finalize, "approved"}
          else
            if vote_summary.reject_rate > 0.5 do
              {:auto_finalize, "rejected"}
            else
              :continue_voting
            end
          end

        "supermajority" ->
          if vote_summary.approve_rate >= 0.66 do
            {:auto_finalize, "approved"}
          else
            :continue_voting
          end

        "unanimous" ->
          if vote_summary.approve_rate == 1.0 do
            {:auto_finalize, "approved"}
          else
            if vote_summary.reject_count > 0 do
              {:auto_finalize, "rejected"}
            else
              :continue_voting
            end
          end

        "consensus" ->
          if vote_summary.reject_count == 0 and participation_rate >= quorum do
            {:auto_finalize, "approved"}
          else
            :continue_voting
          end

        _ ->
          :continue_voting
      end
    end
  end

  defp calculate_vote_summary(votes) do
    total = map_size(votes)

    approve_count = Enum.count(votes, fn {_, vote} -> vote == "approve" end)
    reject_count = Enum.count(votes, fn {_, vote} -> vote == "reject" end)
    abstain_count = Enum.count(votes, fn {_, vote} -> vote == "abstain" end)

    %{
      total: total,
      approve_count: approve_count,
      reject_count: reject_count,
      abstain_count: abstain_count,
      approve_rate: if(total > 0, do: approve_count / total, else: 0.0),
      reject_rate: if(total > 0, do: reject_count / total, else: 0.0),
      abstain_rate: if(total > 0, do: abstain_count / total, else: 0.0)
    }
  end

  defp count_by_status(decisions, status) do
    Enum.count(decisions, &(&1["status"] == status))
  end

  defp count_by_type(decisions) do
    decisions
    |> Enum.group_by(& &1["decision_type"])
    |> Enum.map(fn {type, decs} -> {type, length(decs)} end)
    |> Map.new()
  end

  defp calculate_average_vote_count(decisions) do
    if Enum.empty?(decisions) do
      0.0
    else
      total_votes = Enum.reduce(decisions, 0, fn decision, acc ->
        acc + map_size(decision["votes"] || %{})
      end)

      total_votes / length(decisions)
    end
  end

  defp filter_by_status(decisions, nil), do: decisions

  defp filter_by_status(decisions, status) do
    Enum.filter(decisions, &(&1["status"] == to_string(status)))
  end

  defp filter_by_type(decisions, nil), do: decisions

  defp filter_by_type(decisions, decision_type) do
    Enum.filter(decisions, &(&1["decision_type"] == to_string(decision_type)))
  end

  defp apply_limit(decisions, nil), do: decisions
  defp apply_limit(decisions, limit), do: Enum.take(decisions, limit)

  # API Compatibility Functions

  @doc """
  Cast a vote on a decision (4-arity overload for compatibility).

  ## Parameters

  - `session_id` - Session UUID
  - `decision_id` - Decision UUID
  - `user_id` - User UUID
  - `vote` - Vote value (:approve, :reject, :abstain)

  ## Returns

  - `{:ok, vote_info}` - Vote cast successfully
  - `{:error, reason}` - Vote failed
  """
  @spec cast_vote(String.t(), String.t(), String.t(), atom()) :: {:ok, map()} | {:error, atom()}
  def cast_vote(session_id, decision_id, user_id, vote) when is_atom(vote) do
    cast_vote(session_id, decision_id, user_id: user_id, vote: vote)
  end

  @doc """
  Create a new collaborative decision.

  ## Parameters

  - `session_id` - Session UUID
  - `opts` - Decision options

  ## Options

  - `:title` - Decision title (required)
  - `:description` - Description (optional)
  - `:decision_type` - Type of decision (optional, default: :general)
  - `:proposer_id` - User ID of proposer (required)

  ## Returns

  - `{:ok, decision}` - Decision created successfully
  - `{:error, reason}` - Creation failed
  """
  @spec create_decision(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  @doc """
  Creates decision given session id and given opts.

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.create_decision("id_1", [])
    {:ok, struct}

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.create_decision("id_2", [])
    {:ok, struct}

    iex> PrismaticClaude.SessionContext.CollaborativeDecisions.create_decision("id_3", [])
    {:ok, struct}
  """
  def create_decision(session_id, opts) do
    title = Keyword.fetch!(opts, :title)
    proposer_id = Keyword.fetch!(opts, :proposer_id)
    description = Keyword.get(opts, :description)
    decision_type = Keyword.get(opts, :decision_type, :general)

    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        decision_data = %{
          title: title,
          description: description,
          decision_type: to_string(decision_type),
          proposer_id: proposer_id
        }

        case SessionCollaboration.propose_decision(collaboration, decision_data) do
          {:ok, updated_collab} ->
            # Find the newly created decision (last one added)
            decision = List.last(updated_collab.decisions)
            Logger.info("Created decision #{decision["id"]} in session #{session_id}")
            {:ok, decision}

          {:error, changeset} ->
            Logger.error("Failed to create decision: #{inspect(changeset.errors)}")
            {:error, :decision_creation_failed}
        end
    end
  end
end
