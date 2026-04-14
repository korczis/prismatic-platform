defmodule PrismaticWeb.Components.DD.NbsReportTest do
  @moduledoc """
  Tests for the No Bullshit Report component system.

  Covers all sub-modules: Core, Scoring, Evidence, and Helpers.
  Each public function has at least one test for rendering and behavior.
  """

  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.DD.NbsReport.Core
  import PrismaticWeb.Components.DD.NbsReport.Evidence
  import PrismaticWeb.Components.DD.NbsReport.Helpers
  import PrismaticWeb.Components.DD.NbsReport.Scoring

  # ===========================================================================
  # Helpers module
  # ===========================================================================

  describe "section_header/1" do
    test "renders centered title with dividers" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.section_header title="TEST TITLE" />
        """)

      assert html =~ "TEST TITLE"
      assert html =~ "bg-gray-800"
      assert html =~ "text-red-600"
    end
  end

  describe "score_badge/1" do
    test "renders value and label" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.score_badge value={82} label="SCORE" />
        """)

      assert html =~ "82"
      assert html =~ "SCORE"
    end

    test "applies color class based on score" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.score_badge value={20} label="LOW" />
        """)

      assert html =~ "text-green-400"
    end
  end

  describe "score_color_class/1" do
    test "returns green for low scores" do
      assert score_color_class(0) == "text-green-400"
      assert score_color_class(30) == "text-green-400"
    end

    test "returns yellow for medium scores" do
      assert score_color_class(31) == "text-yellow-400"
      assert score_color_class(55) == "text-yellow-400"
    end

    test "returns orange for high scores" do
      assert score_color_class(56) == "text-orange-400"
      assert score_color_class(70) == "text-orange-400"
    end

    test "returns red for critical scores" do
      assert score_color_class(71) == "text-red-400"
      assert score_color_class(100) == "text-red-400"
    end
  end

  describe "score_bar_class/1" do
    test "returns correct bar classes" do
      assert score_bar_class(10) == "bg-green-500"
      assert score_bar_class(40) == "bg-yellow-500"
      assert score_bar_class(60) == "bg-orange-500"
      assert score_bar_class(80) == "bg-red-500"
    end
  end

  describe "verdict_config/1" do
    test "returns proceed config" do
      config = verdict_config(:proceed)
      assert config.label == "PROCEED"
      assert config.border == "border-green-600"
    end

    test "returns halt config" do
      config = verdict_config(:halt)
      assert config.label == "HALT"
      assert config.border == "border-red-600"
    end

    test "returns caution for unknown verdict" do
      config = verdict_config(:unknown)
      assert config.label == "CAUTION"
    end

    test "returns proceed_with_conditions config" do
      config = verdict_config(:proceed_with_conditions)
      assert config.label == "PROCEED WITH CONDITIONS"
      assert config.border == "border-yellow-600"
    end

    test "returns caution config" do
      config = verdict_config(:caution)
      assert config.label == "CAUTION"
      assert config.border == "border-orange-600"
    end
  end

  describe "default_tagline/1" do
    test "returns correct taglines" do
      assert default_tagline(:proceed) == "NO SIGNIFICANT RISKS DETECTED"
      assert default_tagline(:halt) == "CRITICAL RISKS - DO NOT PROCEED"
      assert default_tagline(:caution) == "SIGNIFICANT RISKS REQUIRE ATTENTION"
      assert default_tagline(:proceed_with_conditions) == "MITIGABLE RISKS IDENTIFIED"
      assert default_tagline(:unknown) == "ASSESSMENT INCOMPLETE"
    end
  end

  describe "hypothesis_status_class/1" do
    test "returns correct classes" do
      assert hypothesis_status_class(:selected) == "text-green-400"
      assert hypothesis_status_class(:active) == "text-white"
      assert hypothesis_status_class(:rejected) =~ "line-through"
      assert hypothesis_status_class(:superseded) == "text-gray-600"
      assert hypothesis_status_class(:other) == "text-gray-400"
    end
  end

  describe "hypothesis_bar_class/1" do
    test "returns correct bar colors" do
      assert hypothesis_bar_class(:risk) == "bg-red-500"
      assert hypothesis_bar_class(:opportunity) == "bg-green-500"
      assert hypothesis_bar_class(:integrity) == "bg-purple-500"
      assert hypothesis_bar_class(:operational) == "bg-blue-500"
      assert hypothesis_bar_class(:neutral) == "bg-gray-500"
    end
  end

  describe "hypothesis_badge_class/1" do
    test "returns correct badge classes" do
      assert hypothesis_badge_class(:selected) =~ "green"
      assert hypothesis_badge_class(:active) =~ "blue"
      assert hypothesis_badge_class(:rejected) =~ "gray"
      assert hypothesis_badge_class(:superseded) =~ "gray"
    end
  end

  describe "subject_type_label/1" do
    test "returns correct labels" do
      assert subject_type_label("company") == "Corporate Due Diligence"
      assert subject_type_label("person") == "Individual Due Diligence"
      assert subject_type_label("asset") == "Asset Due Diligence"
      assert subject_type_label("deal") == "Deal Due Diligence"
      assert subject_type_label("domain") == "Domain Due Diligence"
      assert subject_type_label("other") == "other Due Diligence"
    end
  end

  # ===========================================================================
  # Core module
  # ===========================================================================

  describe "nbs_report_shell/1" do
    test "renders dark wrapper with inner content" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_report_shell>
          <p>Test content</p>
        </.nbs_report_shell>
        """)

      assert html =~ "bg-gray-950"
      assert html =~ "Test content"
      assert html =~ "max-w-5xl"
    end

    test "accepts custom class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_report_shell class="custom-extra">
          <p>Content</p>
        </.nbs_report_shell>
        """)

      assert html =~ "custom-extra"
    end
  end

  describe "nbs_header/1" do
    test "renders title and score badges" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_header title="CORPORATE DD" score={82} confidence={91} />
        """)

      assert html =~ "CORPORATE DD"
      assert html =~ "82"
      assert html =~ "91"
      assert html =~ "SCORE"
      assert html =~ "CONF"
      assert html =~ "border-red-600"
    end

    test "renders subtitle when provided" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_header title="DD" subtitle="NAVIGARA S.R.O." score={50} confidence={75} />
        """)

      assert html =~ "NAVIGARA S.R.O."
    end

    test "uses default title" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_header score={50} confidence={75} />
        """)

      assert html =~ "NO BULLSHIT REPORT"
    end
  end

  describe "nbs_subject/1" do
    test "renders subject name and type" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_subject subject="Navigara s.r.o." type="company" />
        """)

      assert html =~ "Navigara s.r.o."
      assert html =~ "Corporate Due Diligence"
    end

    test "renders categories with coverage indicators" do
      assigns = %{
        cats: [
          %{label: "Legal", covered: true},
          %{label: "Financial", covered: false}
        ]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_subject subject="Test" categories={@cats} />
        """)

      assert html =~ "Legal"
      assert html =~ "Financial"
      assert html =~ "bg-green-900"
      assert html =~ "bg-gray-800"
    end

    test "renders circular progress when overall_pct provided" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_subject subject="Test" overall_pct={72} />
        """)

      assert html =~ "progressbar"
      assert html =~ "72"
    end

    test "handles person type" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_subject subject="John Doe" type="person" />
        """)

      assert html =~ "Individual Due Diligence"
    end
  end

  # ===========================================================================
  # Scoring module
  # ===========================================================================

  describe "nbs_dimension_scores/1" do
    test "renders dimension bars with scores" do
      assigns = %{
        dims: [
          %{label: "Legal", score: 25, weight: 0.30},
          %{label: "Financial", score: 65, weight: 0.25}
        ]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_dimension_scores dimensions={@dims} />
        """)

      assert html =~ "Legal"
      assert html =~ "Financial"
      assert html =~ "25"
      assert html =~ "65"
      assert html =~ "progressbar"
    end

    test "applies correct color classes based on score" do
      assigns = %{
        dims: [
          %{label: "Low", score: 20, weight: 0.25},
          %{label: "High", score: 80, weight: 0.25}
        ]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_dimension_scores dimensions={@dims} />
        """)

      assert html =~ "bg-green-500"
      assert html =~ "bg-red-500"
    end

    test "renders custom title" do
      assigns = %{dims: [%{label: "Test", score: 50, weight: 0.5}]}

      html =
        rendered_to_string(~H"""
        <.nbs_dimension_scores dimensions={@dims} title="CUSTOM" />
        """)

      assert html =~ "CUSTOM"
    end
  end

  describe "nbs_stats_bar/1" do
    test "renders stat cards" do
      assigns = %{
        stats: [
          %{label: "Evidence", value: "47"},
          %{label: "Coverage", value: "82%"}
        ]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_stats_bar stats={@stats} />
        """)

      assert html =~ "47"
      assert html =~ "Evidence"
      assert html =~ "82%"
      assert html =~ "Coverage"
    end
  end

  describe "nbs_verdict_footer/1" do
    test "renders proceed verdict" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_verdict_footer verdict={:proceed} />
        """)

      assert html =~ "PROCEED"
      assert html =~ "border-green-600"
      assert html =~ "NO SIGNIFICANT RISKS DETECTED"
    end

    test "renders halt verdict" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_verdict_footer verdict={:halt} />
        """)

      assert html =~ "HALT"
      assert html =~ "border-red-600"
      assert html =~ "CRITICAL RISKS"
    end

    test "renders caution verdict" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_verdict_footer verdict={:caution} />
        """)

      assert html =~ "CAUTION"
      assert html =~ "border-orange-600"
    end

    test "renders proceed_with_conditions verdict" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_verdict_footer verdict={:proceed_with_conditions} />
        """)

      assert html =~ "PROCEED WITH CONDITIONS"
      assert html =~ "border-yellow-600"
    end

    test "accepts custom tagline" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_verdict_footer verdict={:halt} tagline="WALK AWAY NOW" />
        """)

      assert html =~ "WALK AWAY NOW"
    end
  end

  # ===========================================================================
  # Evidence module
  # ===========================================================================

  describe "nbs_core_findings/1" do
    test "renders numbered findings" do
      assigns = %{
        findings: [
          %{title: "Clean ownership", description: "No hidden UBOs detected"},
          %{title: "Litigation risk", description: "2 pending cases"}
        ]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_core_findings findings={@findings} />
        """)

      assert html =~ "Clean ownership"
      assert html =~ "No hidden UBOs detected"
      assert html =~ "Litigation risk"
      assert html =~ "1\n"
      assert html =~ "2\n"
    end

    test "renders custom title" do
      assigns = %{findings: [%{title: "Test", description: "Desc"}]}

      html =
        rendered_to_string(~H"""
        <.nbs_core_findings findings={@findings} title="CUSTOM TITLE" />
        """)

      assert html =~ "CUSTOM TITLE"
    end
  end

  describe "nbs_archetype_cards/1" do
    test "renders archetype cards with Alpine.js expand" do
      assigns = %{
        archetypes: [
          %{icon: "eye", title: "SCALPEL", subtitle: "Precision", description: "Targeted risk"},
          %{icon: "bolt", title: "HAMMER", subtitle: "Blunt Force", description: "Systemic issues"}
        ]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_archetype_cards archetypes={@archetypes} />
        """)

      assert html =~ "SCALPEL"
      assert html =~ "HAMMER"
      assert html =~ "Precision"
      assert html =~ "x-data"
      assert html =~ "expanded"
    end

    test "renders expand button for long descriptions" do
      long_desc = String.duplicate("A", 150)

      assigns = %{
        archetypes: [%{icon: "eye", title: "TEST", subtitle: "Sub", description: long_desc}]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_archetype_cards archetypes={@archetypes} />
        """)

      assert html =~ "x-on:click"
      assert html =~ "Show less"
    end
  end

  describe "nbs_evidence_grid/1" do
    test "renders three columns" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_evidence_grid
          strengths={["Clean record"]}
          weaknesses={["Missing docs"]}
          patterns={["Shell pattern"]}
        />
        """)

      assert html =~ "Clean record"
      assert html =~ "Missing docs"
      assert html =~ "Shell pattern"
      assert html =~ "Strengths"
      assert html =~ "Weaknesses"
      assert html =~ "Patterns"
    end

    test "shows empty state messages" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_evidence_grid />
        """)

      assert html =~ "No strengths identified"
      assert html =~ "No weaknesses identified"
      assert html =~ "No patterns detected"
    end
  end

  describe "nbs_hypothesis_competition/1" do
    test "renders hypothesis bars sorted by confidence" do
      assigns = %{
        hypotheses: [
          %{label: "Clean entity", confidence: 0.72, status: :selected, category: :opportunity},
          %{label: "Hidden risk", confidence: 0.18, status: :rejected, category: :risk}
        ]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_hypothesis_competition hypotheses={@hypotheses} />
        """)

      assert html =~ "Clean entity"
      assert html =~ "Hidden risk"
      assert html =~ "72%"
      assert html =~ "18%"
      assert html =~ "bg-green-500"
      assert html =~ "bg-red-500"
    end
  end

  describe "nbs_missing_evidence/1" do
    test "renders missing evidence items" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_missing_evidence items={["Audited financials", "UBO declaration"]} />
        """)

      assert html =~ "Audited financials"
      assert html =~ "UBO declaration"
      assert html =~ "bg-amber-950"
    end

    test "renders nothing when items empty" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_missing_evidence items={[]} />
        """)

      refute html =~ "DATA GAPS"
    end
  end
end
