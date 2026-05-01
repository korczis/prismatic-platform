defmodule PrismaticWeb.CfoDemo.CyberRiskLiveTest do
  @moduledoc """
  Smoke tests for the CFO Cyber-Risk demo LiveView.

  Covers the V1 vertical slice plus the V2 hardening:
  - form renders on `/cfo-demo/cyber-risk/new`
  - validate event keeps user input around
  - completed assessment renders board outcome, score, domain, unknowns,
    case_id text, and the raw pipeline `<details>` block
  - export click pushes the `cfo_demo:download` event with base64 payload
  """

  use PrismaticWeb.ConnCase, async: false

  alias PrismaticDd.CfoDemo

  describe "GET /cfo-demo/cyber-risk/new" do
    test "renders the input form", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cfo-demo/cyber-risk/new")

      assert html =~ "CFO Cyber-Risk Assessment"
      assert html =~ "Run an assessment"
      assert html =~ "Company name"
      assert html =~ "Domain (optional)"
      assert html =~ "Run assessment"
    end

    test "validate event preserves entered values", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cfo-demo/cyber-risk/new")

      result =
        view
        |> form("#cfo-cyber-risk-form",
          assessment: %{company_name: "Acme s.r.o.", domain: "acme.cz", notes: "Pilot"}
        )
        |> render_change()

      assert result =~ "Acme s.r.o."
      assert result =~ "acme.cz"
    end
  end

  describe "GET /cfo-demo/cyber-risk/:id (completed assessment)" do
    setup %{conn: conn} do
      assessment = seeded_completed_assessment()
      {:ok, conn: conn, assessment: assessment}
    end

    test "renders board outcome, score, domain, unknowns, case_id", %{conn: conn, assessment: a} do
      {:ok, _view, html} = live(conn, ~p"/cfo-demo/cyber-risk/#{a.id}")

      # Board outcome card (V2 hardening)
      assert html =~ "Board outcome"
      assert html =~ "Proceed with conditions"

      # Domain visible in header
      assert html =~ "acme.cz"

      # Case id text (no live link — DD case route requires auth)
      assert html =~ "DD case id"

      # Unknowns surfaces the perimeter-unavailable note
      assert html =~ "Perimeter"
      assert html =~ "unavailable"

      # Raw pipeline trace block exists (engineer view)
      assert html =~ "Raw pipeline trace"
    end

    test "export click pushes cfo_demo:download event with base64 + filename", %{conn: conn, assessment: a} do
      {:ok, view, _html} = live(conn, ~p"/cfo-demo/cyber-risk/#{a.id}")

      view
      |> element("button[phx-click='export'][phx-value-format='markdown']")
      |> render_click()

      assert_push_event(view, "cfo_demo:download", %{
        filename: filename,
        content_type: content_type,
        data: data
      })

      assert filename =~ ".md"
      assert content_type =~ "text/markdown"
      assert is_binary(data)
      # Must be valid base64
      assert {:ok, decoded} = Base.decode64(data)
      assert decoded =~ "CFO Cyber-Risk Assessment"
      assert decoded =~ "Key findings"
    end

    test "html export pushes html mime + base64 of HTML doc", %{conn: conn, assessment: a} do
      {:ok, view, _html} = live(conn, ~p"/cfo-demo/cyber-risk/#{a.id}")

      view
      |> element("button[phx-click='export'][phx-value-format='html']")
      |> render_click()

      assert_push_event(view, "cfo_demo:download", %{
        filename: filename,
        content_type: content_type,
        data: data
      })

      assert filename =~ ".html"
      assert content_type =~ "text/html"
      assert {:ok, decoded} = Base.decode64(data)
      assert decoded =~ "<!DOCTYPE html>"
      assert decoded =~ "@media print"
    end
  end

  defp seeded_completed_assessment do
    {:ok, assessment} =
      CfoDemo.create_assessment(%{
        company_name: "Acme s.r.o.",
        domain: "acme.cz",
        notes: "V2 hardening test"
      })

    envelope = %{
      recommendation: %{verdict: :proceed_with_conditions},
      scorecard: %{
        total_score: 42.5,
        confidence: 0.78,
        missing_evidence: ["financial"],
        top_drivers: [
          %{
            title: "Late filings",
            category: "legal",
            risk_level: "medium",
            confidence: 0.85,
            snippet: "Two delayed filings."
          }
        ]
      },
      pipeline_telemetry: %{
        normalize: %{duration_ms: 12.3, module: "Normalizer"},
        score: %{duration_ms: 4.1, module: "ScoringEngine"}
      },
      domain_evidence: %{
        input_type: :domain,
        normalized_domain: "acme.cz",
        tld: "cz",
        perimeter_enrichment_available: false,
        reason: "stub"
      },
      case_id: "33333333-3333-3333-3333-333333333333"
    }

    CfoDemo.apply_envelope(assessment, envelope)
  end
end
