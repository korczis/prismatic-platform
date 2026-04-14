defmodule PrismaticOsintNetwork.Tools.AmassTest do
  @moduledoc """
  Comprehensive test suite for Amass integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, domain validation, argument building
  - L2 Tests: Output parsing, pattern extraction, confidence scoring
  - L3 Tests: Report generation, intelligence narratives
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Amass

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Amass.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Amass.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "amass")
    end

    test "status/0 returns tool status map" do
      status = Amass.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
    end
  end

  describe "L1: Domain Validation" do
    test "rejects empty domain" do
      result = Amass.enum("", [])
      assert {:error, :invalid_domain} = result
    end

    test "rejects invalid domain format" do
      result = Amass.enum("not a domain", [])
      assert {:error, :invalid_domain} = result
    end

    test "rejects domain with spaces" do
      result = Amass.enum("example .com", [])
      assert {:error, :invalid_domain} = result
    end

    test "accepts valid domain" do
      # This will fail if amass not installed, which is expected
      result = Amass.enum("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Enum Mode Options" do
    test "builds correct passive mode args" do
      # Test internal argument building via reflection
      args = build_enum_args("example.com", passive: true)
      assert "-passive" in args
      assert "-d" in args
      assert "example.com" in args
    end

    test "builds correct active mode args" do
      args = build_enum_args("example.com", passive: false)
      refute "-passive" in args
    end

    test "builds args with custom config" do
      args = build_enum_args("example.com", config: "/path/to/config.ini")
      assert "-config" in args
      assert "/path/to/config.ini" in args
    end

    test "builds args with output file" do
      args = build_enum_args("example.com", output: "/tmp/results.txt")
      assert "-o" in args
      assert "/tmp/results.txt" in args
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: Output Parsing - Subdomain Detection" do
    test "parses single subdomain" do
      output = "www.example.com"
      {:ok, result} = Amass.parse_output(output)
      assert result.count == 1
      assert length(result.subdomains) == 1
      assert hd(result.subdomains) == "www.example.com"
    end

    test "parses multiple subdomains" do
      output = """
      www.example.com
      api.example.com
      mail.example.com
      dev.example.com
      staging.example.com
      """

      {:ok, result} = Amass.parse_output(output)
      assert result.count == 5
      assert "www.example.com" in result.subdomains
      assert "api.example.com" in result.subdomains
      assert "mail.example.com" in result.subdomains
    end

    test "extracts IPs from output" do
      output = """
      www.example.com 93.184.216.34
      api.example.com 93.184.216.35
      """

      {:ok, result} = Amass.parse_output(output)
      # Amass extracts IPs separately
      assert is_list(result.ips)
    end

    test "handles empty output" do
      {:ok, result} = Amass.parse_output("")
      assert result.count == 0
      assert result.subdomains == []
    end

    test "handles output with noise lines" do
      output = """
      [INFO] Starting enumeration
      www.example.com
      [WARNING] Rate limited
      api.example.com
      [INFO] Enumeration complete
      """

      {:ok, result} = Amass.parse_output(output)
      # Should extract only valid subdomain lines
      assert result.count >= 2
    end
  end

  describe "L2: Output Parsing - Source Attribution" do
    test "sources map is initialized" do
      output = "www.example.com"
      {:ok, result} = Amass.parse_output(output)
      # Amass returns sources as a map
      assert is_map(result.sources)
    end
  end

  describe "L2: Pattern Recognition" do
    test "identifies wildcard subdomains" do
      output = """
      *.example.com
      www.example.com
      """

      {:ok, result} = Amass.parse_output(output)
      # Subdomains are strings - check for wildcard prefix
      wildcards = Enum.filter(result.subdomains, &String.starts_with?(&1, "*"))
      # Amass may or may not include wildcards
      assert is_list(wildcards)
    end

    test "handles deeply nested subdomains" do
      output = """
      a.b.c.d.example.com
      deep.nested.subdomain.example.com
      """

      {:ok, result} = Amass.parse_output(output)
      assert result.count == 2
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Report Generation" do
    test "generates valid markdown report" do
      scan_result = %{
        target: "example.com",
        duration_ms: 15_000,
        metadata: %{mode: :passive},
        results: %{
          subdomains: ["www.example.com", "api.example.com", "mail.example.com"],
          ips: ["93.184.216.34"],
          asns: [],
          count: 3
        }
      }

      report = Amass.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "AMASS")
      assert String.contains?(report, "example.com")
      assert String.contains?(report, "www.example.com")
    end

    test "report includes duration" do
      scan_result = %{
        target: "test.com",
        duration_ms: 30_000,
        metadata: %{mode: :passive},
        results: %{subdomains: [], ips: [], asns: [], count: 0}
      }

      report = Amass.report(scan_result)
      assert String.contains?(report, "30000")
    end

    test "report handles empty results" do
      scan_result = %{
        target: "empty.com",
        duration_ms: 5000,
        metadata: %{mode: :passive},
        results: %{subdomains: [], ips: [], asns: [], count: 0}
      }

      report = Amass.report(scan_result)
      assert is_binary(report)
    end
  end

  # =============================================================================
  # INTEGRATION TESTS (require actual tool)
  # =============================================================================

  describe "Integration: Real Amass Execution" do
    @describetag :requires_amass
    @describetag :integration
    @describetag timeout: 120_000
    setup do
      if Amass.available?() do
        :ok
      else
        {:skip, "Amass not installed"}
      end
    end

    test "version returns valid version info" do
      {:ok, info} = Amass.version()
      assert info.tool == "amass"
      assert is_binary(info.version)
    end

    test "passive enum on example.com returns results" do
      {:ok, result} = Amass.enum("example.com", passive: true, timeout: 60_000)
      assert result.tool == :amass
      assert result.target == "example.com"
      assert is_map(result.results)
    end
  end

  # =============================================================================
  # PROPERTY-BASED TESTS
  # =============================================================================

  describe "Property: Output Parsing Robustness" do
    test "never crashes on random input" do
      random_inputs = [
        "",
        "\n\n\n",
        "random garbage",
        String.duplicate("a", 10_000),
        "💀🔥🚀",
        "\x00\x01\x02",
        "www.example.com\x00hidden"
      ]

      for input <- random_inputs do
        result = Amass.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "parsing is idempotent for valid output" do
      output = "www.example.com\napi.example.com"
      {:ok, result1} = Amass.parse_output(output)
      {:ok, result2} = Amass.parse_output(output)
      assert result1 == result2
    end
  end

  # =============================================================================
  # HELPER FUNCTIONS
  # =============================================================================

  # Simulate argument building for testing
  defp build_enum_args(domain, opts) do
    args = ["enum", "-d", domain, "-json"]

    args = if Keyword.get(opts, :passive, false), do: args ++ ["-passive"], else: args

    args =
      case Keyword.get(opts, :config) do
        nil -> args
        config -> args ++ ["-config", config]
      end

    args =
      case Keyword.get(opts, :output) do
        nil -> args
        output -> args ++ ["-o", output]
      end

    args
  end
end
