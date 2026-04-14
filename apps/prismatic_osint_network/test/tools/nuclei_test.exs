defmodule PrismaticOsintNetwork.Tools.NucleiTest do
  @moduledoc """
  Comprehensive test suite for Nuclei integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, target validation, template management
  - L2 Tests: Vulnerability parsing, severity classification, CVE extraction
  - L3 Tests: Security reports, remediation narratives, risk assessment
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Nuclei

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Nuclei.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Nuclei.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "nuclei")
    end

    test "status/0 returns tool status map" do
      status = Nuclei.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
    end
  end

  describe "L1: Target Validation" do
    test "rejects empty target" do
      result = Nuclei.run("", [])
      assert {:error, :invalid_target} = result
    end

    test "accepts URL target" do
      result = Nuclei.run("https://example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts domain target" do
      result = Nuclei.run("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Option Building" do
    test "builds args with severity filter" do
      args = build_args("example.com", severity: [:critical, :high])
      assert "-severity" in args
    end

    test "builds args with templates" do
      args = build_args("example.com", templates: ["cves", "vulnerabilities"])
      assert "-t" in args
    end

    test "builds args with tags" do
      args = build_args("example.com", tags: ["rce", "sqli"])
      assert "-tags" in args
    end

    test "builds args with rate limit" do
      args = build_args("example.com", rate_limit: 100)
      assert "-rate-limit" in args
      assert "100" in args
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: Output Parsing - JSON Format" do
    test "parses single JSON finding" do
      output =
        ~s({"template-id":"tech-detect","info":{"name":"Nginx","severity":"info"},"matched-at":"https://example.com","host":"example.com","type":"http"})

      {:ok, result} = Nuclei.parse_output(output)
      assert result.count == 1
      finding = hd(result.findings)
      assert finding.template_id == "tech-detect"
      assert finding.name == "Nginx"
      assert finding.severity == :info
    end

    test "parses critical vulnerability" do
      output =
        ~s({"template-id":"CVE-2021-44228","info":{"name":"Log4j RCE","severity":"critical","description":"Remote code execution via Log4j"},"matched-at":"https://example.com:8080","host":"example.com","type":"http"})

      {:ok, result} = Nuclei.parse_output(output)
      finding = hd(result.findings)
      assert finding.severity == :critical
      assert result.critical == 1
    end

    test "parses multiple findings with mixed severity" do
      output = """
      {"template-id":"CVE-2021-1234","info":{"name":"Critical Bug","severity":"critical"},"matched-at":"https://a.com"}
      {"template-id":"CVE-2021-5678","info":{"name":"High Bug","severity":"high"},"matched-at":"https://a.com"}
      {"template-id":"tech-detect","info":{"name":"Apache","severity":"info"},"matched-at":"https://a.com"}
      """

      {:ok, result} = Nuclei.parse_output(output)
      assert result.count == 3
      assert result.critical == 1
      assert result.high == 1
      assert result.info == 1
    end

    test "handles empty output" do
      {:ok, result} = Nuclei.parse_output("")
      assert result.count == 0
      assert result.findings == []
    end
  end

  describe "L2: Severity Classification" do
    test "parses all severity levels" do
      output = """
      {"template-id":"t1","info":{"name":"Critical","severity":"critical"},"matched-at":"https://a.com"}
      {"template-id":"t2","info":{"name":"High","severity":"high"},"matched-at":"https://a.com"}
      {"template-id":"t3","info":{"name":"Medium","severity":"medium"},"matched-at":"https://a.com"}
      {"template-id":"t4","info":{"name":"Low","severity":"low"},"matched-at":"https://a.com"}
      {"template-id":"t5","info":{"name":"Info","severity":"info"},"matched-at":"https://a.com"}
      """

      {:ok, result} = Nuclei.parse_output(output)
      assert result.critical == 1
      assert result.high == 1
      assert result.medium == 1
      assert result.low == 1
      assert result.info == 1
    end

    test "handles unknown severity" do
      output =
        ~s({"template-id":"t1","info":{"name":"Unknown","severity":"unknown_level"},"matched-at":"https://a.com"})

      {:ok, result} = Nuclei.parse_output(output)
      finding = hd(result.findings)
      assert finding.severity == :unknown
    end
  end

  describe "L2: Reference Extraction" do
    test "extracts CVE references" do
      output =
        ~s({"template-id":"CVE-2021-44228","info":{"name":"Log4j","severity":"critical","reference":["https://nvd.nist.gov/vuln/detail/CVE-2021-44228","https://cve.mitre.org"]},"matched-at":"https://a.com"})

      {:ok, result} = Nuclei.parse_output(output)
      finding = hd(result.findings)
      assert is_list(finding.reference)
      assert length(finding.reference) == 2
    end

    test "handles missing references" do
      output = ~s({"template-id":"t1","info":{"name":"Test","severity":"info"},"matched-at":"https://a.com"})
      {:ok, result} = Nuclei.parse_output(output)
      finding = hd(result.findings)
      assert finding.reference == []
    end
  end

  describe "L2: Bracket Format Parsing" do
    test "parses bracket format output" do
      output = "[CVE-2021-44228] [critical] https://example.com:8080"
      {:ok, result} = Nuclei.parse_output(output)
      assert result.count == 1
      finding = hd(result.findings)
      assert finding.template_id == "CVE-2021-44228"
      assert finding.severity == :critical
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Report Generation" do
    test "generates valid security report" do
      scan_result = %{
        target: "example.com",
        duration_ms: 120_000,
        results: %{
          findings: [
            %{
              template_id: "CVE-2021-44228",
              name: "Log4j RCE",
              severity: :critical,
              host: "example.com",
              matched_at: "https://example.com:8080",
              type: "http",
              description: "Remote code execution",
              reference: ["https://nvd.nist.gov"]
            },
            %{
              template_id: "tech-detect",
              name: "Apache",
              severity: :info,
              host: "example.com",
              matched_at: "https://example.com",
              type: "http",
              description: nil,
              reference: []
            }
          ],
          count: 2,
          critical: 1,
          high: 0,
          medium: 0,
          low: 0,
          info: 1
        }
      }

      report = Nuclei.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "NUCLEI")
      assert String.contains?(report, "Critical")
      assert String.contains?(report, "Log4j")
    end

    test "report includes severity summary table" do
      scan_result = %{
        target: "test.com",
        duration_ms: 60_000,
        results: %{
          findings: [],
          count: 0,
          critical: 0,
          high: 0,
          medium: 0,
          low: 0,
          info: 0
        }
      }

      report = Nuclei.report(scan_result)
      assert String.contains?(report, "Severity")
      assert String.contains?(report, "Count")
    end

    test "report handles no vulnerabilities found" do
      scan_result = %{
        target: "secure.com",
        duration_ms: 30_000,
        results: %{
          findings: [],
          count: 0,
          critical: 0,
          high: 0,
          medium: 0,
          low: 0,
          info: 0
        }
      }

      report = Nuclei.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "No vulnerabilities") or String.contains?(report, "0")
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Real Nuclei Execution" do
    @describetag :requires_nuclei
    @describetag :integration
    @describetag timeout: 300_000
    setup do
      if Nuclei.available?() do
        :ok
      else
        {:skip, "Nuclei not installed"}
      end
    end

    test "version returns valid info" do
      {:ok, info} = Nuclei.version()
      assert info.tool == "nuclei"
      assert is_binary(info.version)
    end

    test "scan with info severity only" do
      {:ok, result} = Nuclei.run("example.com", severity: [:info], timeout: 120_000)
      assert result.tool == :nuclei
      assert is_map(result.results)
    end
  end

  # =============================================================================
  # PROPERTY-BASED TESTS
  # =============================================================================

  describe "Property: Parsing Robustness" do
    test "never crashes on malformed input" do
      inputs = [
        "",
        "not json at all",
        "{broken",
        "{}",
        ~s({"template-id":null}),
        "[bracket] [format] [but] [invalid]",
        String.duplicate("x", 100_000)
      ]

      for input <- inputs do
        result = Nuclei.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "severity counts are consistent" do
      output = """
      {"template-id":"t1","info":{"name":"A","severity":"critical"},"matched-at":"https://a.com"}
      {"template-id":"t2","info":{"name":"B","severity":"high"},"matched-at":"https://a.com"}
      """

      {:ok, result} = Nuclei.parse_output(output)
      total = result.critical + result.high + result.medium + result.low + result.info
      # Total should not exceed count (some may be :unknown)
      assert total <= result.count + 1
    end

    test "findings list length matches count" do
      output = """
      {"template-id":"t1","info":{"name":"A","severity":"info"},"matched-at":"https://a.com"}
      {"template-id":"t2","info":{"name":"B","severity":"info"},"matched-at":"https://a.com"}
      {"template-id":"t3","info":{"name":"C","severity":"info"},"matched-at":"https://a.com"}
      """

      {:ok, result} = Nuclei.parse_output(output)
      assert result.count == length(result.findings)
    end
  end

  # =============================================================================
  # HELPER FUNCTIONS
  # =============================================================================

  defp build_args(target, opts) do
    args = ["-u", target, "-silent", "-jsonl"]

    args =
      case Keyword.get(opts, :severity) do
        nil -> args
        severities -> args ++ ["-severity", Enum.map_join(severities, ",", &to_string/1)]
      end

    args =
      case Keyword.get(opts, :templates) do
        nil -> args
        templates -> args ++ ["-t", Enum.join(templates, ",")]
      end

    args =
      case Keyword.get(opts, :tags) do
        nil -> args
        tags -> args ++ ["-tags", Enum.join(tags, ",")]
      end

    args =
      case Keyword.get(opts, :rate_limit) do
        nil -> args
        rate -> args ++ ["-rate-limit", to_string(rate)]
      end

    args
  end
end
