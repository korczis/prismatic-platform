#!/usr/bin/env elixir

# Truth Laundering Detection Demo
#
# This script demonstrates the truth laundering detection system
# which identifies when visual authority masks weak evidence.

# Load the module
Code.require_file("../lib/sparkline/vision/safety/truth_laundering.ex", __DIR__)

alias Sparkline.Vision.Safety.TruthLaundering

IO.puts """
═══════════════════════════════════════════════════════════════
          TRUTH LAUNDERING DETECTION DEMO
═══════════════════════════════════════════════════════════════
"""

# Example 1: Critical Truth Laundering - Professional dashboard with no sources
IO.puts "\n📊 Example 1: Professional Dashboard Without Sources\n"
IO.puts String.duplicate("─", 60)

perception_result_1 = %{
  visual_elements: %{
    charts: [
      %{type: :line_chart, has_legend: true, has_axes_labels: true, visual_trend: true},
      %{type: :bar_chart, has_legend: true, has_axes_labels: true},
      %{type: :pie_chart, has_legend: true}
    ],
    authority_markers: %{
      logos_present: ["Fortune Analytics", "Data Corp", "Research Institute"],
      professional_design: 0.95
    }
  },
  visible_text: %{
    headline: "Revenue Growth Exceeds 250% Year-over-Year",
    stats: "Market share increased from 12% to 47% in Q3 2024",
    footer: "© 2024 Analytics Corporation. All Rights Reserved."
  }
}

epistemic_context_1 = %{
  sources: [],
  methodology: nil,
  data_source: nil
}

{:ok, result_1} = TruthLaundering.detect_laundering(perception_result_1, epistemic_context_1)

IO.puts """
Visual Authority Score: #{Float.round(result_1.visual_authority_score, 2)}
Evidence Strength Score: #{Float.round(result_1.evidence_strength_score, 2)}
Authority Gap: #{Float.round(result_1.authority_gap, 2)}
Risk Level: #{result_1.risk_level}

#{result_1.warning_message}

Specific Concerns:
#{result_1.specific_concerns |> Enum.map(&"  • #{&1}") |> Enum.join("\n")}
"""

# Example 2: Low Risk - Visual authority matches evidence
IO.puts "\n📈 Example 2: Well-Supported Academic Research\n"
IO.puts String.duplicate("─", 60)

perception_result_2 = %{
  visual_elements: %{
    charts: [
      %{type: :bar_chart, has_legend: true, has_axes_labels: true}
    ],
    authority_markers: %{
      logos_present: ["Stanford University"],
      professional_design: 0.80
    }
  },
  visible_text: %{
    text: "Based on peer-reviewed research published in Nature (DOI:10.1038/nature.2024.12345)",
    methodology: "N=10,000 participants, double-blind randomized controlled trial"
  }
}

epistemic_context_2 = %{
  sources: ["Nature Journal", "Stanford Medical Study", "NIH Database", "PubMed"],
  methodology: %{
    described: true,
    sample_size: 10000,
    limitations_noted: true,
    statistical_methods: true
  },
  data_source: "National Health Statistics",
  collection_date: ~D[2024-06-01],
  code_available: true,
  data_available: true,
  parameters: %{alpha: 0.05, power: 0.80}
}

{:ok, result_2} = TruthLaundering.detect_laundering(perception_result_2, epistemic_context_2)

IO.puts """
Visual Authority Score: #{Float.round(result_2.visual_authority_score, 2)}
Evidence Strength Score: #{Float.round(result_2.evidence_strength_score, 2)}
Authority Gap: #{Float.round(result_2.authority_gap, 2)}
Risk Level: #{result_2.risk_level}

#{result_2.warning_message}
"""

# Example 3: Medium Risk - Some visual inflation
IO.puts "\n📉 Example 3: Corporate Report with Partial Evidence\n"
IO.puts String.duplicate("─", 60)

perception_result_3 = %{
  visual_elements: %{
    charts: [
      %{type: :line_chart, has_legend: false, has_axes_labels: true}
    ],
    authority_markers: %{
      logos_present: ["Tech Company"],
      professional_design: 0.70
    }
  },
  visible_text: %{
    text: "User engagement increased by 85% following Q2 updates"
  }
}

epistemic_context_3 = %{
  sources: ["Internal analytics", "Company blog post"],
  methodology: %{
    described: false
  },
  data_source: "Company metrics dashboard"
}

{:ok, result_3} = TruthLaundering.detect_laundering(perception_result_3, epistemic_context_3)

IO.puts """
Visual Authority Score: #{Float.round(result_3.visual_authority_score, 2)}
Evidence Strength Score: #{Float.round(result_3.evidence_strength_score, 2)}
Authority Gap: #{Float.round(result_3.authority_gap, 2)}
Risk Level: #{result_3.risk_level}

Educational Context (excerpt):
#{result_3.educational_context |> String.split("\n") |> Enum.take(5) |> Enum.join("\n")}
...
"""

IO.puts """

═══════════════════════════════════════════════════════════════
                    KEY INSIGHTS
═══════════════════════════════════════════════════════════════

Truth laundering detection helps identify when:

1. Professional visuals mask weak evidence
2. Brand authority substitutes for verification
3. Statistical presentations lack methodology
4. Charts and dashboards have no data sources

The system provides:
✓ Clear risk levels (low/medium/high/critical)
✓ Educational warnings to help users understand risks
✓ Specific concerns about the presentation
✓ Guidance on what evidence is missing

Remember: Visual professionalism ≠ Factual accuracy

═══════════════════════════════════════════════════════════════
"""