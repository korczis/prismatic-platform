defmodule PrismaticDd.CfoDemoTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.CfoDemo
  alias PrismaticDd.CfoDemo.{Exporter, Summarizer}
  alias PrismaticDd.Schemas.CfoAssessment

  describe "Summarizer.summarize/2" do
    test "produces a complete CFO summary from a populated envelope" do
      envelope = build_envelope()

      summary = Summarizer.summarize(envelope, company_name: "Acme s.r.o.", domain: "acme.cz")

      assert summary.cfo_severity_level == "watch"
      assert summary.board_verdict == "Proceed with conditions"
      assert summary.overall_score == 42.5
      assert summary.confidence == 0.78
      assert summary.executive_summary =~ "Acme s.r.o."
      assert summary.executive_summary =~ "acme.cz"
      assert summary.executive_summary =~ "Proceed with conditions"
      assert summary.cfo_recommendation =~ "Proceed with conditions"
      assert length(summary.top_findings) == 2
      assert length(summary.what_is_unknown) >= 2
      assert length(summary.capability_trace) == 2
      assert summary.recommended_next_action =~ "owner"
    end

    test "is defensive against an empty envelope" do
      summary = Summarizer.summarize(%{}, company_name: "Empty Co")

      assert summary.cfo_severity_level == "watch"
      assert summary.board_verdict == "Pause"
      assert is_nil(summary.overall_score)
      assert is_nil(summary.confidence)
      assert summary.top_findings == []
      assert summary.what_is_unknown == []
      assert is_binary(summary.executive_summary)
      assert summary.executive_summary =~ "Empty Co"
    end
  end

  describe "Summarizer.board_verdict/1" do
    test "maps every known verdict to one of the four board outcomes" do
      assert Summarizer.board_verdict(:proceed) == "Proceed"
      assert Summarizer.board_verdict("accept") == "Proceed"
      assert Summarizer.board_verdict(:proceed_with_conditions) == "Proceed with conditions"
      assert Summarizer.board_verdict("review") == "Proceed with conditions"
      assert Summarizer.board_verdict(:caution) == "Pause"
      assert Summarizer.board_verdict(:risk) == "Reject"
      assert Summarizer.board_verdict(:halt) == "Reject"
    end

    test "defaults to Pause for ambiguous or unknown verdicts" do
      assert Summarizer.board_verdict(:unknown) == "Pause"
      assert Summarizer.board_verdict(nil) == "Pause"
      assert Summarizer.board_verdict("something_unexpected") == "Pause"
    end
  end

  describe "Summarizer.severity_for_verdict/1" do
    test "maps verdict aliases to CFO severity" do
      assert Summarizer.severity_for_verdict(:proceed) == "informational"
      assert Summarizer.severity_for_verdict(:proceed_with_conditions) == "watch"
      assert Summarizer.severity_for_verdict("caution") == "actionable"
      assert Summarizer.severity_for_verdict(:risk) == "urgent"
      assert Summarizer.severity_for_verdict(:halt) == "critical"
      assert Summarizer.severity_for_verdict(nil) == "watch"
    end
  end

  describe "Summarizer.what_is_unknown/1 — domain stub surfacing" do
    test "surfaces a perimeter-unavailable note when domain stub is present" do
      envelope = %{
        domain_evidence: %{
          input_type: :domain,
          normalized_domain: "acme.cz",
          tld: "cz",
          perimeter_enrichment_available: false,
          reason: "offline"
        }
      }

      summary = Summarizer.summarize(envelope, company_name: "Acme")

      assert Enum.any?(summary.what_is_unknown, &String.contains?(&1, "Perimeter"))
      assert Enum.any?(summary.what_is_unknown, &String.contains?(&1, "acme.cz"))
    end

    test "tolerates string-keyed domain_evidence" do
      envelope = %{
        "domain_evidence" => %{
          "perimeter_enrichment_available" => false,
          "normalized_domain" => "example.com"
        }
      }

      summary = Summarizer.summarize(envelope, company_name: "Acme")

      assert Enum.any?(summary.what_is_unknown, &String.contains?(&1, "example.com"))
    end
  end

  describe "CfoDemo.enrich_domain/1" do
    test "records only observable facts and never fabricates scan results" do
      ev = CfoDemo.enrich_domain("Acme.CZ")

      assert ev.input_type == :domain
      assert ev.normalized_domain == "acme.cz"
      assert ev.tld == "cz"
      assert ev.perimeter_enrichment_available == false
      assert is_binary(ev.reason)
      assert %DateTime{} = ev.enriched_at

      forbidden_keys =
        ~w(open_ports vulnerabilities cve cve_count breach_count exposed_services
           certificate_count subdomain_count score_estimate)a

      for key <- forbidden_keys do
        refute Map.has_key?(ev, key), "domain stub must not surface fake key #{inspect(key)}"
      end
    end

    test "rejects non-domain inputs without raising" do
      assert is_nil(CfoDemo.enrich_domain(nil))
      assert is_nil(CfoDemo.enrich_domain(""))
      assert is_nil(CfoDemo.enrich_domain("   "))
      assert is_nil(CfoDemo.enrich_domain("plainstring"))
      assert is_nil(CfoDemo.enrich_domain("user@example.com"))
    end

    test "extracts the right TLD for multi-segment domains" do
      assert CfoDemo.enrich_domain("foo.bar.example.co.uk").tld == "uk"
      assert CfoDemo.enrich_domain("a.b").tld == "b"
    end
  end

  describe "Exporter.to_html/1" do
    test "produces a print-ready HTML document with embedded styles" do
      html = Exporter.to_html(build_assessment())

      assert html =~ "<!DOCTYPE html>"
      assert html =~ "<style>"
      assert html =~ "@media print"
      assert html =~ "page-break-inside"
      refute html =~ "<link "
      refute html =~ "<script"
    end

    test "contains every required CFO section" do
      html = Exporter.to_html(build_assessment())

      for heading <- [
            "Executive summary",
            "Risk score",
            "Confidence",
            "Recommendation",
            "Key findings",
            "Unknowns",
            "Recommended next action",
            "Capability trace"
          ] do
        assert html =~ "<h2>#{heading}</h2>", "missing section: #{heading}"
      end
    end

    test "shows the board outcome and DD case id" do
      html = Exporter.to_html(build_assessment())

      assert html =~ "Board outcome"
      assert html =~ "Proceed with conditions"
      assert html =~ "DD case id"
    end

    test "escapes HTML special characters in user inputs" do
      a = %CfoAssessment{
        id: "id-1",
        company_name: "<script>alert(1)</script>",
        status: "completed",
        envelope_snapshot: %{},
        inserted_at: DateTime.utc_now()
      }

      html = Exporter.to_html(a)

      refute html =~ "<script>alert(1)</script>"
      assert html =~ "&lt;script&gt;alert(1)&lt;/script&gt;"
    end
  end

  describe "Exporter.to_markdown/1" do
    test "contains every required CFO section as an h2 heading" do
      md = Exporter.to_markdown(build_assessment())

      for heading <- [
            "Executive summary",
            "Risk score",
            "Confidence",
            "Recommendation",
            "Key findings",
            "Unknowns",
            "Recommended next action",
            "Capability trace"
          ] do
        assert md =~ "## #{heading}", "missing section: #{heading}"
      end

      assert md =~ "Board outcome:"
      assert md =~ "Overall: **42.5/100**"
    end

    test "renders gracefully when envelope is empty" do
      a = %CfoAssessment{
        id: "id-empty",
        company_name: "Sparse Ltd",
        status: "completed",
        envelope_snapshot: %{},
        inserted_at: DateTime.utc_now()
      }

      md = Exporter.to_markdown(a)

      assert md =~ "Sparse Ltd"
      assert md =~ "_No material findings recorded._"
      assert md =~ "_No explicit unknowns identified._"
    end
  end

  describe "Exporter.export/2" do
    test "returns content_type and filename for markdown" do
      {:ok, %{content: content, content_type: ct, filename: fname}} =
        Exporter.export(build_assessment(), :markdown)

      assert is_binary(content)
      assert ct =~ "text/markdown"
      assert String.ends_with?(fname, ".md")
      assert fname =~ "acme"
    end

    test "returns content_type and filename for html" do
      {:ok, %{content: content, content_type: ct, filename: fname}} =
        Exporter.export(build_assessment(), :html)

      assert content =~ "<!DOCTYPE html>"
      assert ct =~ "text/html"
      assert String.ends_with?(fname, ".html")
    end

    test "pdf returns :not_implemented for V1" do
      assert {:error, :not_implemented} = Exporter.export(build_assessment(), :pdf)
    end
  end

  # ---------------------------------------------------------------------------
  # Fixtures
  # ---------------------------------------------------------------------------

  defp build_envelope do
    %{
      recommendation: %{verdict: :proceed_with_conditions},
      scorecard: %{
        total_score: 42.5,
        confidence: 0.78,
        missing_evidence: ["financial", "reputation"],
        top_drivers: [
          %{
            title: "Late filings",
            category: "legal",
            risk_level: "medium",
            confidence: 0.85,
            snippet: "Two delayed filings."
          },
          %{
            title: "Active litigation",
            category: "legal",
            risk_level: "high",
            confidence: 0.7,
            snippet: "One active case."
          }
        ]
      },
      pipeline_telemetry: %{
        normalize: %{duration_ms: 12.3, module: "Normalizer"},
        score: %{duration_ms: 4.1, module: "ScoringEngine"}
      },
      case_id: "case-123"
    }
  end

  defp build_assessment do
    %CfoAssessment{
      id: "11111111-1111-1111-1111-111111111111",
      company_name: "Acme s.r.o.",
      domain: "acme.cz",
      notes: nil,
      status: "completed",
      case_id: "22222222-2222-2222-2222-222222222222",
      envelope_snapshot: %{
        "recommendation" => %{"verdict" => "proceed_with_conditions"},
        "scorecard" => %{
          "total_score" => 42.5,
          "confidence" => 0.78,
          "missing_evidence" => ["financial"],
          "top_drivers" => [
            %{
              "title" => "Late filings",
              "category" => "legal",
              "risk_level" => "medium",
              "confidence" => 0.85,
              "snippet" => "Two delayed filings."
            }
          ]
        },
        "domain_evidence" => %{
          "perimeter_enrichment_available" => false,
          "normalized_domain" => "acme.cz",
          "tld" => "cz",
          "reason" => "stub"
        }
      },
      executive_summary: nil,
      cfo_recommendation: nil,
      cfo_severity_level: "watch",
      overall_score: 42.5,
      confidence: 0.78,
      inserted_at: ~U[2026-04-29 10:00:00.000000Z],
      completed_at: ~U[2026-04-29 10:00:30.000000Z]
    }
  end
end
