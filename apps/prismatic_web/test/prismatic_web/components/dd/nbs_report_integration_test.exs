defmodule PrismaticWeb.Components.DD.NbsReportIntegrationTest do
  @moduledoc """
  Integration tests for NBS Report components composed together.

  Tests the full component composition as it would appear in ReportLive,
  validating that all components render correctly when fed real-shaped data
  from the Transformer.
  """

  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.DD.NbsReport.Core
  import PrismaticWeb.Components.DD.NbsReport.Evidence
  import PrismaticWeb.Components.DD.NbsReport.Helpers
  import PrismaticWeb.Components.DD.NbsReport.Scoring

  alias PrismaticDd.Report.Transformer

  # ---------------------------------------------------------------------------
  # Full report rendering with Transformer output
  # ---------------------------------------------------------------------------

  describe "full report composition" do
    test "renders complete report from Transformer output" do
      dc = build_full_decision_case()
      {:ok, data} = Transformer.to_report_assigns(dc)

      assigns = Map.merge(%{__changed__: nil}, data)

      html =
        rendered_to_string(~H"""
        <.nbs_report_shell>
          <.nbs_header
            title={@report_title}
            subtitle={@report_subtitle}
            score={@overall_score}
            confidence={@confidence}
          />
          <.nbs_subject
            subject={@subject}
            type={@subject_type}
            categories={@categories}
            overall_pct={@overall_pct}
          />
          <.nbs_dimension_scores dimensions={@dimensions} />
          <.nbs_core_findings findings={@top_drivers} />
          <.nbs_evidence_grid
            strengths={@strengths}
            weaknesses={@weaknesses}
            patterns={@patterns}
          />
          <.nbs_missing_evidence items={@missing_evidence} />
          <.nbs_stats_bar stats={@stats} />
          <.nbs_verdict_footer verdict={@verdict} tagline={@verdict_tagline} />
        </.nbs_report_shell>
        """)

      # Structural assertions
      assert html =~ "bg-gray-950"
      assert html =~ "NO BULLSHIT REPORT"
      assert html =~ "Navigara s.r.o."
      assert html =~ "Corporate Due Diligence"

      # Score rendering
      assert html =~ "65"
      assert html =~ "82"

      # Evidence categories
      assert html =~ "Legal"
      assert html =~ "Financial"

      # Verdict
      assert html =~ "HALT"
      assert html =~ "Critical issues found"

      # Dimensions rendered
      assert html =~ "Legal / Compliance"
      assert html =~ "Financial / Operational"

      # Evidence grid
      assert html =~ "Clean ownership structure"
      assert html =~ "Pending litigation"

      # Stats bar
      assert html =~ "Evidence Items"
    end

    test "renders report with empty evidence" do
      dc = build_minimal_decision_case()
      {:ok, data} = Transformer.to_report_assigns(dc)

      assigns = Map.merge(%{__changed__: nil}, data)

      html =
        rendered_to_string(~H"""
        <.nbs_report_shell>
          <.nbs_header score={@overall_score} confidence={@confidence} />
          <.nbs_subject subject={@subject} type={@subject_type} categories={@categories} />
          <.nbs_dimension_scores dimensions={@dimensions} />
          <.nbs_core_findings findings={@top_drivers} />
          <.nbs_evidence_grid />
          <.nbs_stats_bar stats={@stats} />
          <.nbs_verdict_footer verdict={@verdict} />
        </.nbs_report_shell>
        """)

      assert html =~ "NO BULLSHIT REPORT"
      assert html =~ "Empty Corp"
      assert html =~ "No strengths identified"
      assert html =~ "No weaknesses identified"
      assert html =~ "CAUTION"
    end

    test "renders report with hypotheses and archetypes" do
      dc = build_hypothesis_rich_case()
      {:ok, data} = Transformer.to_report_assigns(dc)

      assigns = Map.merge(%{__changed__: nil}, data)

      html =
        rendered_to_string(~H"""
        <.nbs_hypothesis_competition :if={@hypotheses != []} hypotheses={@hypotheses} />
        <.nbs_archetype_cards :if={@archetypes != []} archetypes={@archetypes} />
        """)

      assert html =~ "HYPOTHESIS COMPETITION"
      assert html =~ "Clean entity"
      assert html =~ "Hidden risk"
      assert html =~ "RISK ARCHETYPES"
    end
  end

  # ---------------------------------------------------------------------------
  # Component edge cases
  # ---------------------------------------------------------------------------

  describe "edge cases" do
    test "verdict_footer handles unknown verdict gracefully" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_verdict_footer verdict={:unknown_verdict} />
        """)

      assert html =~ "CAUTION"
    end

    test "dimension_scores handles zero-weight dimensions" do
      assigns = %{
        dims: [%{label: "Zero Weight", score: 50, weight: 0.0}]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_dimension_scores dimensions={@dims} />
        """)

      assert html =~ "Zero Weight"
      assert html =~ "0.0%"
    end

    test "evidence_grid handles very long strings" do
      long_string = String.duplicate("A", 500)
      assigns = %{long: long_string}

      html =
        rendered_to_string(~H"""
        <.nbs_evidence_grid strengths={[@long]} />
        """)

      assert html =~ long_string
    end

    test "hypothesis_competition handles single hypothesis" do
      assigns = %{
        hyps: [%{label: "Only one", confidence: 1.0, status: :selected, category: :risk}]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_hypothesis_competition hypotheses={@hyps} />
        """)

      assert html =~ "Only one"
      assert html =~ "100%"
    end

    test "archetype cards render without subtitle" do
      assigns = %{
        archetypes: [%{icon: "eye", title: "TEST", description: "Desc"}]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_archetype_cards archetypes={@archetypes} />
        """)

      assert html =~ "TEST"
    end

    test "subject handles all type variants" do
      for type <- ["company", "person", "asset", "deal", "domain", "custom_type"] do
        assigns = %{type: type}

        html =
          rendered_to_string(~H"""
          <.nbs_subject subject="Test" type={@type} />
          """)

        assert html =~ "Due Diligence"
      end
    end

    test "score_badge renders boundary values" do
      for value <- [0, 30, 31, 55, 56, 70, 71, 100] do
        assigns = %{value: value}

        html =
          rendered_to_string(~H"""
          <.score_badge value={@value} label="TEST" />
          """)

        assert html =~ "#{value}"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Accessibility
  # ---------------------------------------------------------------------------

  describe "accessibility" do
    test "dimension bars have aria attributes" do
      assigns = %{
        dims: [%{label: "Legal", score: 45, weight: 0.30}]
      }

      html =
        rendered_to_string(~H"""
        <.nbs_dimension_scores dimensions={@dims} />
        """)

      assert html =~ "role=\"progressbar\""
      assert html =~ "aria-valuenow=\"45\""
      assert html =~ "aria-valuemin=\"0\""
      assert html =~ "aria-valuemax=\"100\""
      assert html =~ "aria-label=\"Legal: 45/100\""
    end

    test "circular progress has aria attributes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.nbs_subject subject="Test" overall_pct={72} />
        """)

      assert html =~ "role=\"progressbar\""
      assert html =~ "aria-valuenow=\"72\""
    end
  end

  # ---------------------------------------------------------------------------
  # Test data builders
  # ---------------------------------------------------------------------------

  defp build_full_decision_case do
    %{
      id: "case-full-1",
      title: "Navigara Investigation",
      subject_name: "Navigara s.r.o.",
      subject_type: "company",
      evidence_items: [
        %{category: "legal", direction: "positive", title: "Clean ownership structure", content: "No hidden UBOs"},
        %{category: "legal", direction: "negative", title: "Pending litigation", content: "2 active court cases"},
        %{category: "financial", direction: "positive", title: "Strong revenue growth", content: "YoY +25%"},
        %{
          category: "financial",
          direction: "contradictory",
          title: "Conflicting debt reports",
          content: "Multiple sources disagree"
        },
        %{
          category: "integrity",
          direction: "neutral",
          title: "Standard compliance",
          content: "Meets minimum requirements"
        }
      ],
      hypotheses: [
        %{
          label: "Clean entity",
          posterior_confidence: 0.72,
          prior_confidence: 0.5,
          status: "selected",
          category: "opportunity",
          description: "Low risk target"
        },
        %{
          label: "Hidden risk",
          posterior_confidence: 0.18,
          prior_confidence: 0.4,
          status: "rejected",
          category: "risk",
          description: "Concealed liabilities"
        }
      ],
      score_cards: [
        %{
          overall_score: 35,
          confidence: 0.82,
          evidence_coverage: 0.65,
          dimension_details: %{
            "legal" => %{"score" => 42},
            "financial" => %{"score" => 28},
            "integrity" => %{"score" => 35},
            "evidence" => %{"score" => 40}
          },
          top_drivers: [
            %{"label" => "Ownership clarity", "detail" => "Full UBO chain verified"},
            %{"label" => "Litigation exposure", "detail" => "2 pending cases under review"}
          ],
          missing_evidence: ["Audited financials (last 3 years)", "UBO declaration"],
          contradictions: [%{"description" => "Debt levels reported differently by 2 sources"}]
        }
      ],
      recommendations: [
        %{
          verdict: "halt",
          summary: "Critical issues found",
          top_drivers: [%{"label" => "Legal risk", "detail" => "Pending litigation"}],
          missing_critical: "Board resolution on ownership"
        }
      ]
    }
  end

  defp build_minimal_decision_case do
    %{
      id: "case-minimal",
      title: "Minimal Case",
      subject_name: "Empty Corp",
      subject_type: "company",
      evidence_items: [],
      hypotheses: [],
      score_cards: [],
      recommendations: []
    }
  end

  defp build_hypothesis_rich_case do
    %{
      id: "case-hyp",
      title: "Hypothesis Test",
      subject_name: "Hyp Corp",
      subject_type: "company",
      evidence_items: [],
      hypotheses: [
        %{
          label: "Clean entity",
          posterior_confidence: 0.72,
          prior_confidence: 0.5,
          status: "selected",
          category: "opportunity",
          description: "Low risk"
        },
        %{
          label: "Hidden risk",
          posterior_confidence: 0.55,
          prior_confidence: 0.6,
          status: "active",
          category: "risk",
          description: "Possible hidden liabilities"
        },
        %{
          label: "Operational concern",
          posterior_confidence: 0.33,
          prior_confidence: 0.3,
          status: "rejected",
          category: "operational",
          description: "Mgmt issues"
        }
      ],
      score_cards: [],
      recommendations: []
    }
  end
end
