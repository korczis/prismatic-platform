defmodule PrismaticDd.Report.Transformer do
  @moduledoc """
  Pure data transformation for DD decision cases into NBS report data.

  Separates domain logic from LiveView rendering concerns. All functions
  are pure (no side effects, no database calls) - they transform pre-loaded
  DecisionCase structs into flat maps consumable by NBS report components.

  ## Data Flow

      DecisionCase (preloaded)
        -> Transformer.to_report_assigns/1
        -> flat map with all NBS component assigns

  ## Usage

      case = DecisionEngine.get_case(id)
      assigns = Transformer.to_report_assigns(case)
      # assigns is a flat map ready for socket assignment

  ## Reuse

  This transformer can be used in:
  - LiveView rendering (ReportLive)
  - PDF export
  - API JSON responses
  - Email report generation
  """

  @evidence_categories [
    %{key: "legal", label: "Legal"},
    %{key: "financial", label: "Financial"},
    %{key: "integrity", label: "Integrity"},
    %{key: "reputation", label: "Reputation"},
    %{key: "relationships", label: "Relationships"},
    %{key: "technical", label: "Technical"}
  ]

  @doc """
  Transform a preloaded DecisionCase into a flat map of NBS report assigns.

  Returns `{:ok, assigns}` on success or `{:error, :not_found}` if case is nil.

  ## Examples

      iex> PrismaticDd.Report.Transformer.to_report_assigns(nil)
      {:error, :not_found}

      iex> {:ok, assigns} = PrismaticDd.Report.Transformer.to_report_assigns(%{
      ...>   id: "test", title: "T", subject_name: "Acme", subject_type: "company",
      ...>   evidence_items: [], hypotheses: [], score_cards: [], recommendations: []
      ...> })
      iex> assigns.subject
      "Acme"
      iex> assigns.verdict
      :caution
  """
  @spec to_report_assigns(map() | nil) :: {:ok, map()} | {:error, :not_found}
  def to_report_assigns(nil), do: {:error, :not_found}

  def to_report_assigns(dc) do
    parts = extract_parts(dc)
    metrics = compute_metrics(parts.scorecard, parts.recommendation)

    {:ok, build_assigns(dc, parts, metrics)}
  end

  @spec extract_parts(map()) :: map()
  defp extract_parts(dc) do
    %{
      evidence: Map.get(dc, :evidence_items, []) || [],
      hypotheses: Map.get(dc, :hypotheses, []) || [],
      scorecard: dc |> Map.get(:score_cards, []) |> List.first(),
      recommendation: dc |> Map.get(:recommendations, []) |> List.first()
    }
  end

  @spec compute_metrics(map() | nil, map() | nil) :: map()
  defp compute_metrics(scorecard, recommendation) do
    raw_score = if scorecard, do: scorecard.overall_score || 0, else: 0

    %{
      overall_pct: max(0, 100 - raw_score),
      confidence: if(scorecard, do: round((scorecard.confidence || 0.0) * 100), else: 0),
      verdict: if(recommendation, do: atomize_verdict(recommendation.verdict), else: :caution),
      verdict_tagline: if(recommendation, do: recommendation.summary)
    }
  end

  @spec build_assigns(map(), map(), map()) :: map()
  defp build_assigns(dc, parts, metrics) do
    %{
      case_id: dc.id,
      report_title: "NO BULLSHIT REPORT",
      report_subtitle: String.upcase(dc.title || "DD Analysis"),
      subject: dc.subject_name || "Unknown Subject",
      subject_type: dc.subject_type || "company",
      overall_score: metrics.overall_pct,
      overall_pct: metrics.overall_pct,
      confidence: metrics.confidence,
      categories: categories(parts.evidence),
      dimensions: dimensions(parts.scorecard),
      top_drivers: top_drivers(parts.recommendation, parts.scorecard),
      hypotheses: hypotheses(parts.hypotheses),
      archetypes: archetypes(parts.hypotheses),
      strengths: strengths(parts.evidence),
      weaknesses: weaknesses(parts.scorecard, parts.evidence),
      patterns: patterns(parts.evidence),
      missing_evidence: missing_evidence(parts.scorecard, parts.recommendation),
      stats: stats(parts.evidence, parts.hypotheses, parts.scorecard),
      verdict: metrics.verdict,
      verdict_tagline: metrics.verdict_tagline
    }
  end

  # ---------------------------------------------------------------------------
  # Category coverage
  # ---------------------------------------------------------------------------

  @doc """
  Build evidence category coverage indicators.

  Returns a list of `%{label: String.t(), covered: boolean()}` maps.
  """
  @spec categories(list()) :: list(map())
  def categories(evidence) do
    present =
      evidence
      |> Enum.map(& &1.category)
      |> Enum.uniq()
      |> MapSet.new()

    Enum.map(@evidence_categories, fn cat ->
      %{label: cat.label, covered: MapSet.member?(present, cat.key)}
    end)
  end

  # ---------------------------------------------------------------------------
  # Dimension scores
  # ---------------------------------------------------------------------------

  @doc """
  Build the 4 scoring dimension bars from a ScoreCard.

  Returns default zero-scores when scorecard is nil.
  """
  @spec dimensions(map() | nil) :: list(map())
  def dimensions(nil) do
    [
      %{label: "Legal / Compliance", score: 0, weight: 0.30},
      %{label: "Financial / Operational", score: 0, weight: 0.25},
      %{label: "Integrity / Transparency", score: 0, weight: 0.25},
      %{label: "Evidence Completeness", score: 0, weight: 0.20}
    ]
  end

  def dimensions(scorecard) do
    details = Map.get(scorecard, :dimension_details, %{}) || %{}

    [
      %{label: "Legal / Compliance", score: dim_score(details, "legal"), weight: 0.30},
      %{label: "Financial / Operational", score: dim_score(details, "financial"), weight: 0.25},
      %{label: "Integrity / Transparency", score: dim_score(details, "integrity"), weight: 0.25},
      %{label: "Evidence Completeness", score: dim_score(details, "evidence"), weight: 0.20}
    ]
  end

  # ---------------------------------------------------------------------------
  # Top drivers
  # ---------------------------------------------------------------------------

  @doc """
  Extract top drivers from recommendation or scorecard (fallback).

  Returns up to 5 drivers as `%{title: String.t(), description: String.t()}`.
  """
  @spec top_drivers(map() | nil, map() | nil) :: list(map())
  def top_drivers(nil, nil), do: []

  def top_drivers(recommendation, scorecard) do
    raw =
      cond do
        recommendation && is_list(Map.get(recommendation, :top_drivers)) ->
          Enum.map(recommendation.top_drivers, &extract_driver/1)

        scorecard && is_list(Map.get(scorecard, :top_drivers)) ->
          Enum.map(scorecard.top_drivers, &extract_driver/1)

        true ->
          []
      end

    Enum.take(raw, 5)
  end

  # ---------------------------------------------------------------------------
  # Hypotheses
  # ---------------------------------------------------------------------------

  @doc """
  Transform hypothesis records into NBS-compatible maps with atomized fields.

  Returns up to 6 hypotheses sorted by confidence.
  """
  @spec hypotheses(list()) :: list(map())
  def hypotheses(hyps) do
    hyps
    |> Enum.map(fn h ->
      %{
        label: h.label || "Hypothesis",
        confidence: h.posterior_confidence || h.prior_confidence || 0.5,
        status: atomize_status(h.status),
        category: atomize_category(Map.get(h, :category, "neutral"))
      }
    end)
    |> Enum.take(6)
  end

  # ---------------------------------------------------------------------------
  # Archetypes (top 3 hypotheses as cards)
  # ---------------------------------------------------------------------------

  @doc """
  Build risk archetype cards from top 3 hypotheses by confidence.

  Each archetype has an icon, title, subtitle, and description.
  """
  @spec archetypes(list()) :: list(map())
  def archetypes(hyps) do
    hyps
    |> Enum.sort_by(& &1.posterior_confidence, :desc)
    |> Enum.take(3)
    |> Enum.map(fn h ->
      cat = Map.get(h, :category, "neutral")

      %{
        icon: archetype_icon(cat),
        title: String.upcase(h.label || "UNKNOWN"),
        subtitle: format_category(cat),
        description: h.description || ""
      }
    end)
  end

  # ---------------------------------------------------------------------------
  # Evidence: strengths, weaknesses, patterns
  # ---------------------------------------------------------------------------

  @doc """
  Extract positive evidence items as strength strings (up to 8).
  """
  @spec strengths(list()) :: list(String.t())
  def strengths(evidence) do
    evidence
    |> Enum.filter(&(&1.direction == "positive"))
    |> Enum.map(&(&1.title || &1.content))
    |> Enum.take(8)
  end

  @doc """
  Build weakness list from negative/contradictory evidence + scorecard contradictions.
  """
  @spec weaknesses(map() | nil, list()) :: list(String.t())
  def weaknesses(scorecard, evidence) do
    negative =
      evidence
      |> Enum.filter(&(&1.direction in ["negative", "contradictory"]))
      |> Enum.map(&(&1.title || &1.content))

    contradictions =
      if scorecard do
        (Map.get(scorecard, :contradictions, []) || [])
        |> Enum.map(fn c -> Map.get(c, "description", Map.get(c, :description, "")) end)
      else
        []
      end

    (negative ++ contradictions)
    |> Enum.uniq()
    |> Enum.take(8)
  end

  @doc """
  Build evidence pattern summary from category distribution.
  """
  @spec patterns(list()) :: list(String.t())
  def patterns(evidence) do
    evidence
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {cat, items} -> "#{String.capitalize(cat)}: #{Enum.count(items)} finding(s)" end)
    |> Enum.sort()
    |> Enum.take(6)
  end

  # ---------------------------------------------------------------------------
  # Missing evidence
  # ---------------------------------------------------------------------------

  @doc """
  Merge missing evidence from scorecard and recommendation.
  """
  @spec missing_evidence(map() | nil, map() | nil) :: list(String.t())
  def missing_evidence(scorecard, recommendation) do
    sc_missing = if scorecard, do: Map.get(scorecard, :missing_evidence, []) || [], else: []

    rec_missing =
      if recommendation,
        do: [Map.get(recommendation, :missing_critical)] |> List.flatten() |> Enum.reject(&is_nil/1),
        else: []

    (sc_missing ++ rec_missing) |> Enum.uniq() |> Enum.take(10)
  end

  # ---------------------------------------------------------------------------
  # Stats bar
  # ---------------------------------------------------------------------------

  @doc """
  Build stat bar items from evidence, hypotheses, and scorecard.
  """
  @spec stats(list(), list(), map() | nil) :: list(map())
  def stats(evidence, hyps, scorecard) do
    coverage =
      if scorecard,
        do: "#{round((Map.get(scorecard, :evidence_coverage, 0.0) || 0.0) * 100)}%",
        else: "N/A"

    [
      %{label: "Evidence Items", value: "#{Enum.count(evidence)}"},
      %{label: "Hypotheses", value: "#{Enum.count(hyps)}"},
      %{label: "Coverage", value: coverage},
      %{label: "Contradictions", value: "#{Enum.count(evidence, &(&1.direction == "contradictory"))}"}
    ]
  end

  # ---------------------------------------------------------------------------
  # Atomizers (string -> atom, safe - only known values)
  # ---------------------------------------------------------------------------

  @doc """
  Atomize verdict string to known atom. Defaults to `:caution`.

  ## Examples

      iex> PrismaticDd.Report.Transformer.atomize_verdict("proceed")
      :proceed

      iex> PrismaticDd.Report.Transformer.atomize_verdict("halt")
      :halt

      iex> PrismaticDd.Report.Transformer.atomize_verdict(nil)
      :caution

      iex> PrismaticDd.Report.Transformer.atomize_verdict("unknown_value")
      :caution

      iex> PrismaticDd.Report.Transformer.atomize_verdict(:proceed)
      :proceed
  """
  @spec atomize_verdict(String.t() | atom()) :: atom()
  def atomize_verdict("proceed"), do: :proceed
  def atomize_verdict("proceed_with_conditions"), do: :proceed_with_conditions
  def atomize_verdict("caution"), do: :caution
  def atomize_verdict("halt"), do: :halt
  def atomize_verdict(nil), do: :caution
  def atomize_verdict(v) when is_atom(v), do: v
  def atomize_verdict(_), do: :caution

  @doc """
  Atomize hypothesis status string. Defaults to `:active`.

  ## Examples

      iex> PrismaticDd.Report.Transformer.atomize_status("selected")
      :selected

      iex> PrismaticDd.Report.Transformer.atomize_status("rejected")
      :rejected

      iex> PrismaticDd.Report.Transformer.atomize_status(nil)
      :active
  """
  @spec atomize_status(String.t() | atom()) :: atom()
  def atomize_status("selected"), do: :selected
  def atomize_status("active"), do: :active
  def atomize_status("rejected"), do: :rejected
  def atomize_status("superseded"), do: :superseded
  def atomize_status(nil), do: :active
  def atomize_status(v) when is_atom(v), do: v
  def atomize_status(_), do: :active

  @doc """
  Atomize hypothesis category string. Defaults to `:neutral`.

  ## Examples

      iex> PrismaticDd.Report.Transformer.atomize_category("risk")
      :risk

      iex> PrismaticDd.Report.Transformer.atomize_category("opportunity")
      :opportunity

      iex> PrismaticDd.Report.Transformer.atomize_category(nil)
      :neutral
  """
  @spec atomize_category(String.t() | atom()) :: atom()
  def atomize_category("risk"), do: :risk
  def atomize_category("opportunity"), do: :opportunity
  def atomize_category("integrity"), do: :integrity
  def atomize_category("operational"), do: :operational
  def atomize_category(nil), do: :neutral
  def atomize_category(v) when is_atom(v), do: v
  def atomize_category(_), do: :neutral

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  defp dim_score(details, key) do
    case Map.get(details, key) do
      %{"score" => score} when is_number(score) -> round(score)
      %{score: score} when is_number(score) -> round(score)
      _ -> 0
    end
  end

  defp extract_driver(d) do
    %{
      title: Map.get(d, "label", Map.get(d, :label, "Finding")),
      description: Map.get(d, "detail", Map.get(d, :detail, ""))
    }
  end

  defp archetype_icon("risk"), do: "exclamation-triangle"
  defp archetype_icon("opportunity"), do: "check-circle"
  defp archetype_icon("integrity"), do: "shield-check"
  defp archetype_icon("operational"), do: "cog"
  defp archetype_icon(_), do: "question-mark-circle"

  defp format_category("risk"), do: "Risk Pattern"
  defp format_category("opportunity"), do: "Opportunity Signal"
  defp format_category("integrity"), do: "Integrity Indicator"
  defp format_category("operational"), do: "Operational Factor"
  defp format_category(_), do: "Analysis Pattern"
end
