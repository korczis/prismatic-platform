defmodule PrismaticCompliance.Schema.Finding do
  @moduledoc """
  Compliance finding representing the assessment result for a requirement.

  A Finding captures the compliance status for a specific requirement,
  including the evidence that supports the finding, confidence levels,
  and any gaps identified.

  ## Structure

  - `id` - Unique finding identifier
  - `requirement_id` - ID of the assessed requirement
  - `status` - Compliance status
  - `confidence` - Confidence in the finding (0.0-1.0)
  - `supporting_evidence` - Evidence items supporting the finding
  - `gaps` - Identified compliance gaps
  - `recommendations` - Suggested remediation actions
  - `assessed_at` - When the finding was made

  ## Status Values

  - `:compliant` - Requirement is fully satisfied
  - `:partial` - Requirement is partially satisfied
  - `:non_compliant` - Requirement is not satisfied
  - `:not_assessed` - Cannot be assessed (insufficient evidence)

  ## Examples

      %Finding{
        id: "find-001",
        requirement_id: "NIS2-SEC-001",
        status: :partial,
        confidence: 0.75,
        supporting_evidence: [%Evidence{...}],
        gaps: ["Missing documented risk assessment procedure"],
        recommendations: ["Implement formal risk assessment process"],
        assessed_at: ~U[2025-01-15 10:30:00Z]
      }

  """

  alias PrismaticCompliance.Schema.Evidence

  @enforce_keys [:id, :requirement_id, :status]
  defstruct [
    :id,
    :requirement_id,
    :requirement_name,
    :status,
    :assessed_at,
    confidence: 0.0,
    supporting_evidence: [],
    gaps: [],
    recommendations: [],
    metadata: %{}
  ]

  @type status :: :compliant | :partial | :non_compliant | :not_assessed

  @type t :: %__MODULE__{
          id: String.t(),
          requirement_id: String.t(),
          requirement_name: String.t() | nil,
          status: status(),
          confidence: float(),
          supporting_evidence: [Evidence.t()],
          gaps: [String.t()],
          recommendations: [String.t()],
          assessed_at: DateTime.t() | nil,
          metadata: map()
        }

  @doc """
  Creates a new Finding struct.

  ## Examples

      Finding.new(
        id: "find-001",
        requirement_id: "NIS2-SEC-001",
        status: :compliant
      )

  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

iex> PrismaticCompliance.Schema.Finding.new(%{})
    result

iex> PrismaticCompliance.Schema.Finding.new(%{})
    result

iex> PrismaticCompliance.Schema.Finding.new(%{})
    result
  """
  def new(attrs) do
    attrs =
      attrs
      |> Keyword.put_new(:assessed_at, DateTime.utc_now() |> DateTime.truncate(:second))

    struct!(__MODULE__, attrs)
  end

  @doc """
  Creates a compliant finding for a requirement.

  ## Examples

      Finding.compliant("NIS2-SEC-001", evidence_list, confidence: 0.95)

  """
  @spec compliant(String.t(), [Evidence.t()], keyword()) :: t()
  @doc """
  Executes compliant.

iex> PrismaticCompliance.Schema.Finding.compliant("id_1", "id_1", arg_1)
    result

iex> PrismaticCompliance.Schema.Finding.compliant("id_2", "id_2", arg_2)
    result

iex> PrismaticCompliance.Schema.Finding.compliant("id_3", "id_3", arg_3)
    result
  """
  def compliant(requirement_id, evidence, opts \\ []) do
    new(
      id: generate_id(requirement_id, :compliant),
      requirement_id: requirement_id,
      requirement_name: Keyword.get(opts, :requirement_name),
      status: :compliant,
      confidence: Keyword.get(opts, :confidence, 1.0),
      supporting_evidence: evidence,
      metadata: Keyword.get(opts, :metadata, %{})
    )
  end

  @doc """
  Creates a non-compliant finding for a requirement.

  ## Examples

      Finding.non_compliant("NIS2-SEC-001",
        gaps: ["Missing documentation"],
        recommendations: ["Create risk assessment document"]
      )

  """
  @spec non_compliant(String.t(), keyword()) :: t()
  @doc """
  Executes non compliant.

iex> PrismaticCompliance.Schema.Finding.non_compliant("id_1", arg_1)
    result

iex> PrismaticCompliance.Schema.Finding.non_compliant("id_2", arg_2)
    result

iex> PrismaticCompliance.Schema.Finding.non_compliant("id_3", arg_3)
    result
  """
  def non_compliant(requirement_id, opts \\ []) do
    new(
      id: generate_id(requirement_id, :non_compliant),
      requirement_id: requirement_id,
      requirement_name: Keyword.get(opts, :requirement_name),
      status: :non_compliant,
      confidence: Keyword.get(opts, :confidence, 1.0),
      gaps: Keyword.get(opts, :gaps, []),
      recommendations: Keyword.get(opts, :recommendations, []),
      metadata: Keyword.get(opts, :metadata, %{})
    )
  end

  @doc """
  Creates a partial compliance finding.

  ## Examples

      Finding.partial("NIS2-SEC-001", evidence_list,
        gaps: ["Incomplete risk documentation"],
        confidence: 0.6
      )

  """
  @spec partial(String.t(), [Evidence.t()], keyword()) :: t()
  @doc """
  Executes partial.

iex> PrismaticCompliance.Schema.Finding.partial("id_1", "id_1", arg_1)
    result

iex> PrismaticCompliance.Schema.Finding.partial("id_2", "id_2", arg_2)
    result

iex> PrismaticCompliance.Schema.Finding.partial("id_3", "id_3", arg_3)
    result
  """
  def partial(requirement_id, evidence, opts \\ []) do
    new(
      id: generate_id(requirement_id, :partial),
      requirement_id: requirement_id,
      requirement_name: Keyword.get(opts, :requirement_name),
      status: :partial,
      confidence: Keyword.get(opts, :confidence, 0.5),
      supporting_evidence: evidence,
      gaps: Keyword.get(opts, :gaps, []),
      recommendations: Keyword.get(opts, :recommendations, []),
      metadata: Keyword.get(opts, :metadata, %{})
    )
  end

  @doc """
  Creates a not-assessed finding when insufficient evidence exists.

  ## Examples

      Finding.not_assessed("NIS2-SEC-001",
        reason: "No relevant evidence in investigation results"
      )

  """
  @spec not_assessed(String.t(), keyword()) :: t()
  @doc """
  Executes not assessed.

iex> PrismaticCompliance.Schema.Finding.not_assessed("id_1", arg_1)
    result

iex> PrismaticCompliance.Schema.Finding.not_assessed("id_2", arg_2)
    result

iex> PrismaticCompliance.Schema.Finding.not_assessed("id_3", arg_3)
    result
  """
  def not_assessed(requirement_id, opts \\ []) do
    reason = Keyword.get(opts, :reason, "Insufficient evidence for assessment")

    new(
      id: generate_id(requirement_id, :not_assessed),
      requirement_id: requirement_id,
      requirement_name: Keyword.get(opts, :requirement_name),
      status: :not_assessed,
      confidence: 0.0,
      gaps: [reason],
      recommendations: ["Gather additional evidence for assessment"],
      metadata: Map.put(Keyword.get(opts, :metadata, %{}), :reason, reason)
    )
  end

  @doc """
  Returns true if the finding indicates compliance.

  ## Examples

      Finding.compliant?(finding)
      true

  """
  @spec compliant?(t()) :: boolean()
  def compliant?(%__MODULE__{status: :compliant}), do: true
  def compliant?(_), do: false

  @doc """
  Returns true if the finding indicates non-compliance.

  ## Examples

      Finding.non_compliant?(finding)
      true

  """
  @spec non_compliant?(t()) :: boolean()
  def non_compliant?(%__MODULE__{status: :non_compliant}), do: true
  def non_compliant?(_), do: false

  @doc """
  Returns the number of supporting evidence items.

  ## Examples

      Finding.evidence_count(finding)
      3

  """
  @spec evidence_count(t()) :: non_neg_integer()
  @doc """
  Executes evidence count.

iex> PrismaticCompliance.Schema.Finding.evidence_count(%nil{})
    result

iex> PrismaticCompliance.Schema.Finding.evidence_count(%nil{})
    result

iex> PrismaticCompliance.Schema.Finding.evidence_count(%nil{})
    result
  """
  def evidence_count(%__MODULE__{supporting_evidence: evidence}) do
    length(evidence)
  end

  @doc """
  Returns the number of identified gaps.

  ## Examples

      Finding.gap_count(finding)
      2

  """
  @spec gap_count(t()) :: non_neg_integer()
  @doc """
  Executes gap count.

iex> PrismaticCompliance.Schema.Finding.gap_count(%nil{})
    result

iex> PrismaticCompliance.Schema.Finding.gap_count(%nil{})
    result

iex> PrismaticCompliance.Schema.Finding.gap_count(%nil{})
    result
  """
  def gap_count(%__MODULE__{gaps: gaps}) do
    length(gaps)
  end

  @doc """
  Calculates a severity score based on status and confidence.

  Higher scores indicate more severe compliance issues.
  Scale: 0.0 (fully compliant) to 1.0 (critical non-compliance)

  ## Examples

      Finding.severity_score(non_compliant_finding)
      0.95

  """
  @spec severity_score(t()) :: float()
  def severity_score(%__MODULE__{status: status, confidence: confidence}) do
    base_score =
      case status do
        :compliant -> 0.0
        :partial -> 0.4
        :non_compliant -> 0.8
        :not_assessed -> 0.5
      end

    Float.round(base_score * confidence, 2)
  end

  # Private Functions

  defp generate_id(requirement_id, status) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    "find-#{requirement_id}-#{status}-#{timestamp}"
  end
end
