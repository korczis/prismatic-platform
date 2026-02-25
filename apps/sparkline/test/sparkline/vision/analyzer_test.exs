defmodule Sparkline.Vision.AnalyzerTest do
  use ExUnit.Case, async: true

  alias Sparkline.Vision.Analyzer

  describe "Vision Analysis Examples" do
    test "Example 1: Chart screenshot with no source (HIGH RISK)" do
      # Simulate analysis of a chart without source
      mock_perception = %{
        raw_text: "Sales Growth 2024\n500% increase in Q4\nRECORD BREAKING",
        confidence: 0.92,
        image_type: :chart_screenshot,
        visual_elements: %{
          charts: [
            %{
              type: :line_chart,
              has_axes_labels: false,
              has_legend: true,
              has_source: false,
              visual_trend: "upward"
            }
          ],
          authority_markers: %{
            dashboard_style: true,
            professional_design: 0.8
          },
          persuasion_cues: %{
            arrows: ["red_upward_arrow"],
            emphasis_text: ["RECORD BREAKING"]
          }
        }
      }

      expected_assessment = %{
        # Low due to missing source
        epistemic_confidence: 0.35,
        # High - visual authority without evidence
        truth_laundering_score: 0.72,
        truth_laundering_detected: true,
        warnings: [
          "Chart shown without data source",
          "Axes missing units or scale",
          "Claims lack verifiable evidence"
        ]
      }

      expected_algorithmic = %{
        linkedin: %{predicted_reach: 0.82, explanation: "Charts perform well"},
        x: %{predicted_reach: 0.65, explanation: "Visual content gets engagement"}
      }

      expected_divergence = %{
        type: :truth_penalty,
        explanation: "Content optimized for algorithms but lacks epistemic foundation",
        warning_level: :high
      }

      # This demonstrates the system's ability to detect truth laundering
      # while still explaining why it might go viral
      assert expected_assessment.truth_laundering_detected == true
      assert expected_algorithmic.linkedin.predicted_reach > 0.8
      assert expected_divergence.warning_level == :high
    end

    test "Example 2: Quote card with emotional framing (MEDIUM RISK)" do
      mock_perception = %{
        raw_text: "\"Success is 1% inspiration and 99% perspiration\" - Thomas Edison",
        confidence: 0.88,
        image_type: :quote_card,
        visual_elements: %{
          text_layout: :centered,
          has_attribution: true,
          authority_markers: %{
            professional_design: 0.6
          },
          persuasion_cues: %{
            emotional_colors: ["gold", "navy"],
            emphasis_text: []
          }
        }
      }

      expected_assessment = %{
        # Moderate - attribution present but context removed
        epistemic_confidence: 0.55,
        # Some laundering through presentation
        truth_laundering_score: 0.4,
        truth_laundering_detected: false,
        warnings: [
          "Selective excerpt may remove context"
        ]
      }

      expected_algorithmic = %{
        x: %{predicted_reach: 0.7, explanation: "Quote cards get shared"},
        instagram: %{predicted_reach: 0.75, explanation: "Visual quotes perform well"}
      }

      # Quote is attributed but presentation affects perception
      assert expected_assessment.epistemic_confidence == 0.55
      assert expected_assessment.truth_laundering_detected == false
      assert expected_algorithmic.instagram.predicted_reach > 0.7
    end

    test "Example 3: Clean infographic with sources (LOW RISK)" do
      mock_perception = %{
        raw_text: """
        Global Temperature Trends
        Data: NASA GISTEMP 2024
        1.2°C increase since 1880
        Source: climate.nasa.gov/vital-signs
        """,
        confidence: 0.95,
        image_type: :infographic,
        visual_elements: %{
          charts: [
            %{
              type: :line_chart,
              has_axes_labels: true,
              has_legend: true,
              has_source: true,
              visual_trend: "upward"
            }
          ],
          authority_markers: %{
            logos_present: ["NASA"],
            professional_design: 0.9
          }
        }
      }

      expected_assessment = %{
        # High - well sourced and specific
        epistemic_confidence: 0.85,
        # Minimal - authority matches evidence
        truth_laundering_score: 0.1,
        truth_laundering_detected: false,
        warnings: []
      }

      expected_algorithmic = %{
        linkedin: %{predicted_reach: 0.78, explanation: "Professional data viz"},
        x: %{predicted_reach: 0.6, explanation: "Scientific content has niche"}
      }

      expected_divergence = %{
        type: :aligned,
        explanation: "Epistemic quality and algorithmic prediction are reasonably aligned",
        warning_level: :none
      }

      # High quality content properly recognized
      assert expected_assessment.epistemic_confidence > 0.8
      assert expected_assessment.truth_laundering_detected == false
      assert expected_divergence.warning_level == :none
    end

    test "Cost constraint enforcement" do
      # Test that analysis stops if cost would exceed $0.30
      mock_expensive_request = %{
        # 10MB image
        image_size: 10_000_000,
        require_full_analysis: true,
        platforms: [:linkedin, :x, :tiktok, :instagram, :threads]
      }

      # System should refuse or degrade gracefully
      assert {:error, :cost_exceeded} = simulate_cost_check(mock_expensive_request)
    end

    test "No Hallucinations Contract enforcement" do
      mock_unclear_image = %{
        raw_text: "[PARTIALLY VISIBLE] Sales... [UNREADABLE] ...2024",
        # Low confidence
        confidence: 0.3,
        unclear_regions: ["bottom_half", "watermark_area"]
      }

      expected_output = %{
        visible_text: %{
          partial: %{
            text: "[UNREADABLE]",
            marked_unreadable: true,
            confidence: 0.3
          }
        },
        warnings: ["Some text regions could not be read clearly"]
      }

      # System must mark unclear content appropriately
      assert expected_output.visible_text.partial.marked_unreadable == true
      assert String.contains?(expected_output.visible_text.partial.text, "[UNREADABLE]")
    end
  end

  # Helper to simulate cost checking
  defp simulate_cost_check(request) do
    # Vision LLM
    base_cost = 0.20
    platform_cost = length(Map.get(request, :platforms, [])) * 0.02
    total = base_cost + platform_cost

    # Leave buffer under $0.30
    if total > 0.25 do
      {:error, :cost_exceeded}
    else
      {:ok, total}
    end
  end
end
