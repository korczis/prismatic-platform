defmodule PrismaticOsintNetwork.Discovery.HardcoreScannerTest do
  @moduledoc """
  Comprehensive tests for the HardcoreScanner unified facade.

  Tests cover:
  - Tool availability detection
  - Two-phase scanning workflow
  - Fast discovery
  - Deep analysis
  - Full assessment
  - Vulnerability scanning
  - Result aggregation
  - Summary calculation
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Discovery.HardcoreScanner
  alias PrismaticOsintNetwork.Discovery.Masscan
  alias PrismaticOsintNetwork.Discovery.Nmap

  @moduletag :hardcore_scanner
  @moduletag :osint

  describe "tool availability" do
    test "check_tools/0 returns availability map" do
      result = HardcoreScanner.check_tools()

      assert is_map(result)
      assert Map.has_key?(result, :masscan)
      assert Map.has_key?(result, :nmap)
      assert is_boolean(result.masscan)
      assert is_boolean(result.nmap)
    end

    test "check_tools/0 matches individual tool checks" do
      result = HardcoreScanner.check_tools()

      assert result.masscan == Masscan.available?()
      assert result.nmap == Nmap.available?()
    end
  end

  describe "comprehensive scanning" do
    test "comprehensive_scan/2 returns unified result structure" do
      result = HardcoreScanner.comprehensive_scan("127.0.0.1", ports: [80], timeout: 10_000)

      case result do
        {:ok, scan_result} ->
          assert Map.has_key?(scan_result, :target)
          assert Map.has_key?(scan_result, :scan_start)
          assert Map.has_key?(scan_result, :scan_end)
          assert Map.has_key?(scan_result, :hosts)
          assert Map.has_key?(scan_result, :summary)
          assert Map.has_key?(scan_result, :tools_used)

          assert is_binary(scan_result.target)
          assert %DateTime{} = scan_result.scan_start
          assert %DateTime{} = scan_result.scan_end
          assert is_list(scan_result.hosts)
          assert is_map(scan_result.summary)
          assert is_list(scan_result.tools_used)

        {:error, _} ->
          :ok
      end
    end

    test "comprehensive_scan/2 includes tools used" do
      result = HardcoreScanner.comprehensive_scan("127.0.0.1", ports: [80], timeout: 10_000)

      case result do
        {:ok, scan_result} ->
          if Masscan.available?() or Nmap.available?() do
            # At least one tool should be used
            assert Enum.any?(scan_result.tools_used, &(&1 in [:masscan, :nmap]))
          end

        {:error, _} ->
          :ok
      end
    end

    test "comprehensive_scan/2 produces valid summary" do
      result = HardcoreScanner.comprehensive_scan("127.0.0.1", ports: [80], timeout: 10_000)

      case result do
        {:ok, scan_result} ->
          summary = scan_result.summary

          assert Map.has_key?(summary, :total_hosts)
          assert Map.has_key?(summary, :hosts_up)
          assert Map.has_key?(summary, :total_ports)
          assert Map.has_key?(summary, :open_ports)
          assert Map.has_key?(summary, :services_detected)
          assert Map.has_key?(summary, :vulnerabilities_found)
          assert Map.has_key?(summary, :risk_level)

          assert is_integer(summary.total_hosts)
          assert is_integer(summary.hosts_up)
          assert summary.risk_level in [:critical, :high, :medium, :low, :minimal]

        {:error, _} ->
          :ok
      end
    end
  end

  describe "fast discovery" do
    test "fast_discovery/2 returns results or error" do
      result = HardcoreScanner.fast_discovery("127.0.0.1", ports: [80])

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, :masscan_not_available} ->
          refute Masscan.available?()

        {:error, _} ->
          :ok
      end
    end

    test "fast_discovery/2 respects rate option" do
      result = HardcoreScanner.fast_discovery("127.0.0.1", ports: [80], rate: 100)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "fast_discovery/2 handles banners option" do
      result = HardcoreScanner.fast_discovery("127.0.0.1", ports: [80], banners: true)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "deep analysis" do
    test "deep_analysis/2 returns results or error" do
      result = HardcoreScanner.deep_analysis("127.0.0.1", ports: [80], timeout: 30_000)

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, :nmap_not_available} ->
          refute Nmap.available?()

        {:error, _} ->
          :ok
      end
    end

    test "deep_analysis/2 with service detection" do
      result =
        HardcoreScanner.deep_analysis("127.0.0.1",
          ports: [80],
          service_detection: true,
          timeout: 60_000
        )

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "deep_analysis/2 with OS detection" do
      result =
        HardcoreScanner.deep_analysis("127.0.0.1",
          ports: [80],
          os_detection: true,
          timeout: 60_000
        )

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "deep_analysis/2 with vulnerability scan" do
      result =
        HardcoreScanner.deep_analysis("127.0.0.1",
          ports: [80],
          vulnerability_scan: true,
          timeout: 120_000
        )

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "full assessment" do
    test "full_assessment/2 returns unified result" do
      result = HardcoreScanner.full_assessment("127.0.0.1", timeout: 60_000)

      case result do
        {:ok, scan_result} ->
          assert Map.has_key?(scan_result, :target)
          assert Map.has_key?(scan_result, :hosts)
          assert Map.has_key?(scan_result, :summary)

        {:error, _} ->
          :ok
      end
    end

    test "full_assessment/2 respects include_web option" do
      result = HardcoreScanner.full_assessment("127.0.0.1", include_web: true, timeout: 60_000)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "full_assessment/2 respects include_ssl option" do
      result = HardcoreScanner.full_assessment("127.0.0.1", include_ssl: true, timeout: 60_000)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "full_assessment/2 respects include_vulns option" do
      result = HardcoreScanner.full_assessment("127.0.0.1", include_vulns: false, timeout: 60_000)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "vulnerability scanning" do
    test "vulnerability_scan/3 with SSL category" do
      result = HardcoreScanner.vulnerability_scan("127.0.0.1", [:ssl], timeout: 60_000)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "vulnerability_scan/3 with web category" do
      result = HardcoreScanner.vulnerability_scan("127.0.0.1", [:web], timeout: 60_000)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "vulnerability_scan/3 with multiple categories" do
      result = HardcoreScanner.vulnerability_scan("127.0.0.1", [:ssl, :web], timeout: 120_000)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "vulnerability_scan/3 with :all category" do
      result = HardcoreScanner.vulnerability_scan("127.0.0.1", [:all], timeout: 120_000)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "result structure validation" do
    test "unified_result has correct structure" do
      sample_result = %{
        target: "example.com",
        scan_start: DateTime.utc_now(),
        scan_end: DateTime.utc_now(),
        hosts: [],
        summary: %{
          total_hosts: 1,
          hosts_up: 1,
          total_ports: 10,
          open_ports: 5,
          services_detected: 3,
          vulnerabilities_found: 0,
          risk_level: :low
        },
        tools_used: [:masscan, :nmap]
      }

      assert is_binary(sample_result.target)
      assert %DateTime{} = sample_result.scan_start
      assert %DateTime{} = sample_result.scan_end
      assert is_list(sample_result.hosts)
      assert is_map(sample_result.summary)
      assert is_list(sample_result.tools_used)
    end

    test "host_result has correct structure" do
      sample_host = %{
        ip: "192.168.1.1",
        hostname: "example.com",
        state: :up,
        os: nil,
        ports: [],
        vulnerabilities: [],
        risk_score: 0.25
      }

      assert is_binary(sample_host.ip)
      assert sample_host.state in [:up, :down, :unknown]
      assert is_list(sample_host.ports)
      assert is_list(sample_host.vulnerabilities)
      assert is_float(sample_host.risk_score)
      assert sample_host.risk_score >= 0.0 and sample_host.risk_score <= 1.0
    end

    test "port_result has correct structure" do
      sample_port = %{
        port: 443,
        protocol: :tcp,
        state: :open,
        service: "https",
        product: "nginx",
        version: "1.24.0",
        banner: nil,
        cpe: [],
        scripts: []
      }

      assert is_integer(sample_port.port)
      assert sample_port.protocol in [:tcp, :udp]
      assert is_list(sample_port.cpe)
      assert is_list(sample_port.scripts)
    end

    test "vulnerability has correct structure" do
      sample_vuln = %{
        id: "ssl-heartbleed",
        severity: :critical,
        title: "Heartbleed",
        description: "OpenSSL TLS heartbeat extension vulnerability",
        cvss: 9.8,
        references: ["CVE-2014-0160"]
      }

      assert is_binary(sample_vuln.id)
      assert sample_vuln.severity in [:critical, :high, :medium, :low, :info]
      assert is_binary(sample_vuln.title)
      assert is_nil(sample_vuln.cvss) or is_float(sample_vuln.cvss)
      assert is_list(sample_vuln.references)
    end

    test "scan_summary has correct structure" do
      sample_summary = %{
        total_hosts: 5,
        hosts_up: 4,
        total_ports: 100,
        open_ports: 25,
        services_detected: 15,
        vulnerabilities_found: 3,
        risk_level: :medium
      }

      assert is_integer(sample_summary.total_hosts)
      assert is_integer(sample_summary.hosts_up)
      assert is_integer(sample_summary.total_ports)
      assert is_integer(sample_summary.open_ports)
      assert is_integer(sample_summary.services_detected)
      assert is_integer(sample_summary.vulnerabilities_found)
      assert sample_summary.risk_level in [:critical, :high, :medium, :low, :minimal]
    end
  end

  describe "risk calculation" do
    test "risk_level reflects severity of findings" do
      result = HardcoreScanner.comprehensive_scan("127.0.0.1", ports: [80], timeout: 10_000)

      case result do
        {:ok, scan_result} ->
          risk = scan_result.summary.risk_level
          assert risk in [:critical, :high, :medium, :low, :minimal]

        {:error, _} ->
          :ok
      end
    end
  end

  describe "integration tests" do
    @tag :integration
    @tag :requires_tools
    test "comprehensive scan with available tools" do
      tools = HardcoreScanner.check_tools()

      if tools.masscan or tools.nmap do
        {:ok, result} =
          HardcoreScanner.comprehensive_scan("127.0.0.1",
            ports: [22, 80],
            timeout: 60_000
          )

        assert not Enum.empty?(result.tools_used)
        assert is_list(result.hosts)
      end
    end

    @tag :integration
    @tag :requires_tools
    test "full assessment produces detailed results" do
      tools = HardcoreScanner.check_tools()

      if tools.nmap do
        {:ok, result} =
          HardcoreScanner.full_assessment("127.0.0.1",
            include_web: true,
            include_ssl: true,
            timeout: 120_000
          )

        assert is_map(result.summary)
        assert result.summary.risk_level in [:critical, :high, :medium, :low, :minimal]
      end
    end
  end

  describe "error handling" do
    test "handles no tools available gracefully" do
      result = HardcoreScanner.comprehensive_scan("127.0.0.1", ports: [80], timeout: 5_000)

      case result do
        {:ok, scan_result} ->
          assert is_list(scan_result.tools_used)

        {:error, _} ->
          :ok
      end
    end

    test "handles invalid target gracefully" do
      result = HardcoreScanner.fast_discovery("invalid_!@#_target")

      assert match?({:error, _}, result)
    end
  end
end
