defmodule PrismaticWeb.GlossaryChartRegressionTest do
  @moduledoc """
  Regression test for glossary chart and CSP functionality.

  Tests that CSP headers properly allow Chart.js and D3.js resources,
  and that analytics data structures are valid for chart rendering.

  REGRESSION FIX: 2026-03-02
  - Chart.js and D3.js not exposed globally
  - Missing error handling in JavaScript hooks
  - CSP not allowing both production domains
  - Dynamic CSP management via GenServer
  """

  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Contexts.GlossaryContext
  alias PrismaticWeb.Security.ContentSecurityPolicy

  describe "glossary chart data structures" do
    test "generates valid Chart.js usage trends JSON" do
      analytics_data = %{
        labels: ["Jan", "Feb", "Mar", "Apr", "May", "Jun"],
        datasets: [
          %{
            label: "Views",
            data: [42, 58, 35, 67, 51, 73],
            borderColor: "rgb(99, 102, 241)",
            backgroundColor: "rgba(99, 102, 241, 0.2)",
            tension: 0.3
          }
        ]
      }

      json = Jason.encode!(analytics_data)
      parsed = Jason.decode!(json)

      assert is_list(parsed["labels"])
      assert length(parsed["labels"]) == 6
      assert is_list(parsed["datasets"])
      assert hd(parsed["datasets"])["label"] == "Views"
      assert length(hd(parsed["datasets"])["data"]) == 6
    end

    test "generates valid Chart.js complexity distribution JSON" do
      analytics_data = %{
        labels: ["Beginner", "Intermediate", "Advanced", "Expert"],
        datasets: [
          %{
            data: [30, 40, 25, 5],
            backgroundColor: [
              "rgba(34, 197, 94, 0.8)",
              "rgba(59, 130, 246, 0.8)",
              "rgba(245, 158, 11, 0.8)",
              "rgba(239, 68, 68, 0.8)"
            ],
            borderWidth: 0
          }
        ]
      }

      json = Jason.encode!(analytics_data)
      parsed = Jason.decode!(json)

      assert length(parsed["labels"]) == 4
      assert hd(parsed["datasets"])["data"] == [30, 40, 25, 5]
      assert length(hd(parsed["datasets"])["backgroundColor"]) == 4
    end

    test "generates valid D3.js interconnections JSON" do
      interconnections = [
        %{from: "test-term", to: "related-term", type: "related", strength: 1},
        %{from: "test-term", to: "dependency-term", type: "dependency", strength: 2}
      ]

      json = Jason.encode!(interconnections)
      parsed = Jason.decode!(json)

      assert is_list(parsed)
      assert length(parsed) == 2
      assert hd(parsed)["from"] == "test-term"
      assert hd(parsed)["type"] == "related"
    end

    test "empty interconnections encode as valid JSON array" do
      json = Jason.encode!([])
      assert json == "[]"
      assert Jason.decode!(json) == []
    end
  end

  describe "interconnections loading (regression 2026-03-27)" do
    test "get_term_interconnections returns list for known terms" do
      result = GlossaryContext.get_term_interconnections("osint")
      assert is_list(result)
    end

    test "get_term_interconnections returns empty list for unknown terms" do
      result = GlossaryContext.get_term_interconnections("nonexistent-xyz-999")
      assert result == []
    end

    test "interconnection entries have required keys" do
      result = GlossaryContext.get_term_interconnections("osint")

      for conn <- result do
        assert Map.has_key?(conn, :target_id)
        assert Map.has_key?(conn, :relationship_type)
        assert Map.has_key?(conn, :strength)
      end
    end
  end

  describe "Chart.js hook static import removed (regression 2026-03-27)" do
    test "term_analytics_hooks.js uses dynamic Chart.js loading" do
      hooks_path = Path.join([File.cwd!(), "apps/prismatic_web/assets/js/term_analytics_hooks.js"])
      {:ok, content} = File.read(hooks_path)

      refute content =~ "import Chart from 'chart.js/auto'"
      assert content =~ "window.Chart"
    end

    test "InterconnectionsNetwork container is div not canvas" do
      source_path = Path.join([File.cwd!(), "apps/prismatic_web/lib/prismatic_web/live/glossary_term_live.ex"])
      {:ok, content} = File.read(source_path)

      assert content =~ ~s(id="interconnections-chart"\n)
      refute content =~ ~s(<canvas\n                    id="interconnections-chart")
    end

    test "not-found redirect goes to /hub/glossary" do
      source_path = Path.join([File.cwd!(), "apps/prismatic_web/lib/prismatic_web/live/glossary_term_live.ex"])
      {:ok, content} = File.read(source_path)

      assert content =~ ~s[redirect(to: "/hub/glossary")]
    end
  end

  describe "CSP header structure" do
    test "CSP header contains required directives for Chart.js and D3.js" do
      conn = get(build_conn(), "/")

      csp_header = conn |> get_resp_header("content-security-policy") |> List.first()

      # Verify CSP contains required directives
      assert csp_header =~ "default-src"
      assert csp_header =~ "script-src"
      assert csp_header =~ "style-src"
      assert csp_header =~ "connect-src"
      assert csp_header =~ "img-src"
      assert csp_header =~ "font-src"

      # Verify Chart.js/D3.js requirements
      assert csp_header =~ "'self'"
      assert csp_header =~ "'unsafe-inline'"
      assert csp_header =~ "'unsafe-eval'"

      # Verify CDN sources for Chart.js and D3.js
      assert csp_header =~ "cdn.jsdelivr.net"
      assert csp_header =~ "d3js.org"

      # Verify WebSocket connections are allowed
      assert csp_header =~ "ws:"
      assert csp_header =~ "wss:"
    end

    test "CSP header is single-line format" do
      conn = get(build_conn(), "/")

      csp_header = conn |> get_resp_header("content-security-policy") |> List.first()

      assert is_binary(csp_header)
      refute String.contains?(csp_header, "\n")

      # Verify directive count
      directives = String.split(csp_header, "; ")
      assert length(directives) >= 6
    end
  end

  describe "CSP manager dynamic configuration" do
    test "CSP manager returns valid configuration" do
      config = ContentSecurityPolicy.get_current_config()

      assert is_map(config)
      assert is_list(config.allowed_domains)
      refute Enum.empty?(config.allowed_domains)
      assert is_list(config.script_sources)
      assert "'self'" in config.script_sources
      assert "'unsafe-eval'" in config.script_sources
    end

    test "CSP manager generates valid header string" do
      header = ContentSecurityPolicy.generate_csp_header()

      assert is_binary(header)
      assert header =~ "default-src"
      assert header =~ "script-src"
      refute String.contains?(header, "\n")
    end

    test "domain detector identifies test environment" do
      {:ok, result} = PrismaticWeb.Security.DomainDetector.detect_current_environment()

      assert is_map(result)
      assert Map.has_key?(result, :environment)
      assert Map.has_key?(result, :domains)
      assert is_list(result.domains)
      assert Map.has_key?(result, :platform)
    end

    test "CSP manager health check returns healthy status" do
      health = ContentSecurityPolicy.health_check()

      assert health.status == :healthy
      assert health.domain_count > 0
      assert is_integer(health.header_length)
      assert health.header_length > 0
    end
  end
end
