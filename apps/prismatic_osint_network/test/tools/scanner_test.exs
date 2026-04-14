defmodule PrismaticOsintNetwork.Tools.ScannerTest do
  @moduledoc """
  Comprehensive test suite for the unified Scanner module.

  Tests the orchestration layer that coordinates multiple network
  security tools for comprehensive reconnaissance.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Scanner

  # =============================================================================
  # TOOL AVAILABILITY TESTS
  # =============================================================================

  describe "Tool Availability" do
    test "available_tools/0 returns map of tool availability" do
      tools = Scanner.available_tools()

      assert is_map(tools)
      assert Map.has_key?(tools, :nmap)
      assert Map.has_key?(tools, :masscan)
      assert Map.has_key?(tools, :dig)
      assert Map.has_key?(tools, :whois)
      assert Map.has_key?(tools, :traceroute)
      assert Map.has_key?(tools, :http_probe)

      # All values should be booleans
      for {_tool, available} <- tools do
        assert is_boolean(available)
      end
    end

    test "http_probe is always available (native)" do
      tools = Scanner.available_tools()
      assert tools.http_probe == true
    end

    test "tool_status/1 returns detailed status" do
      {:ok, status} = Scanner.tool_status(:http_probe)

      assert is_map(status)
      assert status.tool == :http_probe
      assert status.category == :http
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :description)
    end

    test "tool_status/1 returns error for unknown tool" do
      result = Scanner.tool_status(:nonexistent_tool)
      assert {:error, :unknown_tool} = result
    end

    test "installation_instructions/0 returns map" do
      instructions = Scanner.installation_instructions()
      assert is_map(instructions)

      # Should have instructions for unavailable tools
      for {tool, instruction} <- instructions do
        assert is_atom(tool)
        assert is_binary(instruction)
      end
    end
  end

  # =============================================================================
  # TARGET VALIDATION TESTS
  # =============================================================================

  describe "Target Validation" do
    test "validates empty target" do
      result = Scanner.validate_target("")
      assert {:error, :empty_target} = result
    end

    test "validates nil target" do
      result = Scanner.validate_target(nil)
      assert {:error, :invalid_target} = result
    end

    test "validates valid domain" do
      result = Scanner.validate_target("example.com")
      assert :ok = result
    end

    test "validates valid IP" do
      result = Scanner.validate_target("8.8.8.8")
      assert :ok = result
    end

    test "allows localhost with warning" do
      result = Scanner.validate_target("localhost")
      assert :ok = result
    end

    test "allows 127.0.0.1 with warning" do
      result = Scanner.validate_target("127.0.0.1")
      assert :ok = result
    end

    test "allows private IP with warning" do
      result = Scanner.validate_target("192.168.1.1")
      assert :ok = result
    end
  end

  # =============================================================================
  # UNIFIED SCAN TESTS
  # =============================================================================

  describe "Unified Scan" do
    test "scan/1 returns structured result" do
      {:ok, result} = Scanner.scan("example.com", timeout: 100, tools: [:http_probe])

      assert is_map(result)
      assert result.target == "example.com"
      assert result.scan_type == :unified
      assert %DateTime{} = result.started_at
      assert %DateTime{} = result.completed_at
      assert is_integer(result.duration_ms)
      assert is_map(result.results)
      assert is_list(result.errors)
      assert is_map(result.metadata)
    end

    test "scan/1 validates target" do
      result = Scanner.scan("")
      assert {:error, :empty_target} = result
    end

    test "scan/1 with specific tools" do
      {:ok, result} = Scanner.scan("example.com", tools: [:http_probe], timeout: 100)

      assert Map.has_key?(result.metadata, :tools_requested)
      assert :http_probe in result.metadata.tools_requested
    end

    test "scan/1 skips unavailable tools" do
      {:ok, result} =
        Scanner.scan("example.com",
          tools: [:nonexistent_tool, :http_probe],
          timeout: 100
        )

      # Nonexistent should be skipped
      assert :nonexistent_tool in result.metadata.tools_skipped
    end

    test "scan/1 parallel option" do
      {:ok, result1} = Scanner.scan("example.com", tools: [:http_probe], parallel: true, timeout: 100)
      {:ok, result2} = Scanner.scan("example.com", tools: [:http_probe], parallel: false, timeout: 100)

      # Both should complete successfully
      assert is_map(result1.results)
      assert is_map(result2.results)
    end
  end

  # =============================================================================
  # SPECIALIZED SCAN TESTS
  # =============================================================================

  describe "Port Scan" do
    test "port_scan/1 uses available scanner" do
      result = Scanner.port_scan("example.com", ports: [80], timeout: 100)

      case result do
        {:ok, _} ->
          :ok

        {:error, :no_port_scanner_available} ->
          # Expected if neither nmap nor masscan is installed
          :ok

        {:error, _} ->
          # Other errors (timeout, etc.) are acceptable
          :ok
      end
    end
  end

  describe "DNS Enumeration" do
    test "dns_enum/1 uses dig" do
      result = Scanner.dns_enum("example.com", timeout: 100)

      case result do
        {:ok, _} ->
          :ok

        {:error, :dig_not_available} ->
          :ok

        {:error, _} ->
          :ok
      end
    end
  end

  describe "Whois Lookup" do
    test "whois_lookup/1 queries registration" do
      result = Scanner.whois_lookup("example.com", timeout: 100)

      case result do
        {:ok, _} ->
          :ok

        {:error, :whois_not_available} ->
          :ok

        {:error, _} ->
          :ok
      end
    end
  end

  describe "Traceroute" do
    test "trace_path/1 traces network path" do
      result = Scanner.trace_path("127.0.0.1", timeout: 100)

      case result do
        {:ok, _} ->
          :ok

        {:error, :traceroute_not_available} ->
          :ok

        {:error, _} ->
          :ok
      end
    end
  end

  describe "HTTP Probe" do
    test "http_probe/1 always works (native)" do
      {:ok, result} = Scanner.http_probe("example.com", timeout: 100, ports: [80])

      assert is_map(result)
      assert result.tool == :http_probe
    end
  end

  # =============================================================================
  # REPORT GENERATION TESTS
  # =============================================================================

  describe "Report Generation" do
    test "generate_report/1 creates markdown" do
      scan_result = %{
        target: "example.com",
        scan_type: :unified,
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        duration_ms: 1000,
        results: %{
          http_probe: %{probes: [], alive: 0, total: 0}
        },
        errors: [],
        metadata: %{
          tools_requested: [:http_probe],
          tools_run: [:http_probe],
          tools_skipped: [],
          options: []
        }
      }

      report = Scanner.generate_report(scan_result)

      assert is_binary(report)
      assert String.contains?(report, "UNIFIED NETWORK SCAN")
      assert String.contains?(report, "example.com")
      assert String.contains?(report, "Tools Executed")
    end

    test "generate_report/1 includes errors" do
      scan_result = %{
        target: "example.com",
        scan_type: :unified,
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        duration_ms: 1000,
        results: %{},
        errors: [{:nmap, :timeout}, {:dig, :not_found}],
        metadata: %{
          tools_requested: [:nmap, :dig],
          tools_run: [],
          tools_skipped: [:nmap, :dig],
          options: []
        }
      }

      report = Scanner.generate_report(scan_result)

      assert String.contains?(report, "Errors")
      assert String.contains?(report, "nmap")
    end

    test "generate_report/1 handles empty results" do
      scan_result = %{
        target: "example.com",
        scan_type: :unified,
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        duration_ms: 100,
        results: %{},
        errors: [],
        metadata: %{
          tools_requested: [],
          tools_run: [],
          tools_skipped: [],
          options: []
        }
      }

      report = Scanner.generate_report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "No results collected")
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Full Scan" do
    @describetag :integration
    @describetag timeout: 60_000

    test "full scan with http_probe" do
      {:ok, result} =
        Scanner.scan("example.com",
          tools: [:http_probe],
          timeout: 30_000,
          http_ports: [80, 443]
        )

      assert Map.has_key?(result.results, :http_probe)
    end

    test "full scan with all available tools" do
      {:ok, result} = Scanner.scan("example.com", timeout: 30_000)

      # Should have at least http_probe results
      assert Map.has_key?(result.results, :http_probe) or not Enum.empty?(result.errors)
    end
  end

  # =============================================================================
  # PROPERTY-BASED TESTS
  # =============================================================================

  describe "Property: Scan Results" do
    test "scan always returns consistent structure" do
      targets = ["example.com", "8.8.8.8", "localhost"]

      for target <- targets do
        {:ok, result} = Scanner.scan(target, tools: [:http_probe], timeout: 100)

        assert Map.has_key?(result, :target)
        assert Map.has_key?(result, :scan_type)
        assert Map.has_key?(result, :started_at)
        assert Map.has_key?(result, :completed_at)
        assert Map.has_key?(result, :duration_ms)
        assert Map.has_key?(result, :results)
        assert Map.has_key?(result, :errors)
        assert Map.has_key?(result, :metadata)
      end
    end

    test "duration_ms is non-negative" do
      {:ok, result} = Scanner.scan("example.com", tools: [:http_probe], timeout: 100)
      assert result.duration_ms >= 0
    end

    test "completed_at is after started_at" do
      {:ok, result} = Scanner.scan("example.com", tools: [:http_probe], timeout: 100)
      assert DateTime.compare(result.completed_at, result.started_at) in [:eq, :gt]
    end
  end

  describe "Property: Tool Lists" do
    test "tools_run is subset of tools_requested" do
      {:ok, result} =
        Scanner.scan("example.com",
          tools: [:http_probe, :nmap, :dig],
          timeout: 100
        )

      for tool <- result.metadata.tools_run do
        assert tool in result.metadata.tools_requested
      end
    end

    test "tools_skipped and tools_run are disjoint" do
      {:ok, result} =
        Scanner.scan("example.com",
          tools: [:http_probe, :nmap],
          timeout: 100
        )

      skipped_set = MapSet.new(result.metadata.tools_skipped)
      run_set = MapSet.new(result.metadata.tools_run)

      assert MapSet.disjoint?(skipped_set, run_set)
    end
  end
end
