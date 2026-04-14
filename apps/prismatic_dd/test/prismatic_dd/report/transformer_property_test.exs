defmodule PrismaticDd.Report.TransformerPropertyTest do
  @moduledoc """
  Property-based tests for NBS Report Transformer.

  Validates invariants that must hold for ANY valid input combination:
  - Score inversion is always in [0, 100]
  - Confidence is always in [0, 100]
  - Category count is always 6
  - Dimension count is always 4
  - Verdict is always a known atom
  - Output keys are always present
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDd.Report.Transformer

  # ---------------------------------------------------------------------------
  # Generators
  # ---------------------------------------------------------------------------

  defp evidence_gen do
    gen all(
          category <- member_of(["legal", "financial", "integrity", "reputation", "relationships", "technical"]),
          direction <- member_of(["positive", "negative", "contradictory", "neutral"]),
          title <- string(:alphanumeric, min_length: 3, max_length: 50),
          content <- string(:alphanumeric, min_length: 5, max_length: 200)
        ) do
      %{category: category, direction: direction, title: title, content: content}
    end
  end

  defp hypothesis_gen do
    gen all(
          label <- string(:alphanumeric, min_length: 3, max_length: 30),
          prior <- float(min: 0.0, max: 1.0),
          posterior <- float(min: 0.0, max: 1.0),
          status <- member_of(["selected", "active", "rejected", "superseded"]),
          category <- member_of(["risk", "opportunity", "integrity", "operational", "neutral"]),
          description <- string(:alphanumeric, min_length: 5, max_length: 100)
        ) do
      %{
        label: label,
        prior_confidence: prior,
        posterior_confidence: posterior,
        status: status,
        category: category,
        description: description
      }
    end
  end

  defp scorecard_gen do
    gen all(
          overall <- integer(0..100),
          confidence <- float(min: 0.0, max: 1.0),
          coverage <- float(min: 0.0, max: 1.0),
          legal_score <- integer(0..100),
          financial_score <- integer(0..100)
        ) do
      %{
        overall_score: overall,
        confidence: confidence,
        evidence_coverage: coverage,
        dimension_details: %{
          "legal" => %{"score" => legal_score},
          "financial" => %{"score" => financial_score}
        },
        top_drivers: [],
        missing_evidence: [],
        contradictions: []
      }
    end
  end

  defp recommendation_gen do
    gen all(
          verdict <- member_of(["proceed", "proceed_with_conditions", "caution", "halt"]),
          summary <- string(:alphanumeric, min_length: 10, max_length: 100)
        ) do
      %{
        verdict: verdict,
        summary: summary,
        top_drivers: [],
        missing_critical: nil
      }
    end
  end

  defp decision_case_gen do
    gen all(
          id <- string(:alphanumeric, min_length: 5, max_length: 20),
          title <- string(:alphanumeric, min_length: 3, max_length: 50),
          subject <- string(:alphanumeric, min_length: 3, max_length: 50),
          subject_type <- member_of(["company", "person", "asset", "deal", "domain"]),
          evidence <- list_of(evidence_gen(), min_length: 0, max_length: 10),
          hypotheses <- list_of(hypothesis_gen(), min_length: 0, max_length: 8),
          has_scorecard <- boolean(),
          has_recommendation <- boolean()
        ) do
      sc = if has_scorecard, do: [StreamData.resize(scorecard_gen(), 1) |> Enum.take(1) |> Enum.at(0)], else: []

      rec =
        if has_recommendation, do: [StreamData.resize(recommendation_gen(), 1) |> Enum.take(1) |> Enum.at(0)], else: []

      %{
        id: id,
        title: title,
        subject_name: subject,
        subject_type: subject_type,
        evidence_items: evidence,
        hypotheses: hypotheses,
        score_cards: sc,
        recommendations: rec
      }
    end
  end

  # ---------------------------------------------------------------------------
  # Property: to_report_assigns always returns valid structure
  # ---------------------------------------------------------------------------

  property "to_report_assigns always returns {:ok, map} for non-nil input" do
    check all(dc <- decision_case_gen(), max_runs: 50) do
      assert {:ok, assigns} = Transformer.to_report_assigns(dc)

      # Required keys always present
      assert is_binary(assigns.case_id)
      assert is_binary(assigns.subject)
      assert is_binary(assigns.subject_type)
      assert is_binary(assigns.report_title)
      assert is_binary(assigns.report_subtitle)
      assert is_integer(assigns.overall_score)
      assert is_integer(assigns.confidence)
      assert is_atom(assigns.verdict)
      assert is_list(assigns.categories)
      assert is_list(assigns.dimensions)
      assert is_list(assigns.top_drivers)
      assert is_list(assigns.hypotheses)
      assert is_list(assigns.archetypes)
      assert is_list(assigns.strengths)
      assert is_list(assigns.weaknesses)
      assert is_list(assigns.patterns)
      assert is_list(assigns.missing_evidence)
      assert is_list(assigns.stats)
    end
  end

  # ---------------------------------------------------------------------------
  # Property: score inversion is bounded
  # ---------------------------------------------------------------------------

  property "overall_score is always in [0, 100]" do
    check all(dc <- decision_case_gen(), max_runs: 50) do
      {:ok, assigns} = Transformer.to_report_assigns(dc)
      assert assigns.overall_score >= 0
      assert assigns.overall_score <= 100
    end
  end

  property "confidence is always in [0, 100]" do
    check all(dc <- decision_case_gen(), max_runs: 50) do
      {:ok, assigns} = Transformer.to_report_assigns(dc)
      assert assigns.confidence >= 0
      assert assigns.confidence <= 100
    end
  end

  # ---------------------------------------------------------------------------
  # Property: categories always has 6 entries
  # ---------------------------------------------------------------------------

  property "categories always returns exactly 6 entries" do
    check all(evidence <- list_of(evidence_gen(), min_length: 0, max_length: 20), max_runs: 50) do
      cats = Transformer.categories(evidence)
      assert Enum.count(cats) == 6
      assert Enum.all?(cats, &is_boolean(&1.covered))
      assert Enum.all?(cats, &is_binary(&1.label))
    end
  end

  # ---------------------------------------------------------------------------
  # Property: dimensions always has 4 entries
  # ---------------------------------------------------------------------------

  property "dimensions always returns exactly 4 entries" do
    check all(has_sc <- boolean(), max_runs: 20) do
      sc = if has_sc, do: %{dimension_details: %{}}
      dims = Transformer.dimensions(sc)
      assert Enum.count(dims) == 4
      assert Enum.all?(dims, &(is_integer(&1.score) and &1.score >= 0))
      assert Enum.all?(dims, &(is_float(&1.weight) and &1.weight > 0))
    end
  end

  # ---------------------------------------------------------------------------
  # Property: verdict is always a known atom
  # ---------------------------------------------------------------------------

  property "atomize_verdict always returns a known atom" do
    known = [:proceed, :proceed_with_conditions, :caution, :halt]

    check all(input <- one_of([string(:alphanumeric, min_length: 1, max_length: 30), constant(nil)]), max_runs: 50) do
      result = Transformer.atomize_verdict(input)
      assert result in known
    end
  end

  # ---------------------------------------------------------------------------
  # Property: hypotheses limited to 6
  # ---------------------------------------------------------------------------

  property "hypotheses output never exceeds 6 entries" do
    check all(hyps <- list_of(hypothesis_gen(), min_length: 0, max_length: 20), max_runs: 30) do
      result = Transformer.hypotheses(hyps)
      assert Enum.count(result) <= 6
    end
  end

  # ---------------------------------------------------------------------------
  # Property: archetypes limited to 3
  # ---------------------------------------------------------------------------

  property "archetypes output never exceeds 3 entries" do
    check all(hyps <- list_of(hypothesis_gen(), min_length: 0, max_length: 20), max_runs: 30) do
      result = Transformer.archetypes(hyps)
      assert Enum.count(result) <= 3
    end
  end

  # ---------------------------------------------------------------------------
  # Property: strengths only contain positive evidence
  # ---------------------------------------------------------------------------

  property "strengths only returns positive evidence titles" do
    check all(evidence <- list_of(evidence_gen(), min_length: 1, max_length: 15), max_runs: 30) do
      result = Transformer.strengths(evidence)
      positive_titles = evidence |> Enum.filter(&(&1.direction == "positive")) |> Enum.map(&(&1.title || &1.content))

      Enum.each(result, fn s ->
        assert s in positive_titles
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # Property: stats always has 4 entries
  # ---------------------------------------------------------------------------

  property "stats always returns exactly 4 entries" do
    check all(
            evidence <- list_of(evidence_gen(), min_length: 0, max_length: 10),
            hyps <- list_of(hypothesis_gen(), min_length: 0, max_length: 5),
            max_runs: 30
          ) do
      result = Transformer.stats(evidence, hyps, nil)
      assert Enum.count(result) == 4
      assert Enum.all?(result, &(is_binary(&1.label) and is_binary(&1.value)))
    end
  end
end
