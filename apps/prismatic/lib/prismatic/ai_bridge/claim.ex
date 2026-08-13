defmodule Prismatic.AIBridge.Claim do
  @moduledoc """
  A verifiable assertion made during a mission.

  Core invariant (enforced by `verify/2` and property-tested): a claim may only
  reach `:verified` when it references at least one evidence artifact. This
  prevents "verified" from meaning "a model said so".
  """

  alias Prismatic.AIBridge.ID

  @statuses ~w(proposed supported verified contradicted rejected stale unverifiable)a

  @type status ::
          :proposed | :supported | :verified | :contradicted | :rejected | :stale | :unverifiable

  @type t :: %__MODULE__{
          id: ID.t(),
          mission_id: ID.t() | nil,
          statement: String.t(),
          category: atom(),
          status: status(),
          confidence: float(),
          asserted_by: ID.t() | nil,
          verified_by: ID.t() | nil,
          evidence_artifact_ids: [ID.t()],
          contradicting_claim_ids: [ID.t()],
          assumptions: [String.t()],
          scope: String.t() | nil,
          metadata: map()
        }

  @enforce_keys [:id, :statement]
  defstruct id: nil,
            mission_id: nil,
            statement: "",
            category: :general,
            status: :proposed,
            confidence: 0.5,
            asserted_by: nil,
            verified_by: nil,
            evidence_artifact_ids: [],
            contradicting_claim_ids: [],
            assumptions: [],
            scope: nil,
            metadata: %{}

  @doc "All valid claim statuses."
  @spec statuses() :: [status()]
  def statuses, do: @statuses

  @doc """
  Build a claim in `:proposed` status.

  ## Examples

      iex> c = Prismatic.AIBridge.Claim.new("resume is idempotent")
      iex> c.status
      :proposed
  """
  @spec new(String.t(), keyword() | map()) :: t()
  def new(statement, attrs \\ []) when is_binary(statement) do
    attrs = Map.new(attrs)

    %__MODULE__{
      id: Map.get(attrs, :id, ID.generate()),
      mission_id: Map.get(attrs, :mission_id),
      statement: statement,
      category: Map.get(attrs, :category, :general),
      status: :proposed,
      confidence: Map.get(attrs, :confidence, 0.5),
      asserted_by: Map.get(attrs, :asserted_by),
      evidence_artifact_ids: Map.get(attrs, :evidence_artifact_ids, []),
      assumptions: Map.get(attrs, :assumptions, []),
      scope: Map.get(attrs, :scope),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  @doc """
  Attempt to verify a claim.

  Returns `{:ok, claim}` with status `:verified` when at least one evidence
  artifact id is present (either already on the claim or supplied), otherwise
  `{:error, :no_evidence}` — the claim is *not* mutated to verified.

  ## Examples

      iex> c = Prismatic.AIBridge.Claim.new("x")
      iex> Prismatic.AIBridge.Claim.verify(c, [])
      {:error, :no_evidence}

      iex> c = Prismatic.AIBridge.Claim.new("x")
      iex> {:ok, c} = Prismatic.AIBridge.Claim.verify(c, ["artifact-1"], "verifier-1")
      iex> c.status
      :verified
  """
  @spec verify(t(), [ID.t()], ID.t() | nil) :: {:ok, t()} | {:error, :no_evidence}
  def verify(%__MODULE__{} = claim, evidence_ids \\ [], verified_by \\ nil) do
    combined = Enum.uniq(claim.evidence_artifact_ids ++ evidence_ids)

    case combined do
      [] ->
        {:error, :no_evidence}

      [_ | _] ->
        {:ok,
         %{
           claim
           | status: :verified,
             evidence_artifact_ids: combined,
             verified_by: verified_by || claim.verified_by
         }}
    end
  end

  @doc "Mark a claim contradicted by another claim id."
  @spec contradict(t(), ID.t()) :: t()
  def contradict(%__MODULE__{} = claim, contradicting_id) do
    %{
      claim
      | status: :contradicted,
        contradicting_claim_ids: Enum.uniq([contradicting_id | claim.contradicting_claim_ids])
    }
  end
end
