defmodule IR.Hypothesis do
  @moduledoc """
  Hypothesis structure for the Epistemický Operační Systém - Phase 3.A cognitive primitive.

  A Hypothesis aggregates multiple IR.Evidence pieces into a coherent claim with
  Bayesian confidence scoring. This is the next cognitive layer after Evidence in
  the distributed cognitive operating system architecture.

  ## Key Features

  - **Bayesian aggregation** of multiple Evidence pieces into hypothesis confidence
  - **Lifecycle management** (:tentative → :confirmed/:disputed/:rejected)
  - **Evidence provenance** with full lineage tracking via evidence_ids
  - **Reasoning method** tracking (naive_product, bayesian_update, expert_consensus)
  - **Challenge tracking** for disputed/competing hypotheses
  - **Telemetry integration** for cognitive operation monitoring

  ## Example

      {:ok, hypothesis} = IR.Hypothesis.from_evidence([evidence1, evidence2, evidence3],
        claim: "Platform has critical websocket instability",
        context: %{"domain" => "infrastructure"}
      )

      # Add new evidence and update confidence
      {:ok, updated} = IR.Hypothesis.add_evidence(hypothesis, new_evidence)
  """

  use Ecto.Schema

  import Ecto.Changeset

  require Logger

  # === Type Definitions ===

  @typedoc """
  Confidence level as posterior probability between 0.0 and 1.0.
  """
  @type confidence :: float()

  @typedoc """
  Hypothesis lifecycle status.
  """
  @type status :: :tentative | :confirmed | :disputed | :rejected

  @typedoc """
  Evidence aggregation strategy.
  """
  @type aggregation_strategy :: :naive_product | :bayesian_update | :expert_consensus

  # === Schema Definition ===

  @primary_key {:id, :binary_id, autogenerate: true}
  embedded_schema do
    field(:claim, :string)
    field(:status, Ecto.Enum, values: [:tentative, :confirmed, :disputed, :rejected])

    # Confidence — posterior probability P(claim | evidence)
    field(:confidence, :float)

    # Evidence lineage
    field(:evidence_ids, {:array, :binary_id}, default: [])
    field(:evidence_count, :integer, default: 0)

    # Bayesian metadata
    field(:prior_probability, :float, default: 0.5)
    field(:posterior_probability, :float)
    field(:likelihood_product, :float, default: 1.0)
    field(:aggregation_strategy, Ecto.Enum, values: [:naive_product, :bayesian_update, :expert_consensus])

    # Challenge tracking
    field(:competing_hypotheses, {:array, :binary_id}, default: [])
    field(:disputes, :map, default: %{})

    # Context + metadata
    field(:context, :map, default: %{})
    field(:timestamp, :utc_datetime)
    field(:validation_metadata, :map, default: %{})
  end

  # === Core Public API ===

  @doc """
  Creates a hypothesis from a list of Evidence pieces using Bayesian aggregation.

  ## Formula

  Uses naive Bayesian aggregation assuming conditional independence:

      P(H|E1,...,En) = [Π confidence(Ei)] * prior / normalization

  ## Examples

      iex> {:ok, h} = IR.Hypothesis.from_evidence([evidence1, evidence2], claim: "test claim")
      iex> h.confidence > 0.0 and h.confidence <= 1.0
      true
  """
  @spec from_evidence([%IR.Evidence{}] | %IR.Evidence{}, keyword()) ::
          {:ok, %__MODULE__{}} | {:error, atom() | Ecto.Changeset.t()}
  def from_evidence(evidence, opts) when is_list(opts) do
    evidence_list = List.wrap(evidence)

    cond do
      Enum.empty?(evidence_list) ->
        {:error, :no_evidence_provided}

      Keyword.get(opts, :claim) == nil ->
        {:error, :claim_required}

      true ->
        compute_hypothesis(evidence_list, opts)
    end
  end

  @doc """
  Adds new evidence to an existing hypothesis using incremental Bayesian update.

  The current posterior probability becomes the new prior for the update.
  """
  @spec add_evidence(%__MODULE__{}, [%IR.Evidence{}] | %IR.Evidence{}) ::
          {:ok, %__MODULE__{}} | {:error, atom()}
  def add_evidence(%__MODULE__{} = hypothesis, new_evidence) do
    new_evidence_list = List.wrap(new_evidence)

    if new_evidence_list == [] do
      {:error, :no_evidence_provided}
    else
      new_ids = Enum.map(new_evidence_list, & &1.id)

      if Enum.any?(new_ids, &Enum.member?(hypothesis.evidence_ids, &1)) do
        {:error, :evidence_already_included}
      else
        bayesian_update(hypothesis, new_evidence_list)
      end
    end
  end

  @doc """
  Transitions hypothesis to a new status with optional metadata.

  Valid transitions:
  - :tentative -> :confirmed | :disputed | :rejected
  - :disputed -> :confirmed | :rejected
  - Terminal states (:confirmed, :rejected) cannot transition
  """
  @spec transition_to(%__MODULE__{}, status(), map()) ::
          {:ok, %__MODULE__{}} | {:error, atom()}
  def transition_to(%__MODULE__{status: current} = hypothesis, target, metadata \\ %{})
      when target in [:tentative, :confirmed, :disputed, :rejected] do
    if valid_transition?(current, target) do
      updated = %{
        hypothesis
        | status: target,
          validation_metadata: Map.merge(hypothesis.validation_metadata, metadata)
      }

      emit_status_transition(hypothesis, target)
      {:ok, updated}
    else
      {:error, :invalid_transition}
    end
  end

  @doc """
  Returns true if hypothesis is in terminal state.
  """
  @spec terminal?(%__MODULE__{}) :: boolean()
  def terminal?(%__MODULE__{status: status}) when status in [:confirmed, :rejected], do: true
  def terminal?(%__MODULE__{}), do: false

  # === Private Bayesian Computation ===

  defp compute_hypothesis(evidence_list, opts) do
    claim = Keyword.fetch!(opts, :claim)
    prior = Keyword.get(opts, :prior_probability, 0.5)
    context = Keyword.get(opts, :context, %{})

    evidence_ids = Enum.map(evidence_list, & &1.id)

    likelihood =
      evidence_list
      |> Enum.map(& &1.confidence)
      |> Enum.reduce(1.0, &(&1 * &2))

    numerator = likelihood * prior
    denominator = numerator + (1.0 - likelihood) * (1.0 - prior)
    posterior = if denominator > 0.0, do: numerator / denominator, else: 0.0

    attrs = %{
      claim: claim,
      status: determine_status(posterior),
      confidence: posterior,
      posterior_probability: posterior,
      prior_probability: prior,
      likelihood_product: likelihood,
      evidence_ids: evidence_ids,
      evidence_count: Enum.count(evidence_list),
      aggregation_strategy: :bayesian_update,
      context: context,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case changeset(%__MODULE__{}, attrs) do
      %{valid?: true} = cs ->
        hypothesis = apply_changes(cs) |> ensure_id()
        emit_hypothesis_created(hypothesis)
        {:ok, hypothesis}

      cs ->
        {:error, cs}
    end
  end

  # Embedded schema primary keys aren't autogenerated by `apply_changes/1`.
  # Autogenerate only fires on `Repo.insert`. Since Hypothesis is built
  # and used in-memory without a Repo round-trip, we generate the id explicitly.
  defp ensure_id(%__MODULE__{id: nil} = hypothesis) do
    %{hypothesis | id: Ecto.UUID.generate()}
  end

  defp ensure_id(%__MODULE__{} = hypothesis), do: hypothesis

  defp bayesian_update(%__MODULE__{} = hypothesis, new_evidence_list) do
    new_prior = hypothesis.posterior_probability || hypothesis.confidence

    new_likelihood =
      new_evidence_list
      |> Enum.map(& &1.confidence)
      |> Enum.reduce(1.0, &(&1 * &2))

    numerator = new_likelihood * new_prior
    denominator = numerator + (1.0 - new_likelihood) * (1.0 - new_prior)
    new_posterior = if denominator > 0.0, do: numerator / denominator, else: 0.0

    new_evidence_ids = hypothesis.evidence_ids ++ Enum.map(new_evidence_list, & &1.id)

    updated = %{
      hypothesis
      | confidence: new_posterior,
        posterior_probability: new_posterior,
        prior_probability: new_prior,
        likelihood_product: hypothesis.likelihood_product * new_likelihood,
        evidence_ids: new_evidence_ids,
        evidence_count: Enum.count(new_evidence_ids),
        status: determine_status(new_posterior)
    }

    emit_evidence_added(updated, Enum.count(new_evidence_list))
    {:ok, updated}
  end

  defp determine_status(confidence) when is_float(confidence) do
    cond do
      confidence >= 0.9 -> :confirmed
      confidence <= 0.1 -> :rejected
      true -> :tentative
    end
  end

  defp valid_transition?(:tentative, target) when target in [:confirmed, :disputed, :rejected], do: true
  defp valid_transition?(:disputed, target) when target in [:confirmed, :rejected], do: true
  defp valid_transition?(_current, _target), do: false

  # === Changeset & Validation ===

  @spec changeset(%__MODULE__{}, map()) :: Ecto.Changeset.t()
  def changeset(hypothesis, attrs) do
    hypothesis
    |> cast(attrs, [
      :claim,
      :status,
      :confidence,
      :evidence_ids,
      :evidence_count,
      :prior_probability,
      :posterior_probability,
      :likelihood_product,
      :aggregation_strategy,
      :competing_hypotheses,
      :disputes,
      :context,
      :timestamp,
      :validation_metadata
    ])
    |> validate_required([:claim, :confidence])
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:prior_probability, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:evidence_count, greater_than_or_equal_to: 0)
    |> validate_claim_not_empty()
  end

  defp validate_claim_not_empty(changeset) do
    claim = get_field(changeset, :claim)

    if is_binary(claim) and String.trim(claim) == "" do
      add_error(changeset, :claim, "claim cannot be empty or whitespace only")
    else
      changeset
    end
  end

  # === Telemetry ===

  defp emit_hypothesis_created(%__MODULE__{} = hypothesis) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :hypothesis, :created],
      %{count: 1, confidence: hypothesis.confidence, evidence_count: hypothesis.evidence_count},
      %{status: hypothesis.status, aggregation_strategy: hypothesis.aggregation_strategy}
    )

    Logger.debug("Hypothesis created: id=#{hypothesis.id} confidence=#{hypothesis.confidence}")
    :ok
  end

  defp emit_evidence_added(%__MODULE__{} = hypothesis, added_count) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :hypothesis, :evidence_added],
      %{added_count: added_count, new_confidence: hypothesis.confidence},
      %{hypothesis_id: hypothesis.id, status: hypothesis.status}
    )

    :ok
  end

  defp emit_status_transition(%__MODULE__{status: from_status, id: id}, to_status) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :hypothesis, :status_transitioned],
      %{count: 1},
      %{hypothesis_id: id, from: from_status, to: to_status}
    )

    :ok
  end
end
