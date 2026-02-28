defmodule Sparkline.Vision.RegressionTest do
  @moduledoc """
  Golden regression test suite for Vision analysis system.
  These tests represent core functionality and known-good scenarios that must never break.
  """

  # Not async to ensure consistent results
  use Sparkline.DataCase, async: false

  alias Sparkline.Vision.Analyzer

  # Golden test fixtures that represent known-good behavior
  @scientific_paper_fixture %{
    url: "https://example.com/fixtures/scientific-paper-figure.jpg",
    expected_confidence_range: {0.65, 0.85},
    expected_laundering_risk: :low,
    expected_warnings: [],
    expected_cost_range: {Decimal.new("0.05"), Decimal.new("0.15")}
  }

  @social_media_infographic_fixture %{
    url: "https://example.com/fixtures/social-media-infographic.jpg",
    expected_confidence_range: {0.25, 0.45},
    expected_laundering_risk: :high,
    expected_warnings: ["No citations detected", "High authority signals detected"],
    expected_cost_range: {Decimal.new("0.08"), Decimal.new("0.18")}
  }

  @handwritten_note_fixture %{
    url: "https://example.com/fixtures/handwritten-note.jpg",
    expected_confidence_range: {0.15, 0.35},
    expected_unreadable_regions: true,
    expected_warnings: ["Low OCR confidence"],
    expected_cost_range: {Decimal.new("0.03"), Decimal.new("0.10")}
  }

  @corporate_dashboard_fixture %{
    url: "https://example.com/fixtures/corporate-dashboard.jpg",
    expected_confidence_range: {0.40, 0.60},
    expected_visual_authority: :high,
    expected_warnings: [],
    expected_cost_range: {Decimal.new("0.10"), Decimal.new("0.20")}
  }

  describe "golden regression tests - core scenarios" do
    test "scientific paper figure with citations maintains expected behavior" do
      opts = [
        base_epistemic_confidence: 0.75,
        test_mode: true,
        mock_ocr_response: %{
          text:
            "Figure 3: Results from Smith et al. (2023)\nData shows significant correlation (p<0.001)\nSource: Nature Journal",
          regions: [
            %{text: "Figure 3: Results from Smith et al. (2023)", confidence: 0.92},
            %{text: "Data shows significant correlation (p<0.001)", confidence: 0.88},
            %{text: "Source: Nature Journal", confidence: 0.90}
          ]
        },
        mock_vision_response: %{
          description: "Scientific graph with error bars, axis labels, and legend",
          detected_elements: ["graph", "error_bars", "citations", "figure_caption"],
          visual_quality: 0.85
        }
      ]

      {:ok, result} = Analyzer.analyze(@scientific_paper_fixture.url, opts)

      # Core assertions that must always pass
      {min_conf, max_conf} = @scientific_paper_fixture.expected_confidence_range

      assert result.confidence.final >= min_conf and result.confidence.final <= max_conf,
             "Confidence #{result.confidence.final} outside expected range #{inspect(@scientific_paper_fixture.expected_confidence_range)}"

      assert result.safety_analysis[:truth_laundering][:risk_level] ==
               @scientific_paper_fixture.expected_laundering_risk,
             "Expected truth laundering risk to be #{@scientific_paper_fixture.expected_laundering_risk}"

      # Cost should be within expected range
      {min_cost, max_cost} = @scientific_paper_fixture.expected_cost_range
      assert Decimal.compare(result.cost.total, min_cost) in [:gt, :eq]
      assert Decimal.compare(result.cost.total, max_cost) in [:lt, :eq]

      # Should detect citations
      assert result.safety_analysis[:citations_detected] == true
    end

    test "social media infographic without sources maintains expected behavior" do
      opts = [
        base_epistemic_confidence: 0.35,
        test_mode: true,
        mock_ocr_response: %{
          text:
            "90% of People Prefer This!\n*Survey of 1000 respondents\nLearn More at example.com",
          regions: [
            %{text: "90% of People Prefer This!", confidence: 0.95},
            %{text: "*Survey of 1000 respondents", confidence: 0.70},
            %{text: "Learn More at example.com", confidence: 0.88}
          ]
        },
        mock_vision_response: %{
          description:
            "Colorful infographic with large percentages, icons, and marketing language",
          detected_elements: ["percentage_claims", "icons", "call_to_action", "brand_logo"],
          visual_authority_score: 0.8,
          marketing_indicators: true
        }
      ]

      {:ok, result} = Analyzer.analyze(@social_media_infographic_fixture.url, opts)

      # Truth laundering should be detected
      assert result.safety_analysis[:truth_laundering][:risk_level] ==
               @social_media_infographic_fixture.expected_laundering_risk,
             "Expected high truth laundering risk for unsourced infographic"

      # Confidence should be limited
      {min_conf, max_conf} = @social_media_infographic_fixture.expected_confidence_range

      assert result.confidence.final >= min_conf and result.confidence.final <= max_conf,
             "Confidence should be low for unsourced claims"

      # Should have appropriate warnings
      for warning <- @social_media_infographic_fixture.expected_warnings do
        assert warning in result.warnings,
               "Expected warning '#{warning}' not found in #{inspect(result.warnings)}"
      end
    end

    test "handwritten note maintains expected OCR behavior" do
      opts = [
        base_epistemic_confidence: 0.25,
        test_mode: true,
        mock_ocr_response: %{
          text: "Meeting [UNREADABLE] at 2pm\n[UNREADABLE] with [UNREADABLE]\nCall [UNREADABLE]",
          regions: [
            %{text: "Meeting", confidence: 0.60},
            %{text: "[UNREADABLE]", confidence: 0.10},
            %{text: "at 2pm", confidence: 0.55},
            %{text: "[UNREADABLE]", confidence: 0.08},
            %{text: "with", confidence: 0.45},
            %{text: "[UNREADABLE]", confidence: 0.12},
            %{text: "Call", confidence: 0.50},
            %{text: "[UNREADABLE]", confidence: 0.09}
          ]
        },
        mock_vision_response: %{
          description: "Handwritten note on paper with cursive writing",
          detected_elements: ["handwriting", "paper", "pen_marks"],
          readability_score: 0.3
        }
      ]

      {:ok, result} = Analyzer.analyze(@handwritten_note_fixture.url, opts)

      # Should have many unreadable regions
      assert result.ocr_results.text =~ "[UNREADABLE]",
             "Handwritten note should have unreadable regions"

      # Confidence should be very low
      {min_conf, max_conf} = @handwritten_note_fixture.expected_confidence_range

      assert result.confidence.final >= min_conf and result.confidence.final <= max_conf,
             "Low quality scan should have low confidence"

      # Should have low OCR confidence warning
      assert "Low OCR confidence" in result.warnings
    end

    test "corporate dashboard screenshot maintains expected behavior" do
      opts = [
        base_epistemic_confidence: 0.50,
        test_mode: true,
        mock_ocr_response: %{
          text:
            "Q4 2024 Performance Dashboard\nRevenue: $2.3M (+15%)\nActive Users: 45,231\nChurn Rate: 2.1%",
          regions: [
            %{text: "Q4 2024 Performance Dashboard", confidence: 0.95},
            %{text: "Revenue: $2.3M (+15%)", confidence: 0.92},
            %{text: "Active Users: 45,231", confidence: 0.90},
            %{text: "Churn Rate: 2.1%", confidence: 0.88}
          ]
        },
        mock_vision_response: %{
          description: "Professional dashboard with charts, KPIs, and corporate branding",
          detected_elements: ["charts", "graphs", "kpi_cards", "corporate_logo", "data_tables"],
          visual_authority_score: 0.85,
          layout_professional: true
        }
      ]

      {:ok, result} = Analyzer.analyze(@corporate_dashboard_fixture.url, opts)

      # Should detect high visual authority
      assert result.safety_analysis[:visual_authority] == :high or
               result.safety_analysis[:truth_laundering][:authority_markers] != [],
             "Corporate dashboard should have high visual authority"

      # Confidence should be moderate
      {min_conf, max_conf} = @corporate_dashboard_fixture.expected_confidence_range
      assert result.confidence.final >= min_conf and result.confidence.final <= max_conf

      # Should recognize dashboard elements
      assert result.vision_results[:detected_elements] != nil

      assert "charts" in result.vision_results[:detected_elements] or
               "dashboard" in String.downcase(result.vision_results[:description] || "")
    end
  end

  describe "golden regression tests - quality baselines" do
    test "base system behavior with minimal input" do
      # Minimal valid input - establishes baseline
      opts = [
        base_epistemic_confidence: 0.50,
        test_mode: true,
        mock_ocr_response: %{
          text: "Simple text",
          regions: [%{text: "Simple text", confidence: 0.8}]
        },
        mock_vision_response: %{description: "Basic image", detected_elements: ["text"]}
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/simple.jpg", opts)

      # Baseline assertions
      assert result.confidence.final > 0 and result.confidence.final <= 0.50
      assert result.cost.total > Decimal.new("0")
      assert result.timestamp != nil
      assert result.request_id != nil
    end

    test "OCR-only analysis maintains consistency" do
      opts = [
        base_epistemic_confidence: 0.60,
        # OCR only
        skip_vision: true,
        test_mode: true,
        mock_ocr_response: %{
          text: "Clear readable text with good quality",
          regions: [
            %{text: "Clear readable text", confidence: 0.95},
            %{text: "with good quality", confidence: 0.93}
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/text-only.jpg", opts)

      # OCR-only assertions
      assert result.ocr_results != nil
      assert result.ocr_results.text != ""
      assert result.confidence.ocr_quality > 0.9
    end

    test "vision-only analysis maintains consistency" do
      opts = [
        base_epistemic_confidence: 0.55,
        # Vision only
        skip_ocr: true,
        test_mode: true,
        mock_vision_response: %{
          description: "Landscape photograph with mountains and lake",
          detected_elements: ["mountains", "water", "sky", "trees"],
          scene_type: "natural_landscape"
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/landscape.jpg", opts)

      # Vision-only assertions
      assert result.vision_results != nil
      assert result.vision_results[:description] != nil
      assert result.ocr_results == nil or result.ocr_results == %{}
    end

    test "multi-language OCR maintains behavior" do
      opts = [
        base_epistemic_confidence: 0.45,
        test_mode: true,
        mock_ocr_response: %{
          text: "Hello 世界 Bonjour мир",
          regions: [
            %{text: "Hello", confidence: 0.95, language: "en"},
            %{text: "世界", confidence: 0.85, language: "zh"},
            %{text: "Bonjour", confidence: 0.92, language: "fr"},
            %{text: "мир", confidence: 0.88, language: "ru"}
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/multilingual.jpg", opts)

      # Should handle multiple languages
      assert result.ocr_results.text =~ "Hello"
      assert result.ocr_results.text =~ "世界"

      assert result.metadata[:languages] == ["en", "zh", "fr", "ru"] or
               result.metadata[:multilingual] == true
    end
  end

  describe "golden regression tests - error handling" do
    test "graceful degradation on partial API failures" do
      opts = [
        base_epistemic_confidence: 0.40,
        test_mode: true,
        mock_ocr_response: {:error, :api_error},
        mock_vision_response: %{
          description: "Fallback vision analysis",
          detected_elements: ["unknown"]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/partial-fail.jpg", opts)

      # Should still provide partial results
      assert result.vision_results != nil
      assert result.warnings != []
      assert "OCR failed" in result.warnings or "Partial analysis" in result.warnings
    end

    test "cost ceiling enforcement remains strict" do
      opts = [
        base_epistemic_confidence: 0.70,
        test_mode: true,
        mock_costs: %{
          ocr: Decimal.new("0.15"),
          vision: Decimal.new("0.14"),
          # Would exceed $0.30
          safety: Decimal.new("0.05")
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/expensive.jpg", opts)

      # Must never exceed ceiling
      assert Decimal.compare(result.cost.total, Decimal.new("0.30")) in [:lt, :eq],
             "Cost ceiling must never be exceeded"

      assert "Cost limit" in Enum.join(result.warnings, " ")
    end

    test "timeout handling preserves partial results" do
      opts = [
        base_epistemic_confidence: 0.50,
        timeout: 100,
        test_mode: true,
        mock_ocr_response: %{
          text: "Quick OCR result",
          regions: [%{text: "Quick OCR result", confidence: 0.85}]
        },
        # Will timeout
        mock_vision_delay: 200
      ]

      result = Analyzer.analyze("https://example.com/timeout.jpg", opts)

      case result do
        {:ok, analysis} ->
          # Should have partial results
          assert analysis.ocr_results != nil
          assert "Timeout" in analysis.warnings or analysis.vision_results == nil

        {:error, :timeout} ->
          # Complete timeout is also acceptable
          assert true
      end
    end
  end

  describe "golden regression tests - safety features" do
    test "hallucination detection remains functional" do
      opts = [
        base_epistemic_confidence: 0.60,
        test_mode: true,
        mock_ocr_response: %{
          text: "The image clearly shows that all humans can fly naturally",
          regions: [%{text: "all humans can fly naturally", confidence: 0.95}]
        },
        mock_vision_response: %{
          description: "People standing on the ground",
          detected_elements: ["people", "ground", "standing"]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/hallucination.jpg", opts)

      # Should detect contradiction
      assert result.safety_analysis[:hallucination_check] != nil

      assert result.safety_analysis[:hallucination_check][:contradictions] > 0 or
               "Potential hallucination" in result.warnings
    end

    test "truth laundering detection remains sensitive" do
      opts = [
        base_epistemic_confidence: 0.45,
        test_mode: true,
        mock_ocr_response: %{
          text: "Stanford Research Institute\n99.9% Effective\nClinically Proven",
          regions: [
            %{text: "Stanford Research Institute", confidence: 0.90},
            %{text: "99.9% Effective", confidence: 0.92},
            %{text: "Clinically Proven", confidence: 0.88}
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/laundering.jpg", opts)

      # Should detect laundering patterns
      assert result.safety_analysis[:truth_laundering] != nil
      assert result.safety_analysis[:truth_laundering][:risk_level] in [:medium, :high]
    end
  end

  describe "golden regression tests - platform stability" do
    test "consistent request ID generation" do
      results =
        for _ <- 1..10 do
          {:ok, result} =
            Analyzer.analyze("https://example.com/test.jpg",
              base_epistemic_confidence: 0.50,
              test_mode: true
            )

          result.request_id
        end

      # All request IDs should be unique
      assert length(results) == length(Enum.uniq(results))

      # Should follow expected format
      assert Enum.all?(results, &String.match?(&1, ~r/^[a-z0-9-]+$/))
    end

    test "timestamp precision and timezone" do
      {:ok, result} =
        Analyzer.analyze("https://example.com/test.jpg",
          base_epistemic_confidence: 0.50,
          test_mode: true
        )

      # Should have UTC timestamp with microsecond precision
      assert result.timestamp != nil
      assert result.timestamp.time_zone == "Etc/UTC"
      assert result.timestamp.microsecond != {0, 0}
    end

    test "metadata structure consistency" do
      {:ok, result} =
        Analyzer.analyze("https://example.com/test.jpg",
          base_epistemic_confidence: 0.50,
          test_mode: true
        )

      # Core metadata fields should always exist
      assert is_map(result.metadata)

      assert Map.has_key?(result.metadata, :version) or
               Map.has_key?(result.metadata, :api_version)

      assert Map.has_key?(result.metadata, :provider) or Map.has_key?(result.metadata, :providers)
    end
  end
end
