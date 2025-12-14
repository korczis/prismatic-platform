defmodule Prismatic.Epistemic.Assertion do
  @moduledoc """
  Epistemic assertion with full provenance chain.

  An assertion is a claim about reality, backed by evidence. Unlike raw data,
  assertions carry semantic meaning and can be triangulated across sources.

  ## Assertion Contract

  Every assertion MUST have:
  - `claim` - The statement being made (atom)
  - `subject` - Entity the claim is about
  - `value` - The claimed value
  - `source_id` - Which source produced this
  - `artifact_hash` - Hash linking to raw evidence
  - `extraction_path` - How the claim was derived
  - `confidence` - Float 0.0-1.0
  - `timestamp` - When assertion was created

  ## Confidence Calculation

  Final confidence = source_base_confidence × extraction_quality × recency_factor

  ## GitLab Tracking

  - EPIC: #119 Epistemic Pipeline B+A
  - Issue: #121 EP-002 Ingestion Contract Architecture
  """

  alias Prismatic.Epistemic.SourceSpec

  @type claim_type ::
          :domain_resolves_to_ip
          | :domain_has_mx
          | :domain_has_nameserver
          | :domain_has_web_presence
          | :company_exists_in_registry
          | :company_has_legal_form
          | :company_has_statutory_representative
          | :email_linked_to_account
          | :person_has_public_code_activity
          | atom()

  @type t :: %__MODULE__{
          id: String.t(),
          claim: claim_type(),
          subject: map(),
          value: term(),
          source_id: atom(),
          artifact_hash: String.t(),
          extraction_path: String.t() | nil,
          confidence: float(),
          created_at: DateTime.t(),
          metadata: map()
        }

  defstruct [
    :id,
    :claim,
    :subject,
    :value,
    :source_id,
    :artifact_hash,
    :extraction_path,
    :confidence,
    :created_at,
    :metadata
  ]

  @doc """
  Create a new assertion with automatic confidence calculation.
  """
  @spec new(claim_type(), map(), term(), atom(), String.t(), keyword()) :: t()
  def new(claim, subject, value, source_id, artifact_hash, opts \\ []) do
    base_confidence = SourceSpec.base_confidence(source_id)
    extraction_quality = Keyword.get(opts, :extraction_quality, 1.0)
    final_confidence = calculate_confidence(base_confidence, extraction_quality)

    %__MODULE__{
      id: generate_id(),
      claim: claim,
      subject: subject,
      value: value,
      source_id: source_id,
      artifact_hash: artifact_hash,
      extraction_path: Keyword.get(opts, :extraction_path),
      confidence: final_confidence,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Check if two assertions conflict (same claim, same subject, different values).
  """
  @spec conflicts_with?(t(), t()) :: boolean()
  def conflicts_with?(
        %__MODULE__{claim: claim, subject: subject, value: value1},
        %__MODULE__{claim: claim, subject: subject, value: value2}
      ) do
    value1 != value2
  end

  def conflicts_with?(_, _), do: false

  @doc """
  Check if assertion is from an authoritative source.
  """
  @spec authoritative?(t()) :: boolean()
  def authoritative?(%__MODULE__{confidence: confidence}) when confidence >= 0.8, do: true
  def authoritative?(_), do: false

  @doc """
  Get source volatility for this assertion.
  """
  @spec volatility(t()) :: :low | :medium | :high | :unknown
  def volatility(%__MODULE__{source_id: source_id}) do
    case SourceSpec.get(source_id) do
      nil -> :unknown
      spec -> spec.trust_profile.volatility
    end
  end

  @doc """
  Group assertions by claim type.
  """
  @spec group_by_claim([t()]) :: %{claim_type() => [t()]}
  def group_by_claim(assertions) do
    Enum.group_by(assertions, & &1.claim)
  end

  @doc """
  Group assertions by subject.
  """
  @spec group_by_subject([t()]) :: %{map() => [t()]}
  def group_by_subject(assertions) do
    Enum.group_by(assertions, & &1.subject)
  end

  # Private functions

  defp generate_id do
    "assertion_#{System.unique_integer([:positive])}_#{:erlang.phash2(self())}"
  end

  defp calculate_confidence(base_confidence, extraction_quality) do
    min(1.0, base_confidence * extraction_quality)
  end
end
