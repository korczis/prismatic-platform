defmodule Prismatic.OSINT.Summary do
  @moduledoc """
  Summary of a completed due diligence investigation.

  Aggregates findings from all providers into a final recommendation and risk assessment.

  ## Fields

  - `:investigation_id` - UUID of the investigation
  - `:subject` - The entity that was investigated
  - `:recommendation` - Final GO/NO_GO/CONDITIONAL_GO decision
  - `:overall_risk` - Aggregate risk level across all findings
  - `:confidence` - Aggregate confidence score (0.0 - 1.0)
  - `:findings_count` - Total number of findings discovered
  - `:critical_flags` - List of critical-risk findings
  - `:providers_used` - List of provider names that contributed
  - `:started_at` - Investigation start timestamp
  - `:completed_at` - Investigation completion timestamp
  - `:duration_seconds` - Total investigation duration

  ## Recommendations

  - `:go` - Proceed with transaction, minimal risk identified
  - `:no_go` - Abort transaction, critical risks identified
  - `:conditional_go` - Proceed with caution, medium risks require mitigation

  ## Examples

      iex> %Prismatic.OSINT.Summary{
      ...>   investigation_id: "550e8400-e29b-41d4-a716-446655440000",
      ...>   subject: %{name: "REDACTED s.r.o.", ico: "24138819"},
      ...>   recommendation: :conditional_go,
      ...>   overall_risk: :medium,
      ...>   confidence: 0.87,
      ...>   findings_count: 12,
      ...>   critical_flags: [%Finding{title: "Ownership Change", ...}],
      ...>   providers_used: [:ares, :justice_cz, :google_news],
      ...>   started_at: ~U[2025-10-04 12:00:00Z],
      ...>   completed_at: ~U[2025-10-04 12:05:30Z],
      ...>   duration_seconds: 330
      ...> }
  """

  alias Prismatic.OSINT.Finding

  @enforce_keys [:investigation_id, :subject, :recommendation]

  @type recommendation :: :go | :no_go | :conditional_go
  @type risk_level :: :low | :medium | :high | :critical

  @type t :: %__MODULE__{
          investigation_id: String.t(),
          subject: String.t() | map(),
          recommendation: recommendation(),
          overall_risk: risk_level() | nil,
          confidence: float() | nil,
          findings_count: non_neg_integer(),
          critical_flags: [Finding.t()],
          providers_used: [atom()],
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_seconds: non_neg_integer() | nil
        }

  defstruct [
    :investigation_id,
    :subject,
    :recommendation,
    :overall_risk,
    :confidence,
    findings_count: 0,
    critical_flags: [],
    providers_used: [],
    started_at: nil,
    completed_at: nil,
    duration_seconds: nil
  ]

  @doc """
  Creates a summary from a list of findings.

  Automatically calculates:
  - Overall risk level (max of all findings)
  - Average confidence
  - Recommendation based on risk levels
  - Critical flags extraction

  ## Examples

      iex> findings = [
      ...>   %Finding{risk_level: :high, confidence: 0.9, ...},
      ...>   %Finding{risk_level: :medium, confidence: 0.8, ...}
      ...> ]
      iex> Prismatic.OSINT.Summary.from_findings(
      ...>   investigation_id: "...",
      ...>   subject: "REDACTED",
      ...>   findings: findings,
      ...>   providers: [:ares, :justice_cz]
      ...> )
      %Prismatic.OSINT.Summary{recommendation: :conditional_go, overall_risk: :high, ...}
  """
  @spec from_findings(keyword()) :: t()
  def from_findings(opts) do
    investigation_id = Keyword.fetch!(opts, :investigation_id)
    subject = Keyword.fetch!(opts, :subject)
    findings = Keyword.get(opts, :findings, [])
    providers = Keyword.get(opts, :providers, [])
    started_at = Keyword.get(opts, :started_at)

    completed_at =
      Keyword.get(opts, :completed_at, DateTime.utc_now() |> DateTime.truncate(:second))

    overall_risk = calculate_overall_risk(findings)
    avg_confidence = calculate_average_confidence(findings)
    critical_flags = Enum.filter(findings, &(&1.risk_level in [:critical, :high]))
    recommendation = determine_recommendation(overall_risk, critical_flags)

    duration_seconds =
      if started_at && completed_at do
        DateTime.diff(completed_at, started_at, :second)
      else
        nil
      end

    %__MODULE__{
      investigation_id: investigation_id,
      subject: subject,
      recommendation: recommendation,
      overall_risk: overall_risk,
      confidence: avg_confidence,
      findings_count: Enum.count(findings),
      critical_flags: critical_flags,
      providers_used: providers,
      started_at: started_at,
      completed_at: completed_at,
      duration_seconds: duration_seconds
    }
  end

  @doc """
  Converts summary to JSON-serializable map.

  ## Examples

      iex> summary = %Prismatic.OSINT.Summary{
      ...>   investigation_id: "123",
      ...>   subject: "Test",
      ...>   recommendation: :go
      ...> }
      iex> Prismatic.OSINT.Summary.to_map(summary)
      %{investigation_id: "123", subject: "Test", recommendation: "go", ...}
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = summary) do
    %{
      investigation_id: summary.investigation_id,
      subject: summary.subject,
      recommendation: to_string(summary.recommendation),
      overall_risk: summary.overall_risk && to_string(summary.overall_risk),
      confidence: summary.confidence,
      findings_count: summary.findings_count,
      critical_flags_count: Enum.count(summary.critical_flags),
      critical_flags: Enum.map(summary.critical_flags, &Finding.to_map/1),
      providers_used: Enum.map(summary.providers_used, &to_string/1),
      started_at: summary.started_at,
      completed_at: summary.completed_at,
      duration_seconds: summary.duration_seconds
    }
  end

  @doc """
  Returns UI badge color for recommendation.

  ## Examples

      iex> Prismatic.OSINT.Summary.recommendation_color(:go)
      "green"

      iex> Prismatic.OSINT.Summary.recommendation_color(:no_go)
      "red"
  """
  @spec recommendation_color(recommendation()) :: String.t()
  def recommendation_color(:go), do: "green"
  def recommendation_color(:no_go), do: "red"
  def recommendation_color(:conditional_go), do: "yellow"

  @doc """
  Returns human-readable recommendation label.

  ## Examples

      iex> Prismatic.OSINT.Summary.recommendation_label(:conditional_go)
      "CONDITIONAL GO"
  """
  @spec recommendation_label(recommendation()) :: String.t()
  def recommendation_label(:go), do: "GO"
  def recommendation_label(:no_go), do: "NO GO"
  def recommendation_label(:conditional_go), do: "CONDITIONAL GO"

  # Private helpers

  defp calculate_overall_risk([]), do: :low

  defp calculate_overall_risk(findings) do
    findings
    |> Enum.map(& &1.risk_level)
    |> Enum.max_by(&risk_severity/1, fn -> :low end)
  end

  defp risk_severity(:critical), do: 4
  defp risk_severity(:high), do: 3
  defp risk_severity(:medium), do: 2
  defp risk_severity(:low), do: 1

  defp calculate_average_confidence([]), do: 0.0

  defp calculate_average_confidence(findings) do
    sum = Enum.reduce(findings, 0.0, fn f, acc -> acc + (f.confidence || 0.0) end)
    sum / Enum.count(findings)
  end

  defp determine_recommendation(:critical, _), do: :no_go

  defp determine_recommendation(:high, critical_flags) do
    if Enum.count(critical_flags) >= 2 do
      :no_go
    else
      :conditional_go
    end
  end

  defp determine_recommendation(:medium, _), do: :conditional_go
  defp determine_recommendation(:low, _), do: :go
end
