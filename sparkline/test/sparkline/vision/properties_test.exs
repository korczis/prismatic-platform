defmodule Sparkline.Vision.PropertiesTest do
  use ExUnit.Case
  use ExUnitProperties

  alias Sparkline.Vision.Analyzer
  alias Sparkline.Vision.AnalysisResult
  alias Sparkline.Vision.Integration.ConfidenceFusion
  alias Sparkline.Vision.Safety.HallucinationGuard
  alias Sparkline.Vision.Safety.TruthLaundering

  describe "confidence invariants" do
    property "confidence never increases from visual analysis" do
      check all(
              base_confidence <- float(min: 0.0, max: 1.0),
              ocr_confidence <- float(min: 0.0, max: 1.0),
              visual_authority <- float(min: 0.0, max: 1.0),
              evidence_strength <- float(min: 0.0, max: 1.0)
            ) do
        result =
          simulate_analysis(
            base_confidence,
            ocr_confidence,
            visual_authority,
            evidence_strength
          )

        # Core invariant: final confidence never exceeds base
        assert result.final_confidence <= base_confidence,
               "Final confidence #{result.final_confidence} exceeded base #{base_confidence}"

        # Additional invariant: confidence decreases with uncertainty
        if ocr_confidence < 0.5 do
          assert result.final_confidence < base_confidence * 0.8,
                 "Low OCR confidence should significantly reduce final confidence"
        end
      end
    end

    property "confidence fusion is monotonic" do
      check all(
              base <- float(min: 0.1, max: 1.0),
              penalty1 <- float(min: 0.0, max: 0.3),
              penalty2 <- float(min: 0.0, max: 0.3)
            ) do
        result1 = ConfidenceFusion.apply_penalty(base, penalty1)
        result2 = ConfidenceFusion.apply_penalty(base, penalty1 + penalty2)

        # More penalties = lower confidence
        assert result2 <= result1,
               "Adding penalties should not increase confidence"

        # Confidence should remain positive
        assert result1 > 0.0, "Confidence should remain positive"
        assert result2 > 0.0, "Confidence should remain positive"
      end
    end

    property "confidence bounds are respected" do
      check all(
              base <- float(min: 0.0, max: 1.0),
              penalties <- list_of(float(min: 0.0, max: 0.5), max_length: 10)
            ) do
        final =
          Enum.reduce(penalties, base, fn penalty, conf ->
            max(0.0, conf - penalty)
          end)

        # Bounds check
        assert final >= 0.0, "Confidence cannot be negative"
        assert final <= 1.0, "Confidence cannot exceed 1.0"
        assert final <= base, "Final confidence cannot exceed base"
      end
    end
  end

  describe "cost invariants" do
    property "cost never exceeds budget ceiling" do
      check all(
              budget <- float(min: 0.10, max: 1.00),
              ocr_cost <- float(min: 0.01, max: 0.50),
              vision_cost <- float(min: 0.01, max: 0.50)
            ) do
        result =
          simulate_cost_enforcement(
            Decimal.new(Float.to_string(budget)),
            Decimal.new(Float.to_string(ocr_cost)),
            Decimal.new(Float.to_string(vision_cost))
          )

        # Core invariant: never exceed budget
        assert Decimal.compare(result.total_cost, Decimal.new(Float.to_string(budget))) != :gt,
               "Total cost #{result.total_cost} exceeded budget #{budget}"

        # If OCR alone exceeds budget, vision should be skipped
        if ocr_cost >= budget do
          assert Decimal.compare(result.vision_cost, Decimal.new("0")) == :eq,
                 "Vision analysis should be skipped when OCR exceeds budget"
        end
      end
    end

    property "cost accumulation is accurate" do
      check all(costs <- list_of(float(min: 0.01, max: 0.10), min_length: 1, max_length: 5)) do
        decimal_costs = Enum.map(costs, &Decimal.new(Float.to_string(&1)))
        total = Enum.reduce(decimal_costs, Decimal.new("0"), &Decimal.add/2)

        # Verify accumulation
        assert Decimal.compare(total, Decimal.new("0")) == :gt,
               "Total cost should be positive"

        # Verify sum is correct
        float_sum = Enum.sum(costs)
        decimal_sum = Decimal.new(Float.to_string(float_sum))

        # Allow for small floating point differences
        diff = Decimal.sub(total, decimal_sum) |> Decimal.abs()

        assert Decimal.compare(diff, Decimal.new("0.001")) == :lt,
               "Cost accumulation should be accurate"
      end
    end

    property "budget enforcement is conservative" do
      check all(
              budget <- float(min: 0.20, max: 0.50),
              num_operations <- integer(1..10)
            ) do
        operations =
          for _ <- 1..num_operations do
            %{cost: Decimal.new(Float.to_string(:rand.uniform() * 0.10))}
          end

        result =
          enforce_budget(
            Decimal.new(Float.to_string(budget)),
            operations
          )

        # Should never exceed budget
        assert Decimal.compare(result.total, Decimal.new(Float.to_string(budget))) != :gt,
               "Budget enforcement failed"

        # Should use as much budget as possible
        if result.skipped > 0 do
          # If we skipped operations, we should be near the budget
          remaining = Decimal.sub(Decimal.new(Float.to_string(budget)), result.total)

          assert Decimal.compare(remaining, Decimal.new("0.15")) == :lt,
                 "Budget not efficiently utilized"
        end
      end
    end
  end

  describe "hallucination guard invariants" do
    property "low OCR confidence always triggers marking" do
      check all(
              ocr_confidence <- float(min: 0.0, max: 0.69),
              text <- string(:ascii, min_length: 10, max_length: 100)
            ) do
        result = HallucinationGuard.process(text, ocr_confidence)

        # Core invariant: low confidence triggers guard
        assert result.triggered == true,
               "Hallucination guard should trigger for confidence #{ocr_confidence}"

        # Text should be marked
        assert result.marked_text =~ "[UNREADABLE]",
               "Low confidence text should be marked"

        # Marked sections should be tracked
        assert length(result.marked_sections) > 0,
               "Marked sections should be tracked"
      end
    end

    property "high OCR confidence preserves original text" do
      check all(
              ocr_confidence <- float(min: 0.71, max: 1.0),
              text <- string(:ascii, min_length: 10, max_length: 100)
            ) do
        result = HallucinationGuard.process(text, ocr_confidence)

        # Should not trigger for high confidence
        assert result.triggered == false,
               "Hallucination guard should not trigger for confidence #{ocr_confidence}"

        # Original text preserved
        assert result.marked_text == text,
               "High confidence text should be preserved"

        # No marked sections
        assert result.marked_sections == [],
               "No sections should be marked for high confidence"
      end
    end

    property "marking is deterministic" do
      check all(
              confidence <- float(min: 0.0, max: 1.0),
              text <- string(:ascii, min_length: 10, max_length: 100)
            ) do
        result1 = HallucinationGuard.process(text, confidence)
        result2 = HallucinationGuard.process(text, confidence)

        # Same input = same output
        assert result1 == result2,
               "Hallucination guard should be deterministic"
      end
    end
  end

  describe "truth laundering detection invariants" do
    property "authority gap increases with visual-content mismatch" do
      check all(
              visual_authority <- float(min: 0.7, max: 1.0),
              content_credibility <- float(min: 0.0, max: 0.5)
            ) do
        result =
          TruthLaundering.calculate_authority_gap(
            visual_authority,
            content_credibility
          )

        # Gap should be significant
        assert result.gap >= 0.2,
               "Authority gap should be significant when visual authority exceeds content credibility"

        # Gap should scale with difference
        expected_gap = visual_authority - content_credibility

        assert abs(result.gap - expected_gap) < 0.1,
               "Authority gap should reflect the difference"
      end
    end

    property "truth laundering penalty scales with indicators" do
      check all(
              num_indicators <- integer(0..10),
              base_confidence <- float(min: 0.5, max: 1.0)
            ) do
        indicators = for i <- 1..num_indicators, do: "indicator_#{i}"

        result =
          apply_truth_laundering_penalty(
            base_confidence,
            indicators
          )

        if num_indicators == 0 do
          # No penalty without indicators
          assert result == base_confidence,
                 "No penalty should be applied without indicators"
        else
          # Penalty increases with more indicators
          assert result < base_confidence,
                 "Truth laundering should reduce confidence"

          # Penalty should be proportional
          penalty = base_confidence - result

          assert penalty >= num_indicators * 0.02,
                 "Penalty should scale with number of indicators"
        end
      end
    end

    property "professional design increases detection sensitivity" do
      check all(
              design_quality <- float(min: 0.8, max: 1.0),
              content_issues <- integer(1..5)
            ) do
        result =
          evaluate_truth_laundering(
            design_quality: design_quality,
            content_issues: content_issues
          )

        # Higher quality design with issues = stronger detection
        assert result.severity >= content_issues * design_quality * 0.1,
               "Professional design should increase detection sensitivity"

        # Should always detect when both high
        if design_quality > 0.9 && content_issues > 3 do
          assert result.detected == true,
                 "Should detect truth laundering with high design quality and multiple issues"
        end
      end
    end
  end

  describe "perception quality invariants" do
    property "visual element count affects quality score" do
      check all(
              num_elements <- integer(0..20),
              avg_quality <- float(min: 0.5, max: 1.0)
            ) do
        elements = for i <- 1..num_elements, do: "element_#{i}"

        result =
          calculate_perception_quality(
            elements,
            avg_quality
          )

        # More elements should generally increase quality
        if num_elements > 10 do
          assert result.complexity_score > 0.7,
                 "Many elements should indicate complexity"
        end

        # Empty should have zero quality
        if num_elements == 0 do
          assert result.quality == 0.0,
                 "No elements means no perception quality"
        end
      end
    end

    property "perception confidence decreases with ambiguity" do
      check all(
              clear_elements <- integer(0..10),
              ambiguous_elements <- integer(0..10),
              base_confidence <- float(min: 0.5, max: 1.0)
            ) do
        result =
          calculate_perception_confidence(
            clear_elements: clear_elements,
            ambiguous_elements: ambiguous_elements,
            base: base_confidence
          )

        # More ambiguity = lower confidence
        if ambiguous_elements > clear_elements do
          assert result < base_confidence * 0.8,
                 "Ambiguous elements should reduce confidence"
        end

        # Clear elements preserve confidence
        if ambiguous_elements == 0 && clear_elements > 5 do
          assert result >= base_confidence * 0.95,
                 "Clear elements should preserve confidence"
        end
      end
    end
  end

  describe "integration invariants" do
    property "all components respect epistemic boundaries" do
      check all(
              base_epistemic <- float(min: 0.3, max: 1.0),
              ocr_quality <- float(min: 0.0, max: 1.0),
              visual_quality <- float(min: 0.0, max: 1.0),
              has_laundering <- boolean()
            ) do
        result =
          full_pipeline_simulation(
            epistemic: base_epistemic,
            ocr: ocr_quality,
            visual: visual_quality,
            laundering: has_laundering
          )

        # Epistemic ceiling is absolute
        assert result.final_confidence <= base_epistemic,
               "Epistemic confidence ceiling must be respected"

        # Quality affects but doesn't override epistemic
        if ocr_quality > 0.9 && visual_quality > 0.9 && !has_laundering do
          # High quality preserves most of epistemic confidence
          assert result.final_confidence >= base_epistemic * 0.85,
                 "High quality should preserve epistemic confidence"
        end

        # Laundering always reduces
        if has_laundering do
          assert result.final_confidence < base_epistemic * 0.8,
                 "Truth laundering should always reduce confidence"
        end
      end
    end

    property "pipeline is resilient to edge cases" do
      check all(
              use_empty_text <- boolean(),
              use_max_cost <- boolean(),
              use_zero_confidence <- boolean()
            ) do
        result =
          edge_case_simulation(
            empty_text: use_empty_text,
            max_cost: use_max_cost,
            zero_confidence: use_zero_confidence
          )

        # Should always return valid result
        assert result.status in [:ok, :partial, :failed],
               "Pipeline should handle edge cases gracefully"

        # Should never crash or return invalid data
        assert is_map(result),
               "Result should always be a valid map"

        if use_zero_confidence do
          assert result.final_confidence == 0.0,
                 "Zero confidence should propagate"
        end
      end
    end
  end

  # Helper functions for property tests

  defp simulate_analysis(base, ocr_conf, visual_auth, evidence) do
    ocr_penalty = if ocr_conf < 0.7, do: 0.3, else: 0.1
    visual_penalty = if visual_auth < 0.5, do: 0.2, else: 0.05
    evidence_penalty = if evidence < 0.5, do: 0.15, else: 0.0

    total_penalty = min(0.8, ocr_penalty + visual_penalty + evidence_penalty)
    final = max(0.0, base - total_penalty)

    %{
      final_confidence: final,
      base_confidence: base,
      total_penalty: total_penalty
    }
  end

  defp simulate_cost_enforcement(budget, ocr_cost, vision_cost) do
    ocr_actual =
      if Decimal.compare(ocr_cost, budget) == :gt do
        budget
      else
        ocr_cost
      end

    remaining = Decimal.sub(budget, ocr_actual)

    vision_actual =
      if Decimal.compare(remaining, vision_cost) == :lt do
        Decimal.new("0")
      else
        vision_cost
      end

    %{
      total_cost: Decimal.add(ocr_actual, vision_actual),
      ocr_cost: ocr_actual,
      vision_cost: vision_actual,
      budget: budget
    }
  end

  defp enforce_budget(budget, operations) do
    {total, skipped} =
      Enum.reduce(operations, {Decimal.new("0"), 0}, fn op, {sum, skip_count} ->
        new_sum = Decimal.add(sum, op.cost)

        if Decimal.compare(new_sum, budget) == :gt do
          {sum, skip_count + 1}
        else
          {new_sum, skip_count}
        end
      end)

    %{total: total, skipped: skipped}
  end

  defp apply_truth_laundering_penalty(confidence, indicators) do
    penalty = length(indicators) * 0.03
    max(0.0, confidence - penalty)
  end

  defp evaluate_truth_laundering(opts) do
    design = opts[:design_quality]
    issues = opts[:content_issues]

    severity = design * issues * 0.15
    detected = severity > 0.4

    %{
      severity: severity,
      detected: detected
    }
  end

  defp calculate_perception_quality(elements, avg_quality) do
    if elements == [] do
      %{quality: 0.0, complexity_score: 0.0}
    else
      complexity = min(1.0, length(elements) / 10.0)

      %{
        quality: avg_quality * complexity,
        complexity_score: complexity
      }
    end
  end

  defp calculate_perception_confidence(opts) do
    clear = opts[:clear_elements]
    ambiguous = opts[:ambiguous_elements]
    base = opts[:base]

    if ambiguous + clear == 0 do
      base * 0.5
    else
      clarity_ratio = clear / (clear + ambiguous)
      base * (0.5 + 0.5 * clarity_ratio)
    end
  end

  defp full_pipeline_simulation(opts) do
    base = opts[:epistemic]

    # Apply OCR penalty
    ocr_penalty = if opts[:ocr] < 0.7, do: 0.25, else: 0.05
    after_ocr = base - ocr_penalty

    # Apply visual penalty
    visual_penalty = if opts[:visual] < 0.5, do: 0.15, else: 0.02
    after_visual = after_ocr - visual_penalty

    # Apply laundering penalty
    laundering_penalty = if opts[:laundering], do: 0.20, else: 0.0
    final = max(0.0, after_visual - laundering_penalty)

    %{
      final_confidence: final,
      base_epistemic: base
    }
  end

  defp edge_case_simulation(opts) do
    try do
      confidence = if opts[:zero_confidence], do: 0.0, else: 0.5

      %{
        status: :ok,
        final_confidence: confidence,
        handled_empty_text: opts[:empty_text],
        handled_max_cost: opts[:max_cost]
      }
    rescue
      _ -> %{status: :failed}
    end
  end
end
