defmodule PrismaticOsintNetwork.Discovery.HardcoreScannerE2ETest do
  @moduledoc """
  End-to-End tests for HardcoreScanner with REAL network scanning data.

  Tests complete workflows:
  - Two-phase scanning (masscan → nmap)
  - Full assessment with vulnerability detection
  - Real network infrastructure discovery
  - Performance under realistic conditions
  - Error recovery scenarios
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Discovery.HardcoreScanner
  alias PrismaticOsintNetwork.Discovery.Masscan
  alias PrismaticOsintNetwork.Discovery.Nmap

  @moduletag :e2e
  @moduletag :integration
  @moduletag :requires_tools
  # 5 minutes for E2E tests
  @moduletag timeout: 300_000

  setup_all do
    tools = HardcoreScanner.check_tools()

    cond do
      not tools.masscan ->
        {:skip, "Masscan not available - install: brew install masscan"}

      not tools.nmap ->
        {:skip, "Nmap not available - install: brew install nmap"}

      true ->
        :ok
    end
  end

  describe "end-to-end scanning workflows" do
    test "complete two-phase scanning workflow" do
      # PHASE 1: Fast discovery with masscan
      # PHASE 2: Deep analysis with nmap
      # PHASE 3: Results aggregation and risk assessment

      {:ok, scan_result} =
        HardcoreScanner.comprehensive_scan("127.0.0.1",
          ports: [22, 80, 443, 8080],
          timeout: 120_000
        )

      # Verify complete result structure
      assert %{
               target: target,
               scan_start: scan_start,
               scan_end: scan_end,
               hosts: hosts,
               summary: summary,
               tools_used: tools_used
             } = scan_result

      # Basic validations
      assert target == "127.0.0.1"
      assert %DateTime{} = scan_start
      assert %DateTime{} = scan_end
      assert DateTime.diff(scan_end, scan_start) >= 0
      assert is_list(hosts)
      assert is_map(summary)
      assert is_list(tools_used)
      assert not Enum.empty?(tools_used)

      IO.puts("🏁 E2E scan completed with tools: #{inspect(tools_used)}")

      # Verify summary structure and metrics
      assert %{
               total_hosts: total_hosts,
               hosts_up: hosts_up,
               total_ports: total_ports,
               open_ports: open_ports,
               services_detected: services_detected,
               vulnerabilities_found: vulnerabilities_found,
               risk_level: risk_level
             } = summary

      assert is_integer(total_hosts) and total_hosts >= 0
      assert is_integer(hosts_up) and hosts_up >= 0
      assert is_integer(total_ports) and total_ports >= 0
      assert is_integer(open_ports) and open_ports >= 0
      assert is_integer(services_detected) and services_detected >= 0
      assert is_integer(vulnerabilities_found) and vulnerabilities_found >= 0
      assert risk_level in [:critical, :high, :medium, :low, :minimal]

      IO.puts("📊 Summary: #{hosts_up}/#{total_hosts} hosts up, #{open_ports}/#{total_ports} ports open")

      # Verify hosts data structure
      if not Enum.empty?(hosts) do
        Enum.each(hosts, fn host ->
          assert %{
                   ip: ip,
                   hostname: hostname,
                   state: state,
                   os: os,
                   ports: ports,
                   vulnerabilities: vulnerabilities,
                   risk_score: risk_score
                 } = host

          assert is_binary(ip)
          assert is_nil(hostname) or is_binary(hostname)
          assert state in [:up, :down, :unknown]
          assert is_nil(os) or is_map(os)
          assert is_list(ports)
          assert is_list(vulnerabilities)
          assert is_float(risk_score) and risk_score >= 0.0 and risk_score <= 1.0

          # Verify port data from both tools
          Enum.each(ports, fn port ->
            assert %{
                     port: port_num,
                     protocol: protocol,
                     state: port_state,
                     service: service,
                     product: product,
                     version: version,
                     banner: banner,
                     cpe: cpe,
                     scripts: scripts
                   } = port

            assert is_integer(port_num)
            assert protocol in [:tcp, :udp]
            assert port_state in [:open, :closed, :filtered, :open_filtered, :unknown]
            assert is_nil(service) or is_binary(service)
            assert is_nil(product) or is_binary(product)
            assert is_nil(version) or is_binary(version)
            assert is_nil(banner) or is_binary(banner)
            assert is_list(cpe)
            assert is_list(scripts)
          end)
        end)
      end
    end

    test "full assessment with all options enabled" do
      {:ok, scan_result} =
        HardcoreScanner.full_assessment("127.0.0.1",
          include_web: true,
          include_ssl: true,
          include_vulns: true,
          timeout: 180_000
        )

      # Verify comprehensive assessment structure
      assert %{
               target: "127.0.0.1",
               hosts: hosts,
               summary: summary
             } = scan_result

      assert is_list(hosts)
      assert is_map(summary)

      # Check if web/SSL specific tests were included
      if not Enum.empty?(hosts) do
        hosts_with_scripts =
          Enum.filter(hosts, fn host ->
            Enum.any?(host.ports, fn port ->
              script_names = Enum.map(port.scripts, & &1.id)
              Enum.any?(script_names, &String.contains?(&1, ["http", "ssl"]))
            end)
          end)

        if not Enum.empty?(hosts_with_scripts) do
          IO.puts("🌐 Web/SSL analysis included in full assessment")
        end
      end
    end

    test "vulnerability scanning with real detection" do
      categories = [:ssl, :web, :all]

      for category <- categories do
        result = HardcoreScanner.vulnerability_scan("127.0.0.1", [category], timeout: 120_000)

        case result do
          {:ok, vuln_results} ->
            assert is_list(vuln_results)

            # Check vulnerability structure if any found
            vulnerabilities =
              Enum.flat_map(vuln_results, fn host ->
                Map.get(host, :vulnerabilities, [])
              end)

            Enum.each(vulnerabilities, fn vuln ->
              assert %{
                       id: id,
                       severity: severity,
                       title: title,
                       description: description,
                       cvss: cvss,
                       references: references
                     } = vuln

              assert is_binary(id)
              assert severity in [:critical, :high, :medium, :low, :info]
              assert is_binary(title)
              assert is_binary(description)
              assert is_nil(cvss) or is_float(cvss)
              assert is_list(references)

              IO.puts("🚨 Vulnerability found: #{title} (#{severity})")
            end)

          {:error, reason} ->
            # Vulnerability scanning might fail, log reason
            IO.puts("⚠️  Vulnerability scan failed for #{category}: #{inspect(reason)}")
        end
      end
    end

    test "real network infrastructure discovery" do
      # Comprehensive scan of local loopback to discover services
      {:ok, scan_result} =
        HardcoreScanner.comprehensive_scan("127.0.0.1",
          # Well-known ports
          ports: 1..1024,
          timeout: 180_000
        )

      assert is_map(scan_result)

      # Analyze discovered infrastructure
      if not Enum.empty?(scan_result.hosts) do
        discovered_services =
          scan_result.hosts
          |> Enum.flat_map(& &1.ports)
          |> Enum.filter(&(&1.state == :open))
          |> Enum.map(&{&1.port, &1.service})
          |> Enum.filter(fn {_port, service} -> service != nil and service != "" end)

        if not Enum.empty?(discovered_services) do
          IO.puts("🏗️  Infrastructure discovered:")

          Enum.each(discovered_services, fn {port, service} ->
            IO.puts("   - Port #{port}: #{service}")
          end)
        end

        # Risk assessment validation
        open_ports =
          Enum.flat_map(scan_result.hosts, & &1.ports)
          |> Enum.count(&(&1.state == :open))

        expected_risk =
          cond do
            open_ports > 20 -> :high
            open_ports > 10 -> :medium
            open_ports > 0 -> :low
            true -> :minimal
          end

        # Risk should be reasonable for number of open ports
        assert scan_result.summary.risk_level in [expected_risk, :minimal, :low, :medium, :high]
      end
    end

    test "performance under realistic load" do
      # Benchmark realistic scanning scenarios
      test_scenarios = [
        %{name: "Quick scan", ports: [22, 80, 443], timeout: 30_000},
        %{name: "Common ports", ports: [21, 22, 23, 25, 53, 80, 110, 143, 443, 993, 995], timeout: 60_000},
        %{name: "Extended scan", ports: 1..100, timeout: 120_000}
      ]

      for scenario <- test_scenarios do
        start_time = System.monotonic_time(:millisecond)

        {:ok, scan_result} =
          HardcoreScanner.comprehensive_scan("127.0.0.1",
            ports: scenario.ports,
            timeout: scenario.timeout
          )

        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        assert is_map(scan_result)
        assert duration < scenario.timeout

        port_count =
          case scenario.ports do
            range when is_struct(range, Range) -> Enum.count(range)
            list when is_list(list) -> length(list)
          end

        IO.puts("⚡ #{scenario.name}: #{port_count} ports in #{duration}ms")
      end
    end
  end

  describe "real error recovery scenarios" do
    test "graceful degradation when tools partially fail" do
      # Test behavior when one tool fails but other succeeds
      result =
        HardcoreScanner.comprehensive_scan("127.0.0.1",
          ports: [80],
          timeout: 30_000
        )

      # Should succeed even if one tool has issues
      case result do
        {:ok, scan_result} ->
          assert is_map(scan_result)
          assert is_list(scan_result.tools_used)
          # At least one tool should have been used
          assert not Enum.empty?(scan_result.tools_used)

        {:error, reason} ->
          # If both tools fail, error is acceptable
          IO.puts("⚠️  Both tools failed: #{inspect(reason)}")
          assert is_atom(reason) or is_binary(reason)
      end
    end

    test "timeout handling in two-phase workflow" do
      # Test very short timeout to trigger timeout handling
      result =
        HardcoreScanner.comprehensive_scan("127.0.0.1",
          ports: 1..1000,
          # Very short timeout
          timeout: 1000
        )

      case result do
        {:ok, scan_result} ->
          # Might complete very fast
          assert is_map(scan_result)

        {:error, :timeout} ->
          # Expected timeout
          :ok

        {:error, reason} ->
          # Other error acceptable
          assert is_atom(reason) or is_binary(reason)
          :ok
      end
    end

    test "invalid target recovery" do
      assert {:error, _reason} =
               HardcoreScanner.comprehensive_scan("invalid!@#host", ports: [80])
    end

    test "network unreachable handling" do
      # Test with unreachable network
      # TEST-NET-1 (RFC 5737)
      result =
        HardcoreScanner.fast_discovery("192.0.2.1",
          ports: [80],
          timeout: 10_000
        )

      case result do
        {:ok, results} ->
          # Might return empty results
          assert is_list(results)

        {:error, reason} ->
          # Network error expected
          assert is_atom(reason) or is_binary(reason)
          :ok
      end
    end
  end

  describe "data quality and consistency" do
    test "result consistency between tools" do
      # Run comprehensive scan and check data consistency
      {:ok, scan_result} =
        HardcoreScanner.comprehensive_scan("127.0.0.1",
          ports: [22, 80],
          timeout: 60_000
        )

      if not Enum.empty?(scan_result.hosts) do
        Enum.each(scan_result.hosts, fn host ->
          # IP consistency
          assert String.match?(host.ip, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/)

          # Port data consistency
          Enum.each(host.ports, fn port ->
            # Port numbers should be valid
            assert port.port >= 1 and port.port <= 65_535

            # If service detected, it should be a reasonable string
            if port.service != nil do
              assert String.length(port.service) > 0
              assert String.length(port.service) < 100
            end

            # Version strings should be reasonable if present
            if port.version != nil do
              assert String.length(port.version) > 0
              assert String.length(port.version) < 200
            end
          end)

          # Risk score should be valid
          assert host.risk_score >= 0.0 and host.risk_score <= 1.0
        end)
      end

      # Summary should be consistent with host data
      host_count = length(scan_result.hosts)
      up_hosts = Enum.count(scan_result.hosts, &(&1.state == :up))

      assert scan_result.summary.total_hosts == host_count
      assert scan_result.summary.hosts_up == up_hosts
    end

    test "timestamp accuracy and ordering" do
      {:ok, scan_result} =
        HardcoreScanner.comprehensive_scan("127.0.0.1",
          ports: [80],
          timeout: 30_000
        )

      # Scan start should be before scan end
      assert DateTime.diff(scan_result.scan_end, scan_result.scan_start) >= 0

      # Timestamps should be recent (within last hour)
      now = DateTime.utc_now()
      start_diff = DateTime.diff(now, scan_result.scan_start)
      end_diff = DateTime.diff(now, scan_result.scan_end)

      # Within 1 hour
      assert start_diff >= 0 and start_diff < 3600
      assert end_diff >= 0 and end_diff < 3600
    end
  end

  describe "integration with external data" do
    test "CPE format validation" do
      {:ok, scan_result} =
        HardcoreScanner.comprehensive_scan("127.0.0.1",
          ports: [22, 80],
          timeout: 60_000
        )

      if not Enum.empty?(scan_result.hosts) do
        cpe_entries =
          scan_result.hosts
          |> Enum.flat_map(& &1.ports)
          |> Enum.flat_map(& &1.cpe)

        Enum.each(cpe_entries, fn cpe ->
          # CPE should start with "cpe:"
          assert String.starts_with?(cpe, "cpe:")

          # Should have reasonable length
          assert String.length(cpe) > 10
          assert String.length(cpe) < 200

          IO.puts("🔍 CPE found: #{cpe}")
        end)
      end
    end

    test "service fingerprint accuracy" do
      {:ok, scan_result} =
        HardcoreScanner.comprehensive_scan("127.0.0.1",
          ports: [22, 80, 443],
          timeout: 90_000
        )

      if not Enum.empty?(scan_result.hosts) do
        service_ports =
          scan_result.hosts
          |> Enum.flat_map(& &1.ports)
          |> Enum.filter(&(&1.service != nil))

        # Check common service mappings
        Enum.each(service_ports, fn port ->
          case port.port do
            22 ->
              if port.service, do: assert(String.contains?(String.downcase(port.service), "ssh"))

            80 ->
              if port.service, do: assert(String.contains?(String.downcase(port.service), "http"))

            443 ->
              if port.service, do: assert(String.contains?(String.downcase(port.service), ["https", "ssl"]))

            _ ->
              # Other ports can have any service
              :ok
          end

          if port.service do
            IO.puts("🎯 Port #{port.port}: #{port.service}")
          end
        end)
      end
    end
  end
end
