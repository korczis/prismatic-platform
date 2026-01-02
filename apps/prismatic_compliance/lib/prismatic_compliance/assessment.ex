defmodule PrismaticCompliance.Assessment do
  @moduledoc """
  Assessment result containing all findings for a compliance framework.

  An Assessment represents the complete compliance evaluation for a set of
  IR/PVM investigation results against a compliance framework.

  ## Structure

  - `id` - Unique assessment identifier
  - `framework` - The compliance framework assessed against
  - `findings` - List of findings for each requirement
  - `evidence` - All evidence used in the assessment
  - `assessed_at` - When the assessment was performed
  - `options` - Options used during assessment
  - `metadata` - Additional assessment metadata

  ## Examples

      %Assessment{
        id: "assess-001",
        framework: %Framework{id: :nis2, ...},
        findings: [%Finding{...}, ...],
        evidence: [%Evidence{...}, ...],
        assessed_at: ~U[2025-01-15 10:30:00Z],
        options: [confidence_threshold: 0.7],
        metadata: %{investigation_id: "inv-123"}
      }

  """

  alias PrismaticCompliance.Schema.{Framework, Finding, Evidence}

  @enforce_keys [:id, :framework, :findings, :evidence, :assessed_at]
  defstruct [
    :id,
    :framework,
    :findings,
    :evidence,
    :assessed_at,
    options: [],
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          framework: Framework.t(),
          findings: [Finding.t()],
          evidence: [Evidence.t()],
          assessed_at: DateTime.t(),
          options: keyword(),
          metadata: map()
        }

  @doc """
  Creates a new Assessment struct.

  ## Examples

      Assessment.new(framework, findings, evidence, opts)

  """
  @spec new(Framework.t(), [Finding.t()], [Evidence.t()], keyword()) :: t()
  @doc """
  Executes new.

iex> PrismaticCompliance.Assessment.new(match_1, arg_1, "id_1", arg_1)
    result

iex> PrismaticCompliance.Assessment.new(match_2, arg_2, "id_2", arg_2)
    result

iex> PrismaticCompliance.Assessment.new(match_3, arg_3, "id_3", arg_3)
    result
  """
  def new(%Framework{} = framework, findings, evidence, opts \\ []) do
    %__MODULE__{
      id: generate_id(framework),
      framework: framework,
      findings: findings,
      evidence: evidence,
      assessed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      options: opts,
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Returns findings filtered by status.

  ## Examples

      Assessment.findings_by_status(assessment, :non_compliant)
      [%Finding{status: :non_compliant, ...}]

  """
  @spec findings_by_status(t(), Finding.status()) :: [Finding.t()]
  @doc """
  Executes findings by status.

iex> PrismaticCompliance.Assessment.findings_by_status(%nil{}, arg_1)
    result

iex> PrismaticCompliance.Assessment.findings_by_status(%nil{}, arg_2)
    result

iex> PrismaticCompliance.Assessment.findings_by_status(%nil{}, arg_3)
    result
  """
  def findings_by_status(%__MODULE__{findings: findings}, status) do
    Enum.filter(findings, &(&1.status == status))
  end

  @doc """
  Returns the overall compliance status for the assessment.

  - `:compliant` - All requirements are compliant
  - `:partial` - Some requirements are non-compliant or partial
  - `:non_compliant` - Critical requirements are non-compliant
  - `:not_assessed` - No findings could be made

  ## Examples

      Assessment.overall_status(assessment)
      :partial

  """
  @spec overall_status(t()) :: Finding.status()
  @doc """
  Executes overall status.

iex> PrismaticCompliance.Assessment.overall_status(%nil{})
    result

iex> PrismaticCompliance.Assessment.overall_status(%nil{})
    result

iex> PrismaticCompliance.Assessment.overall_status(%nil{})
    result
  """
  def overall_status(%__MODULE__{findings: findings}) do
    cond do
      Enum.empty?(findings) ->
        :not_assessed

      Enum.all?(findings, &Finding.compliant?/1) ->
        :compliant

      has_critical_non_compliance?(findings) ->
        :non_compliant

      Enum.any?(findings, &(&1.status in [:non_compliant, :partial])) ->
        :partial

      true ->
        :not_assessed
    end
  end

  @doc """
  Calculates the overall compliance score.

  Score is between 0.0 (fully non-compliant) and 1.0 (fully compliant).
  Partial compliance counts as 0.5.

  ## Examples

      Assessment.compliance_score(assessment)
      0.72

  """
  @spec compliance_score(t()) :: float()
  @doc """
  Executes compliance score.

iex> PrismaticCompliance.Assessment.compliance_score(%nil{})
    result

iex> PrismaticCompliance.Assessment.compliance_score(%nil{})
    result

iex> PrismaticCompliance.Assessment.compliance_score(%nil{})
    result
  """
  def compliance_score(%__MODULE__{findings: findings}) do
    if Enum.empty?(findings) do
      0.0
    else
      score =
        findings
        |> Enum.map(fn finding ->
          case finding.status do
            :compliant -> 1.0
            :partial -> 0.5
            :non_compliant -> 0.0
            :not_assessed -> 0.0
          end
        end)
        |> Enum.sum()

      Float.round(score / length(findings), 2)
    end
  end

  @doc """
  Returns all identified gaps across findings.

  ## Examples

      Assessment.all_gaps(assessment)
      ["Missing documentation", "Incomplete process", ...]

  """
  @spec all_gaps(t()) :: [String.t()]
  @doc """
  Executes all gaps.

iex> PrismaticCompliance.Assessment.all_gaps(%nil{})
    result

iex> PrismaticCompliance.Assessment.all_gaps(%nil{})
    result

iex> PrismaticCompliance.Assessment.all_gaps(%nil{})
    result
  """
  def all_gaps(%__MODULE__{findings: findings}) do
    findings
    |> Enum.flat_map(& &1.gaps)
    |> Enum.uniq()
  end

  @doc """
  Returns all recommendations across findings.

  ## Examples

      Assessment.all_recommendations(assessment)
      ["Implement risk assessment", "Document procedures", ...]

  """
  @spec all_recommendations(t()) :: [String.t()]
  @doc """
  Executes all recommendations.

iex> PrismaticCompliance.Assessment.all_recommendations(%nil{})
    result

iex> PrismaticCompliance.Assessment.all_recommendations(%nil{})
    result

iex> PrismaticCompliance.Assessment.all_recommendations(%nil{})
    result
  """
  def all_recommendations(%__MODULE__{findings: findings}) do
    findings
    |> Enum.flat_map(& &1.recommendations)
    |> Enum.uniq()
  end

  @doc """
  Returns evidence items used in compliant findings.

  ## Examples

      Assessment.evidence_for_compliance(assessment)
      [%Evidence{...}]

  """
  @spec evidence_for_compliance(t()) :: [Evidence.t()]
  @doc """
  Executes evidence for compliance.

iex> PrismaticCompliance.Assessment.evidence_for_compliance(%nil{})
    result

iex> PrismaticCompliance.Assessment.evidence_for_compliance(%nil{})
    result

iex> PrismaticCompliance.Assessment.evidence_for_compliance(%nil{})
    result
  """
  def evidence_for_compliance(%__MODULE__{findings: findings}) do
    findings
    |> Enum.filter(&Finding.compliant?/1)
    |> Enum.flat_map(& &1.supporting_evidence)
    |> Enum.uniq_by(& &1.id)
  end

  @doc """
  Groups findings by requirement category.

  ## Examples

      Assessment.findings_by_category(assessment)
      %{
        "Security Measures" => [%Finding{...}],
        "Incident Reporting" => [%Finding{...}]
      }

  """
  @spec findings_by_category(t()) :: %{String.t() => [Finding.t()]}
  def findings_by_category(%__MODULE__{framework: framework, findings: findings}) do
    category_map =
      framework.requirements
      |> Enum.map(&{&1.id, &1.category})
      |> Map.new()

    Enum.group_by(findings, fn finding ->
      Map.get(category_map, finding.requirement_id, "Other")
    end)
  end

  @doc """
  Returns findings sorted by severity (most severe first).

  ## Examples

      Assessment.findings_by_severity(assessment)
      [%Finding{status: :non_compliant, ...}, %Finding{status: :partial, ...}, ...]

  """
  @spec findings_by_severity(t()) :: [Finding.t()]
  @doc """
  Executes findings by severity.

iex> PrismaticCompliance.Assessment.findings_by_severity(%nil{})
    result

iex> PrismaticCompliance.Assessment.findings_by_severity(%nil{})
    result

iex> PrismaticCompliance.Assessment.findings_by_severity(%nil{})
    result
  """
  def findings_by_severity(%__MODULE__{findings: findings}) do
    Enum.sort_by(findings, &Finding.severity_score/1, :desc)
  end

  @doc """
  Returns a summary map of the assessment.

  ## Examples

      Assessment.summary(assessment)
      %{
        framework: :nis2,
        total_requirements: 25,
        compliant: 18,
        non_compliant: 4,
        partial: 2,
        not_assessed: 1,
        compliance_score: 0.72,
        gaps_count: 6,
        recommendations_count: 8
      }

  """
  @spec summary(t()) :: map()
  @doc """
  Executes summary.

iex> PrismaticCompliance.Assessment.summary(match_1)
    result

iex> PrismaticCompliance.Assessment.summary(match_2)
    result

iex> PrismaticCompliance.Assessment.summary(match_3)
    result
  """
  def summary(%__MODULE__{} = assessment) do
    findings = assessment.findings

    %{
      framework: assessment.framework.id,
      framework_name: assessment.framework.name,
      total_requirements: length(findings),
      compliant: Enum.count(findings, &(&1.status == :compliant)),
      non_compliant: Enum.count(findings, &(&1.status == :non_compliant)),
      partial: Enum.count(findings, &(&1.status == :partial)),
      not_assessed: Enum.count(findings, &(&1.status == :not_assessed)),
      compliance_score: compliance_score(assessment),
      overall_status: overall_status(assessment),
      gaps_count: length(all_gaps(assessment)),
      recommendations_count: length(all_recommendations(assessment)),
      assessed_at: assessment.assessed_at
    }
  end

  # Private Functions

  defp generate_id(%Framework{id: framework_id}) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    "assess-#{framework_id}-#{timestamp}"
  end

  defp has_critical_non_compliance?(findings) do
    # Check if any critical requirements are non-compliant
    # This would be enhanced to check requirement priority
    Enum.any?(findings, fn finding ->
      finding.status == :non_compliant and
        Map.get(finding.metadata, :priority) == :critical
    end)
  end
end
