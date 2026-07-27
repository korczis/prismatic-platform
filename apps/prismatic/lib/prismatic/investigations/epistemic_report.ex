defmodule Prismatic.Investigations.EpistemicReport do
  @moduledoc """
  EpistemicReport schema for final investigation reports.

  An EpistemicReport represents the synthesized output of an epistemic run,
  aggregating all OSINT data, analysis results, and evidence into a structured,
  human-readable format suitable for UI display and export.

  ## Report Structure

  The report contains:
  - **Summary**: Executive summary of findings
  - **Sections**: Organized content sections with confidence scores
  - **Sources**: All OSINT sources referenced
  - **Risk Assessment**: Aggregated risk analysis
  - **Evidence**: Key evidence items supporting conclusions
  - **Metadata**: Report generation metadata

  ## Sections Format

  Each section in the `sections` list contains:
  ```elixir
  %{
    title: "Section Title",
    content: "Section content text",
    confidence: 0.85,
    sources: ["source-1", "source-2"],
    subsections: [...]  # Optional nested sections
  }
  ```

  ## Export Formats

  Supported export formats:
  - `:markdown` - Markdown document (always available)
  - `:pdf` - PDF document (requires PDF generation service)
  - `:json` - JSON structured data
  - `:html` - HTML document

  ## Examples

      # Create report
      %EpistemicReport{}
      |> EpistemicReport.changeset(%{
        case_id: case_id,
        run_id: run_id,
        summary: "Investigation complete. High confidence findings.",
        sections: [
          %{
            title: "Email Analysis",
            content: "Email found in 3 data breaches...",
            confidence: 0.9,
            sources: ["haveibeenpwned", "hunter.io"]
          }
        ],
        export_formats: [:markdown, :pdf]
      })
      |> Repo.insert()
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Investigations.{Case, EpistemicRun}

  @type export_format :: :markdown | :pdf | :json | :html
  @type section :: %{
          title: String.t(),
          content: String.t(),
          confidence: float(),
          sources: [String.t()],
          subsections: [section()] | nil
        }

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          case_id: Ecto.UUID.t(),
          run_id: Ecto.UUID.t(),
          summary: String.t(),
          sections: [section()],
          sources: [map()],
          risk_assessment: map(),
          evidence: [map()],
          export_formats: [export_format()],
          generated_at: DateTime.t(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "epistemic_reports" do
    belongs_to :case, Case
    belongs_to :epistemic_run, EpistemicRun, foreign_key: :run_id

    field :summary, :string
    field :sections, {:array, :map}, default: []
    field :sources, {:array, :map}, default: []
    field :risk_assessment, :map, default: %{}
    field :evidence, {:array, :map}, default: []

    # ADR-028 W3: structured claims with chain-of-custody keys; each claim
    # must reference the ir_result and/or raw artifact it derives from
    field :claims, {:array, :map}, default: []

    field :export_formats, {:array, Ecto.Enum},
      values: [:markdown, :pdf, :json, :html],
      default: [:markdown]

    field :generated_at, :utc_datetime
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for an EpistemicReport.

  ## Validations

  - `case_id` - required, must reference existing case
  - `run_id` - required, must reference existing run
  - `summary` - required, max 5000 characters
  - `sections` - required, must be list of section maps
  - `sources` - optional, list of source maps
  - `risk_assessment` - optional, risk data map
  - `evidence` - optional, list of evidence maps
  - `export_formats` - optional, defaults to [:markdown]
  - `generated_at` - optional, defaults to now

  ## Examples

      iex> EpistemicReport.changeset(%EpistemicReport{}, %{
      ...>   case_id: case_id,
      ...>   run_id: run_id,
      ...>   summary: "Summary text",
      ...>   sections: [%{title: "Section 1", content: "Content", confidence: 0.9}]
      ...> })
      %Ecto.Changeset{valid?: true}

      iex> EpistemicReport.changeset(%EpistemicReport{}, %{})
      %Ecto.Changeset{valid?: false}
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(report, attrs) do
    report
    |> cast(attrs, [
      :case_id,
      :run_id,
      :summary,
      :sections,
      :sources,
      :risk_assessment,
      :evidence,
      :claims,
      :export_formats,
      :generated_at,
      :metadata
    ])
    |> validate_required([:case_id, :run_id, :summary, :sections])
    |> validate_length(:summary, max: 5000)
    |> validate_sections_structure()
    |> validate_claims_structure()
    |> put_generated_at()
    |> foreign_key_constraint(:case_id)
    |> foreign_key_constraint(:run_id)
  end

  # ADR-028 W3: each claim must carry claim text plus at least one custody
  # link ("ir_result_id" and/or "artifact_hash"). The claims list itself is
  # optional (grandfathered reports have none), but no claim may enter the
  # store without a custody link.
  defp validate_claims_structure(changeset) do
    claims = get_field(changeset, :claims) || []

    invalid_index =
      Enum.find_index(claims, fn claim ->
        not (is_map(claim) and claim_text_present?(claim) and claim_custody_present?(claim))
      end)

    case invalid_index do
      nil ->
        changeset

      index ->
        add_error(
          changeset,
          :claims,
          "claim at index #{index} must have \"text\" and at least one custody link " <>
            "(\"ir_result_id\" or \"artifact_hash\") — ADR-028 W3"
        )
    end
  end

  defp claim_text_present?(claim) do
    text = Map.get(claim, "text") || Map.get(claim, :text)
    is_binary(text) and text != ""
  end

  defp claim_custody_present?(claim) do
    Enum.any?(
      ["ir_result_id", :ir_result_id, "artifact_hash", :artifact_hash],
      fn key ->
        case Map.get(claim, key) do
          value when is_binary(value) and value != "" -> true
          _ -> false
        end
      end
    )
  end

  @doc """
  Add section to report.

  ## Examples

      iex> EpistemicReport.add_section(report, %{
      ...>   title: "New Section",
      ...>   content: "Content",
      ...>   confidence: 0.85
      ...> })
      %Ecto.Changeset{valid?: true}
  """
  @spec add_section(t(), section()) :: Ecto.Changeset.t()
  def add_section(report, section) do
    sections = report.sections ++ [section]

    report
    |> change(sections: sections, updated_at: DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Add source to report sources list.

  ## Examples

      iex> EpistemicReport.add_source(report, %{
      ...>   name: "HaveIBeenPwned",
      ...>   url: "https://haveibeenpwned.com",
      ...>   accessed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      ...> })
      %Ecto.Changeset{valid?: true}
  """
  @spec add_source(t(), map()) :: Ecto.Changeset.t()
  def add_source(report, source) do
    sources = report.sources ++ [source]

    report
    |> change(sources: sources, updated_at: DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Set risk assessment.

  ## Examples

      iex> EpistemicReport.set_risk_assessment(report, %{
      ...>   overall_risk: "medium",
      ...>   factors: ["data_breach", "public_exposure"],
      ...>   score: 0.65
      ...> })
      %Ecto.Changeset{valid?: true}
  """
  @spec set_risk_assessment(t(), map()) :: Ecto.Changeset.t()
  def set_risk_assessment(report, risk_assessment) do
    report
    |> change(
      risk_assessment: risk_assessment,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    )
  end

  @doc """
  Add evidence item.

  ## Examples

      iex> EpistemicReport.add_evidence(report, %{
      ...>   type: "verification",
      ...>   description: "Email verified in public database",
      ...>   confidence: 0.95,
      ...>   source: "hunter.io"
      ...> })
      %Ecto.Changeset{valid?: true}
  """
  @spec add_evidence(t(), map()) :: Ecto.Changeset.t()
  def add_evidence(report, evidence_item) do
    evidence = report.evidence ++ [evidence_item]

    report
    |> change(evidence: evidence, updated_at: DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Generate markdown export of report.

  ## Examples

      iex> EpistemicReport.to_markdown(report)
      "# Epistemic OSINT Report\\n\\n## Summary\\n..."
  """
  @spec to_markdown(t()) :: String.t()
  def to_markdown(report) do
    """
    # Epistemic OSINT Report

    **Generated**: #{format_datetime(report.generated_at)}
    **Report ID**: #{report.id}

    ## Summary

    #{report.summary}

    ## Findings

    #{render_sections_markdown(report.sections)}

    ## Sources

    #{render_sources_markdown(report.sources)}

    ## Risk Assessment

    #{render_risk_assessment_markdown(report.risk_assessment)}

    ## Evidence

    #{render_evidence_markdown(report.evidence)}

    ---
    *Generated by Prismatic Platform Epistemic Intelligence System*
    """
  end

  # Private Functions

  @spec validate_sections_structure(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_sections_structure(changeset) do
    case get_field(changeset, :sections) do
      nil ->
        changeset

      sections when is_list(sections) ->
        if Enum.all?(sections, &valid_section?/1) do
          changeset
        else
          add_error(changeset, :sections, "must be list of valid section maps")
        end

      _ ->
        add_error(changeset, :sections, "must be a list")
    end
  end

  @spec valid_section?(map()) :: boolean()
  defp valid_section?(section) when is_map(section) do
    Map.has_key?(section, :title) and
      Map.has_key?(section, :content) and
      Map.has_key?(section, :confidence)
  end

  defp valid_section?(_), do: false

  @spec put_generated_at(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp put_generated_at(changeset) do
    case get_field(changeset, :generated_at) do
      nil ->
        put_change(changeset, :generated_at, DateTime.utc_now() |> DateTime.truncate(:second))

      _ ->
        changeset
    end
  end

  @spec format_datetime(DateTime.t() | nil) :: String.t()
  defp format_datetime(nil), do: "N/A"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  @spec render_sections_markdown([section()]) :: String.t()
  defp render_sections_markdown(sections) do
    sections
    |> Enum.with_index(1)
    |> Enum.map(fn {section, idx} ->
      """
      ### #{idx}. #{section.title}

      **Confidence**: #{Float.round(section.confidence * 100, 1)}%

      #{section.content}

      #{if Map.get(section, :sources), do: "*Sources: #{Enum.join(section.sources, ", ")}*", else: ""}
      """
    end)
    |> Enum.join("\n\n")
  end

  @spec render_sources_markdown([map()]) :: String.t()
  defp render_sources_markdown([]), do: "No sources recorded."

  defp render_sources_markdown(sources) do
    sources
    |> Enum.with_index(1)
    |> Enum.map(fn {source, idx} ->
      "#{idx}. **#{Map.get(source, :name, "Unknown")}** - #{Map.get(source, :url, "N/A")}"
    end)
    |> Enum.join("\n")
  end

  @spec render_risk_assessment_markdown(map()) :: String.t()
  defp render_risk_assessment_markdown(risk) when risk == %{} do
    "No risk assessment available."
  end

  defp render_risk_assessment_markdown(risk) do
    """
    **Overall Risk Level**: #{Map.get(risk, :overall_risk, "N/A")}
    **Risk Score**: #{if Map.get(risk, :score), do: Float.round(risk.score * 100, 1), else: "N/A"}%

    #{if Map.get(risk, :factors), do: "**Factors**: #{Enum.join(risk.factors, ", ")}", else: ""}
    """
  end

  @spec render_evidence_markdown([map()]) :: String.t()
  defp render_evidence_markdown([]), do: "No evidence recorded."

  defp render_evidence_markdown(evidence) do
    evidence
    |> Enum.with_index(1)
    |> Enum.map(fn {item, idx} ->
      """
      #{idx}. **#{Map.get(item, :type, "Evidence")}** (Confidence: #{Float.round(Map.get(item, :confidence, 0.0) * 100, 1)}%)
         #{Map.get(item, :description, "No description")}
         *Source: #{Map.get(item, :source, "Unknown")}*
      """
    end)
    |> Enum.join("\n\n")
  end
end
