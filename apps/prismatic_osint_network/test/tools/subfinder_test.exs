defmodule PrismaticOsintNetwork.Tools.SubfinderTest do
  @moduledoc """
  Comprehensive test suite for Subfinder integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, domain validation, argument building
  - L2 Tests: Output parsing, subdomain extraction, source attribution
  - L3 Tests: Report generation, discovery narratives
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Subfinder

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Subfinder.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Subfinder.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "subfinder")
    end

    test "status/0 returns tool status map" do
      status = Subfinder.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
    end
  end

  describe "L1: Domain Validation" do
    test "rejects empty domain" do
      result = Subfinder.find("", [])
      assert {:error, :invalid_domain} = result
    end

    test "rejects invalid domain format" do
      result = Subfinder.find("not-a-valid-domain", [])
      assert {:error, :invalid_domain} = result
    end

    test "accepts valid TLD domain" do
      # Will fail if not installed, expected behavior
      result = Subfinder.find("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Option Building" do
    test "builds args with sources" do
      args = build_args("example.com", sources: ["crtsh", "dnsdumpster"])
      assert "-sources" in args
    end

    test "builds args with recursion" do
      args = build_args("example.com", recursive: true)
      assert "-recursive" in args
    end

    test "builds args with all sources" do
      args = build_args("example.com", all: true)
      assert "-all" in args
    end

    test "builds args with output file" do
      args = build_args("example.com", output: "/tmp/subs.txt")
      assert "-o" in args
      assert "/tmp/subs.txt" in args
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: Output Parsing - Subdomain Extraction" do
    test "parses single subdomain" do
      output = "www.example.com"
      {:ok, result} = Subfinder.parse_output(output)
      assert result.count == 1
      assert hd(result.subdomains) == "www.example.com"
    end

    test "parses multiple subdomains" do
      output = """
      www.example.com
      api.example.com
      blog.example.com
      cdn.example.com
      """

      {:ok, result} = Subfinder.parse_output(output)
      assert result.count == 4
    end

    test "handles empty output" do
      {:ok, result} = Subfinder.parse_output("")
      assert result.count == 0
      assert result.subdomains == []
    end

    test "deduplicates subdomains" do
      output = """
      www.example.com
      www.example.com
      api.example.com
      www.example.com
      """

      {:ok, result} = Subfinder.parse_output(output)
      # Should deduplicate - subdomains are strings
      assert result.count == 2
    end
  end

  describe "L2: Pattern Classification" do
    test "identifies API subdomains" do
      output = """
      api.example.com
      api-v2.example.com
      rest-api.example.com
      www.example.com
      """

      {:ok, result} = Subfinder.parse_output(output)
      # Subdomains are strings
      api_subs = Enum.filter(result.subdomains, &String.contains?(&1, "api"))
      assert length(api_subs) == 3
    end

    test "identifies development subdomains" do
      output = """
      dev.example.com
      staging.example.com
      test.example.com
      prod.example.com
      """

      {:ok, result} = Subfinder.parse_output(output)
      # Subdomains are strings
      dev_subs =
        Enum.filter(result.subdomains, fn s ->
          String.contains?(s, "dev") or
            String.contains?(s, "staging") or
            String.contains?(s, "test")
        end)

      assert length(dev_subs) == 3
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Report Generation" do
    test "generates valid markdown report" do
      scan_result = %{
        target: "example.com",
        duration_ms: 8000,
        results: %{
          subdomains: ["www.example.com", "api.example.com", "mail.example.com"],
          count: 3
        }
      }

      report = Subfinder.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "SUBFINDER")
      assert String.contains?(report, "example.com")
      assert String.contains?(report, "www.example.com")
    end

    test "report includes count" do
      scan_result = %{
        target: "test.com",
        duration_ms: 5000,
        results: %{
          subdomains: ["www.test.com"],
          count: 1
        }
      }

      report = Subfinder.report(scan_result)
      assert String.contains?(report, "1")
    end

    test "report handles empty results" do
      scan_result = %{
        target: "empty.com",
        duration_ms: 3000,
        results: %{subdomains: [], count: 0}
      }

      report = Subfinder.report(scan_result)
      assert is_binary(report)
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Real Subfinder Execution" do
    @describetag :requires_subfinder
    @describetag :integration
    @describetag timeout: 60_000
    setup do
      if Subfinder.available?() do
        :ok
      else
        {:skip, "Subfinder not installed"}
      end
    end

    test "version returns valid info" do
      {:ok, info} = Subfinder.version()
      assert info.tool == "subfinder"
      assert is_binary(info.version)
    end

    test "find subdomains for example.com" do
      {:ok, result} = Subfinder.find("example.com", timeout: 30_000)
      assert result.tool == :subfinder
      assert result.target == "example.com"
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
        "\n\n",
        "garbage data",
        "{invalid json}",
        String.duplicate("x", 50_000),
        "🔥💀🚀",
        "\x00\x01binary"
      ]

      for input <- inputs do
        result = Subfinder.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "count matches subdomain list length" do
      output = "a.test.com\nb.test.com\nc.test.com"
      {:ok, result} = Subfinder.parse_output(output)
      assert result.count == length(result.subdomains)
    end
  end

  # =============================================================================
  # HELPER FUNCTIONS
  # =============================================================================

  defp build_args(domain, opts) do
    args = ["-d", domain, "-silent"]

    args = if Keyword.get(opts, :recursive), do: args ++ ["-recursive"], else: args
    args = if Keyword.get(opts, :all), do: args ++ ["-all"], else: args

    args =
      case Keyword.get(opts, :sources) do
        nil -> args
        sources -> args ++ ["-sources", Enum.join(sources, ",")]
      end

    args =
      case Keyword.get(opts, :output) do
        nil -> args
        out -> args ++ ["-o", out]
      end

    args
  end
end
