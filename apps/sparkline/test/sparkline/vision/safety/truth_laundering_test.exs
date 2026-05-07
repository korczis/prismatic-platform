defmodule Sparkline.Vision.Safety.TruthLaunderingTest do
  use ExUnit.Case, async: true

  alias Sparkline.Vision.Safety.TruthLaundering

  describe "detect_laundering/2" do
    test "detects critical truth laundering with high visual authority and no evidence" do
      perception_result = %{
        visual_elements: %{
          charts: [
            %{type: :line_chart, has_legend: true, has_axes_labels: true, visual_trend: true},
            %{type: :bar_chart, has_legend: true, has_axes_labels: true}
          ],
          authority_markers: %{
            logos_present: ["Fortune 500 Company", "Research Institute"],
            professional_design: 0.95
          }
        },
        visible_text: %{
          headline: "Revenue Growth Exceeds 250% Year-over-Year",
          stats: "Market share increased from 12% to 47% in Q3"
        }
      }

      epistemic_context = %{
        sources: [],
        methodology: nil,
        data_source: nil
      }

      assert {:ok, result} =
               TruthLaundering.detect_laundering(perception_result, epistemic_context)

      assert result.risk_level == :critical
      assert result.authority_gap > 0.5
      assert result.visual_authority_score > 0.7
      assert result.evidence_strength_score < 0.2
      assert String.contains?(result.warning_message, "CRITICAL")
      assert String.contains?(result.educational_context, "truth laundering patterns")
    end

    test "detects high risk laundering with professional charts but weak sources" do
      perception_result = %{
        visual_elements: %{
          charts: [
            %{type: :line_chart, has_legend: true, has_axes_labels: false}
          ],
          authority_markers: %{
            logos_present: ["Analytics Corp"],
            professional_design: 0.75
          }
        },
        visible_text: %{
          claim: "User engagement up 180%"
        }
      }

      epistemic_context = %{
        sources: ["internal data"],
        methodology: %{described: false}
      }

      assert {:ok, result} =
               TruthLaundering.detect_laundering(perception_result, epistemic_context)

      assert result.risk_level in [:high, :critical]
      assert result.authority_gap > 0.3
      assert result.visual_authority_score > 0.5
      assert result.evidence_strength_score < 0.4

      assert "Dashboard presentation without data sources" in result.specific_concerns or
               "Statistical claims without methodology" in result.specific_concerns
    end

    test "detects medium risk with moderate gap" do
      perception_result = %{
        visual_elements: %{
          charts: [%{type: :pie_chart, has_legend: true}],
          authority_markers: %{
            logos_present: [],
            professional_design: 0.6
          }
        },
        visible_text: %{
          text: "Survey results from 500 respondents"
        }
      }

      epistemic_context = %{
        sources: ["Survey conducted June 2024"],
        methodology: %{
          described: true,
          sample_size: 500
        }
      }

      assert {:ok, result} =
               TruthLaundering.detect_laundering(perception_result, epistemic_context)

      assert result.risk_level in [:low, :medium]
      assert result.authority_gap < 0.5

      assert String.contains?(result.warning_message, "skepticism") or
               String.contains?(result.warning_message, "acceptable")
    end

    test "detects low risk when evidence matches visual authority" do
      perception_result = %{
        visual_elements: %{
          charts: [%{type: :bar_chart, has_legend: true, has_axes_labels: true}],
          authority_markers: %{
            logos_present: ["University Research Lab"],
            professional_design: 0.8
          }
        },
        visible_text: %{
          text: "Peer-reviewed study published in Nature, DOI:10.1234/nature.2024"
        }
      }

      epistemic_context = %{
        sources: ["Nature Journal", "University Study", "Government Database"],
        methodology: %{
          described: true,
          sample_size: 10_000,
          limitations_noted: true,
          statistical_methods: true
        },
        data_source: "National Statistics Office",
        code_available: true,
        data_available: true
      }

      assert {:ok, result} =
               TruthLaundering.detect_laundering(perception_result, epistemic_context)

      assert result.risk_level == :low
      assert result.authority_gap < 0.15
      assert result.evidence_strength_score > 0.6
      assert String.contains?(result.educational_context, "Good Presentation-Evidence Balance")
    end

    test "identifies specific concerns for dashboards without sources" do
      perception_result = %{
        visual_elements: %{
          charts: [
            %{type: :line_chart},
            %{type: :bar_chart},
            %{type: :pie_chart}
          ],
          authority_markers: %{logos_present: [], professional_design: 0.5}
        }
      }

      epistemic_context = %{sources: []}

      assert {:ok, result} =
               TruthLaundering.detect_laundering(perception_result, epistemic_context)

      assert "Dashboard presentation without data sources" in result.specific_concerns
    end

    test "identifies brand authority without peer review concern" do
      perception_result = %{
        visual_elements: %{
          charts: [],
          authority_markers: %{
            logos_present: ["Big Tech Company", "Consulting Firm"],
            professional_design: 0.9
          }
        }
      }

      epistemic_context = %{
        sources: ["company blog"],
        methodology: nil
      }

      assert {:ok, result} =
               TruthLaundering.detect_laundering(perception_result, epistemic_context)

      assert "Brand authority claimed without peer review" in result.specific_concerns
    end

    test "calculates visual authority signals correctly" do
      perception_result = %{
        visual_elements: %{
          charts: [%{type: :line_chart, has_legend: true, has_axes_labels: true}],
          authority_markers: %{
            logos_present: ["Company A"],
            professional_design: 0.7
          },
          has_headers: true,
          report_style: true
        },
        visible_text: %{
          text: "Growth of 45% compared to last quarter © 2024"
        }
      }

      assert {:ok, result} = TruthLaundering.detect_laundering(perception_result, %{})

      # Check that visual authority signals were properly detected
      assert length(result.visual_authority_signals.charts_present) == 1
      assert result.visual_authority_signals.branding_present.has_corporate_identity == true
      assert result.visual_authority_signals.statistical_visualizations.percentages_shown > 0
      assert result.visual_authority_signals.statistical_visualizations.comparison_metrics == true
      assert result.visual_authority_signals.official_indicators.copyright_notice == true
    end

    test "calculates evidence strength signals correctly" do
      epistemic_context = %{
        sources: ["Study A", "Study B", "Dataset C"],
        methodology: %{
          described: true,
          sample_size: 5000,
          limitations_noted: true,
          statistical_methods: true
        },
        data_source: "National Database",
        collection_date: ~D[2024-01-01],
        code_available: true,
        data_available: true,
        parameters: %{alpha: 0.05}
      }

      perception_result = %{
        visible_text: %{
          text: "According to peer-reviewed research published in Journal XYZ (DOI:10.5555/xyz)"
        }
      }

      assert {:ok, result} =
               TruthLaundering.detect_laundering(perception_result, epistemic_context)

      # Check evidence strength signals
      assert result.evidence_strength_signals.independent_sources.unique_count == 3
      assert result.evidence_strength_signals.peer_review_indicators.peer_review_claimed == true
      assert result.evidence_strength_signals.peer_review_indicators.doi_present == true
      assert result.evidence_strength_signals.methodology_transparency.described == true
      assert result.evidence_strength_signals.methodology_transparency.sample_size_given == true
      assert result.evidence_strength_signals.data_provenance.data_source_specified == true
      assert result.evidence_strength_signals.reproducibility_info.code_available == true
    end

    test "generates appropriate educational context for each risk level" do
      test_cases = [
        {
          # Critical risk case
          %{
            visual_elements: %{
              charts: [%{}, %{}],
              authority_markers: %{logos_present: ["A", "B"], professional_design: 0.95}
            }
          },
          %{sources: []},
          :critical,
          "Understanding Critical Truth Laundering"
        },
        {
          # High risk case
          %{
            visual_elements: %{
              charts: [%{}],
              authority_markers: %{logos_present: ["A"], professional_design: 0.75}
            }
          },
          %{sources: ["weak source"]},
          :high,
          "Recognizing High-Risk Presentations"
        },
        {
          # Medium risk case
          %{
            visual_elements: %{
              charts: [],
              authority_markers: %{logos_present: [], professional_design: 0.5}
            }
          },
          %{sources: ["source1", "source2"], methodology: %{described: true}},
          :medium,
          "Evaluating Visual Credibility"
        },
        {
          # Low risk case
          %{
            visual_elements: %{
              charts: [],
              authority_markers: %{logos_present: [], professional_design: 0.3}
            }
          },
          %{
            sources: ["source1", "source2", "source3"],
            methodology: %{described: true},
            code_available: true
          },
          :low,
          "Good Presentation-Evidence Balance"
        }
      ]

      for {perception, epistemic, expected_level, expected_text} <- test_cases do
        {:ok, result} = TruthLaundering.detect_laundering(perception, epistemic)
        assert result.risk_level == expected_level
        assert String.contains?(result.educational_context, expected_text)
      end
    end

    test "handles missing or nil fields gracefully" do
      # Minimal input
      perception_result = %{}
      epistemic_context = %{}

      assert {:ok, result} =
               TruthLaundering.detect_laundering(perception_result, epistemic_context)

      assert result.risk_level == :low
      assert result.visual_authority_score >= 0
      assert result.evidence_strength_score >= 0
      assert is_binary(result.warning_message)
      assert is_binary(result.educational_context)
    end

    test "includes timestamp in result" do
      perception_result = %{visual_elements: %{charts: []}}
      epistemic_context = %{sources: []}

      assert {:ok, result} =
               TruthLaundering.detect_laundering(perception_result, epistemic_context)

      assert %DateTime{} = result.timestamp
      assert DateTime.diff(DateTime.utc_now(), result.timestamp) < 2
    end
  end
end
