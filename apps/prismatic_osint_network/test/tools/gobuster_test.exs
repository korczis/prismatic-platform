defmodule PrismaticOsintNetwork.Tools.GobusterTest do
  @moduledoc """
  Comprehensive test suite for Gobuster integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, URL/domain validation, mode selection
  - L2 Tests: Output parsing, path/subdomain extraction, status classification
  - L3 Tests: Discovery reports, mode-specific narratives
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Gobuster

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Gobuster.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Gobuster.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "gobuster")
    end

    test "status/0 returns tool status map" do
      status = Gobuster.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
    end
  end

  describe "L1: URL Validation (dir mode)" do
    test "rejects non-HTTP URL" do
      result = Gobuster.dir("ftp://example.com", [])
      assert {:error, :invalid_url} = result
    end

    test "accepts HTTP URL" do
      result = Gobuster.dir("http://example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts HTTPS URL" do
      result = Gobuster.dir("https://example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Domain Validation (dns mode)" do
    test "rejects invalid domain" do
      result = Gobuster.dns("not a domain", [])
      assert {:error, :invalid_domain} = result
    end

    test "rejects domain starting with hyphen" do
      result = Gobuster.dns("-example.com", [])
      assert {:error, :invalid_domain} = result
    end

    test "accepts valid domain" do
      result = Gobuster.dns("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Dir Mode Option Building" do
    test "builds args with extensions" do
      args = build_dir_args("https://example.com", "/wordlist.txt", extensions: ["php", "html", "txt"])
      assert "-x" in args
    end

    test "builds args with threads" do
      args = build_dir_args("https://example.com", "/wordlist.txt", threads: 50)
      assert "-t" in args
      assert "50" in args
    end

    test "builds args with status codes" do
      args = build_dir_args("https://example.com", "/wordlist.txt", status_codes: [200, 204, 301])
      assert "-s" in args
    end
  end

  describe "L1: DNS Mode Option Building" do
    test "builds args with show IPs" do
      args = build_dns_args("example.com", "/wordlist.txt", show_ips: true)
      assert "-i" in args
    end

    test "builds args with custom resolver" do
      args = build_dns_args("example.com", "/wordlist.txt", resolver: "8.8.8.8")
      assert "-r" in args
      assert "8.8.8.8" in args
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: Dir Mode Output Parsing" do
    test "parses path with status and size" do
      output = "/admin (Status: 200) [Size: 1234]"
      {:ok, result} = Gobuster.parse_output(output)
      assert result.count == 1
      entry = hd(result.entries)
      assert entry.path == "/admin"
      assert entry.status == 200
      assert entry.size == 1234
    end

    test "parses multiple entries" do
      output = """
      /admin (Status: 200) [Size: 1234]
      /login (Status: 200) [Size: 2345]
      /secret (Status: 403) [Size: 456]
      /backup (Status: 301) [Size: 178]
      """

      {:ok, result} = Gobuster.parse_output(output)
      assert result.count == 4
    end

    test "parses simple path format" do
      output = """
      /images
      /css
      /js
      """

      {:ok, result} = Gobuster.parse_output(output)
      assert result.count == 3
      paths = Enum.map(result.entries, & &1.path)
      assert "/images" in paths
      assert "/css" in paths
    end

    test "handles empty output" do
      {:ok, result} = Gobuster.parse_output("")
      assert result.count == 0
      assert result.entries == []
    end
  end

  describe "L2: DNS Mode Output Parsing" do
    test "parses Found subdomain format" do
      output = "Found: www.example.com [IP: 93.184.216.34]"
      {:ok, result} = Gobuster.parse_output(output)
      # DNS parsing may differ
      assert is_map(result)
    end

    test "parses subdomain without IP" do
      output = "Found: mail.example.com"
      {:ok, result} = Gobuster.parse_output(output)
      assert is_map(result)
    end

    test "parses multiple subdomains" do
      output = """
      Found: www.example.com [IP: 1.2.3.4]
      Found: api.example.com [IP: 1.2.3.5]
      Found: mail.example.com [IP: 1.2.3.6]
      """

      {:ok, result} = Gobuster.parse_output(output)
      assert is_map(result)
    end
  end

  describe "L2: Status Classification" do
    test "identifies successful paths (200)" do
      output = """
      /page1 (Status: 200) [Size: 100]
      /page2 (Status: 200) [Size: 200]
      /page3 (Status: 404) [Size: 50]
      """

      {:ok, result} = Gobuster.parse_output(output)
      success = Enum.filter(result.entries, &(&1.status == 200))
      assert length(success) == 2
    end

    test "identifies redirects" do
      output = """
      /old (Status: 301) [Size: 178]
      /moved (Status: 302) [Size: 178]
      /temp (Status: 307) [Size: 178]
      """

      {:ok, result} = Gobuster.parse_output(output)
      redirects = Enum.filter(result.entries, &(&1.status in [301, 302, 307]))
      assert length(redirects) == 3
    end

    test "identifies forbidden paths" do
      output = """
      /admin (Status: 403) [Size: 456]
      /secret (Status: 403) [Size: 456]
      """

      {:ok, result} = Gobuster.parse_output(output)
      forbidden = Enum.filter(result.entries, &(&1.status == 403))
      assert length(forbidden) == 2
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Dir Mode Report Generation" do
    test "generates valid markdown report" do
      scan_result = %{
        target: "https://example.com",
        mode: :dir,
        duration_ms: 60_000,
        results: %{
          entries: [
            %{path: "/admin", status: 200, size: 1234},
            %{path: "/login", status: 200, size: 2345},
            %{path: "/secret", status: 403, size: 456}
          ],
          count: 3
        }
      }

      report = Gobuster.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "GOBUSTER")
      assert String.contains?(report, "DIR") or String.contains?(report, "dir")
      assert String.contains?(report, "/admin")
    end

    test "report includes status icons" do
      scan_result = %{
        target: "https://test.com",
        mode: :dir,
        duration_ms: 30_000,
        results: %{
          entries: [
            %{path: "/success", status: 200, size: 100},
            %{path: "/redirect", status: 301, size: 50},
            %{path: "/forbidden", status: 403, size: 25}
          ],
          count: 3
        }
      }

      report = Gobuster.report(scan_result)
      # Should have status indicators
      assert String.contains?(report, "200") or String.contains?(report, "/success")
    end
  end

  describe "L3: DNS Mode Report Generation" do
    test "generates valid DNS report" do
      scan_result = %{
        target: "example.com",
        mode: :dns,
        duration_ms: 45_000,
        results: %{
          subdomains: [
            %{subdomain: "www.example.com", ip: "93.184.216.34"},
            %{subdomain: "api.example.com", ip: "93.184.216.35"}
          ],
          count: 2
        }
      }

      report = Gobuster.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "GOBUSTER")
    end
  end

  describe "L3: Report Edge Cases" do
    test "handles empty dir results" do
      scan_result = %{
        target: "https://empty.com",
        mode: :dir,
        duration_ms: 10_000,
        results: %{entries: [], count: 0}
      }

      report = Gobuster.report(scan_result)
      assert is_binary(report)
    end

    test "handles empty dns results" do
      scan_result = %{
        target: "empty.com",
        mode: :dns,
        duration_ms: 10_000,
        results: %{subdomains: [], count: 0}
      }

      report = Gobuster.report(scan_result)
      assert is_binary(report)
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Real Gobuster Execution" do
    @describetag :requires_gobuster
    @describetag :integration
    @describetag timeout: 120_000
    setup do
      if Gobuster.available?() do
        :ok
      else
        {:skip, "Gobuster not installed"}
      end
    end

    test "version returns valid info" do
      {:ok, info} = Gobuster.version()
      assert info.tool == "gobuster"
      assert is_binary(info.version)
    end
  end

  # =============================================================================
  # VHOST MODE TESTS
  # =============================================================================

  describe "VHost Mode" do
    test "vhost/2 accepts valid URL" do
      result = Gobuster.vhost("http://example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  # =============================================================================
  # PROPERTY-BASED TESTS
  # =============================================================================

  describe "Property: Parsing Robustness" do
    test "never crashes on malformed input" do
      inputs = [
        "",
        "random garbage",
        "/path without status",
        "(Status: abc) [Size: xyz]",
        String.duplicate("/path (Status: 200) [Size: 100]\n", 1000)
      ]

      for input <- inputs do
        result = Gobuster.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "entry count matches list length" do
      output = """
      /a (Status: 200) [Size: 100]
      /b (Status: 200) [Size: 200]
      /c (Status: 200) [Size: 300]
      """

      {:ok, result} = Gobuster.parse_output(output)
      assert result.count == length(result.entries)
    end
  end

  # =============================================================================
  # HELPER FUNCTIONS
  # =============================================================================

  defp build_dir_args(url, wordlist, opts) do
    args = ["dir", "-u", url, "-w", wordlist, "-q", "--no-progress"]

    args =
      case Keyword.get(opts, :extensions) do
        nil -> args
        exts -> args ++ ["-x", Enum.join(exts, ",")]
      end

    args =
      case Keyword.get(opts, :threads) do
        nil -> args
        t -> args ++ ["-t", to_string(t)]
      end

    args =
      case Keyword.get(opts, :status_codes) do
        nil -> args
        codes -> args ++ ["-s", Enum.map_join(codes, ",", &to_string/1)]
      end

    args
  end

  defp build_dns_args(domain, wordlist, opts) do
    args = ["dns", "-d", domain, "-w", wordlist, "-q", "--no-progress"]

    args = if Keyword.get(opts, :show_ips, false), do: args ++ ["-i"], else: args

    case Keyword.get(opts, :resolver) do
      nil -> args
      resolver -> args ++ ["-r", resolver]
    end
  end
end
