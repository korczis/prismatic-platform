defmodule PrismaticOsintNetwork.Integration.NetworkToolsIntegrationTest do
  @moduledoc """
  Integration tests for network security tools.

  These tests verify end-to-end functionality of the tool integrations,
  including real network operations when tools are available.

  ## Test Categories

  - Tool availability verification
  - Cross-tool orchestration
  - Error handling and recovery
  - Result consistency across tools
  """

  use ExUnit.Case

  alias PrismaticOsintNetwork.Discovery.{Masscan, Nmap}
  alias PrismaticOsintNetwork.Tools.{Dig, HttpProbe, Scanner, Traceroute, Whois}

  @moduletag :integration
  @moduletag timeout: 120_000

  # =============================================================================
  # TOOL AVAILABILITY TESTS
  # =============================================================================

  describe "Tool Availability Verification" do
    test "all tools report availability status" do
      tools = [
        {Nmap, :nmap},
        {Masscan, :masscan},
        {Dig, :dig},
        {Whois, :whois},
        {Traceroute, :traceroute},
        {HttpProbe, :http_probe}
      ]

      for {module, name} <- tools do
        available = module.available?()
        assert is_boolean(available), "#{name}.available?() should return boolean"
      end
    end

    test "http_probe is always available (native)" do
      assert HttpProbe.available?() == true
    end

    test "scanner reports consistent availability" do
      tools = Scanner.available_tools()

      # Verify consistency with individual modules
      assert tools.http_probe == HttpProbe.available?()

      if Nmap.available?() do
        assert tools.nmap == true
      end

      if Dig.available?() do
        assert tools.dig == true
      end
    end
  end

  # =============================================================================
  # CROSS-TOOL ORCHESTRATION TESTS
  # =============================================================================

  describe "Cross-Tool Orchestration" do
    test "unified scan coordinates multiple tools" do
      {:ok, result} =
        Scanner.scan("example.com",
          tools: [:http_probe, :dig, :whois],
          timeout: 30_000
        )

      # Should have metadata about tool execution
      assert is_list(result.metadata.tools_requested)
      assert is_list(result.metadata.tools_run)
      assert is_list(result.metadata.tools_skipped)

      # http_probe should always be run (native)
      assert :http_probe in result.metadata.tools_run
    end

    test "scan handles partial tool availability" do
      {:ok, result} =
        Scanner.scan("example.com",
          tools: [:http_probe, :nonexistent_tool],
          timeout: 10_000
        )

      # Should complete despite invalid tool
      assert :nonexistent_tool in result.metadata.tools_skipped
      assert is_map(result.results)
    end

    test "parallel scan is faster than sequential" do
      # Only meaningful if multiple tools are available
      available_tools =
        Scanner.available_tools()
        |> Enum.filter(fn {_k, v} -> v end)
        |> Enum.map(fn {k, _v} -> k end)

      if length(available_tools) >= 2 do
        tools = Enum.take(available_tools, 2)

        # Parallel scan
        {parallel_time, {:ok, _}} =
          :timer.tc(fn ->
            Scanner.scan("example.com", tools: tools, parallel: true, timeout: 30_000)
          end)

        # Sequential scan
        {sequential_time, {:ok, _}} =
          :timer.tc(fn ->
            Scanner.scan("example.com", tools: tools, parallel: false, timeout: 30_000)
          end)

        # Parallel should not be significantly slower
        # (may not be faster if tools are I/O bound)
        assert parallel_time <= sequential_time * 2
      end
    end
  end

  # =============================================================================
  # HTTP PROBE INTEGRATION TESTS
  # =============================================================================

  describe "HTTP Probe Integration" do
    test "probes multiple ports for a domain" do
      {:ok, result} =
        HttpProbe.run("example.com",
          ports: [80, 443],
          timeout: 15_000
        )

      assert result.tool == :http_probe
      assert length(result.results.probes) >= 1
    end

    test "extracts headers from response" do
      {:ok, result} =
        HttpProbe.run("example.com",
          ports: [443],
          timeout: 15_000,
          extract_headers: true
        )

      # Find a successful probe
      successful =
        Enum.find(result.results.probes, fn p ->
          p.status_code >= 200 and p.status_code < 400
        end)

      if successful do
        assert is_map(successful.headers)
      end
    end

    test "detects technologies from headers" do
      {:ok, result} =
        HttpProbe.run("google.com",
          ports: [443],
          timeout: 15_000
        )

      # Google should have some detected technologies
      successful =
        Enum.find(result.results.probes, fn p ->
          p.status_code >= 200 and p.status_code < 400
        end)

      if successful do
        assert is_list(successful.technologies)
      end
    end

    test "extracts SSL certificate" do
      {:ok, result} =
        HttpProbe.run("https://example.com",
          timeout: 15_000,
          extract_cert: true
        )

      successful =
        Enum.find(result.results.probes, fn p ->
          p.status_code >= 200 and p.status_code < 400 and p.certificate != nil
        end)

      if successful do
        cert = successful.certificate
        assert Map.has_key?(cert, :subject)
        assert Map.has_key?(cert, :not_before)
        assert Map.has_key?(cert, :not_after)
      end
    end
  end

  # =============================================================================
  # DNS INTEGRATION TESTS
  # =============================================================================

  describe "DNS Integration (requires dig)" do
    setup do
      if Dig.available?() do
        :ok
      else
        {:skip, "dig not installed"}
      end
    end

    test "queries multiple record types" do
      {:ok, result} =
        Dig.run("google.com",
          record_types: [:a, :mx, :ns],
          timeout: 15_000
        )

      assert result.tool == :dig
      assert not Enum.empty?(result.results.answers) or not Enum.empty?(result.results.errors)
    end

    test "uses custom nameserver" do
      {:ok, result} =
        Dig.run("example.com",
          record_types: [:a],
          nameserver: "8.8.8.8",
          timeout: 15_000
        )

      assert result.tool == :dig
    end

    test "performs reverse DNS lookup" do
      {:ok, result} = Dig.reverse("8.8.8.8", timeout: 15_000)
      assert result.tool == :dig
    end
  end

  # =============================================================================
  # WHOIS INTEGRATION TESTS
  # =============================================================================

  describe "Whois Integration (requires whois)" do
    setup do
      if Whois.available?() do
        :ok
      else
        {:skip, "whois not installed"}
      end
    end

    test "queries domain registration" do
      {:ok, result} = Whois.run("google.com", timeout: 30_000)

      assert result.tool == :whois
      assert result.target_type == :domain
      assert is_map(result.results)
    end

    test "queries IP allocation" do
      {:ok, result} = Whois.run("8.8.8.8", timeout: 30_000)

      assert result.tool == :whois
      assert result.target_type == :ip
    end

    test "checks registration status" do
      {:ok, status} = Whois.check_registration("google.com", timeout: 30_000)

      assert Map.has_key?(status, :registered)
      assert status.registered == true
    end
  end

  # =============================================================================
  # TRACEROUTE INTEGRATION TESTS
  # =============================================================================

  describe "Traceroute Integration (requires traceroute)" do
    setup do
      if Traceroute.available?() do
        :ok
      else
        {:skip, "traceroute not installed"}
      end
    end

    test "traces path to localhost" do
      {:ok, result} = Traceroute.run("127.0.0.1", max_hops: 5, timeout: 30_000)

      assert result.tool == :traceroute
      assert is_list(result.results.hops)
    end

    test "traces path with custom max hops" do
      {:ok, result} = Traceroute.run("8.8.8.8", max_hops: 10, timeout: 60_000)

      assert result.tool == :traceroute
      assert result.results.total_hops <= 10
    end
  end

  # =============================================================================
  # PORT SCANNING INTEGRATION TESTS
  # =============================================================================

  describe "Nmap Integration (requires nmap)" do
    setup do
      if Nmap.available?() do
        :ok
      else
        {:skip, "nmap not installed"}
      end
    end

    test "scans common ports" do
      {:ok, result} = Nmap.scan("127.0.0.1", ports: [22, 80, 443], timeout: 30_000)

      assert is_list(result)
    end

    test "performs service detection" do
      {:ok, result} =
        Nmap.scan("127.0.0.1",
          ports: [22, 80],
          service_detection: true,
          timeout: 60_000
        )

      assert is_list(result)
    end
  end

  describe "Masscan Integration (requires masscan)" do
    setup do
      if Masscan.available?() do
        :ok
      else
        {:skip, "masscan not installed"}
      end
    end

    test "performs fast port scan" do
      {:ok, result} =
        Masscan.scan("127.0.0.1",
          ports: [80, 443],
          rate: 100,
          timeout: 30_000
        )

      assert is_list(result)
    end
  end

  # =============================================================================
  # ERROR HANDLING TESTS
  # =============================================================================

  describe "Error Handling" do
    test "handles invalid targets gracefully" do
      result = Scanner.scan("", tools: [:http_probe])
      assert {:error, :empty_target} = result
    end

    test "handles timeouts gracefully" do
      # Use a non-routable IP to trigger timeout
      {:ok, result} =
        Scanner.scan("192.0.2.1",
          tools: [:http_probe],
          timeout: 1_000
        )

      # Should complete without crashing
      assert is_map(result)
    end

    test "handles tool errors without crashing" do
      # Force error by using impossible port
      {:ok, result} =
        HttpProbe.run("example.com",
          ports: [1],
          timeout: 5_000
        )

      # Should return result even if all probes fail
      assert is_map(result)
    end
  end

  # =============================================================================
  # RESULT CONSISTENCY TESTS
  # =============================================================================

  describe "Result Consistency" do
    test "scan results have consistent timestamps" do
      {:ok, result} =
        Scanner.scan("example.com",
          tools: [:http_probe],
          timeout: 10_000
        )

      # started_at should be before or equal to completed_at
      assert DateTime.compare(result.started_at, result.completed_at) in [:lt, :eq]

      # duration_ms should be positive
      assert result.duration_ms >= 0
    end

    test "probe results have consistent structure" do
      {:ok, result} =
        HttpProbe.run("example.com",
          ports: [80, 443],
          timeout: 15_000
        )

      for probe <- result.results.probes do
        # All probes should have these fields
        assert Map.has_key?(probe, :url)
        assert Map.has_key?(probe, :status_code)
        assert Map.has_key?(probe, :response_time_ms)
        assert Map.has_key?(probe, :technologies)
        assert Map.has_key?(probe, :security_headers)
        assert Map.has_key?(probe, :error)

        # Type checks
        assert is_binary(probe.url)
        assert is_integer(probe.status_code)
        assert is_integer(probe.response_time_ms) or probe.response_time_ms == 0
        assert is_list(probe.technologies)
        assert is_map(probe.security_headers)
      end
    end
  end

  # =============================================================================
  # REPORT GENERATION TESTS
  # =============================================================================

  describe "Report Generation Integration" do
    test "generates complete report from scan" do
      {:ok, scan_result} =
        Scanner.scan("example.com",
          tools: [:http_probe],
          timeout: 15_000
        )

      report = Scanner.generate_report(scan_result)

      # Report should be valid markdown
      assert is_binary(report)
      assert String.contains?(report, "example.com")
      assert String.contains?(report, "UNIFIED NETWORK SCAN")
    end

    test "http_probe generates standalone report" do
      {:ok, result} =
        HttpProbe.run("example.com",
          ports: [80],
          timeout: 10_000
        )

      report = HttpProbe.report(result)

      assert is_binary(report)
      assert String.contains?(report, "HTTP PROBE")
    end
  end
end
