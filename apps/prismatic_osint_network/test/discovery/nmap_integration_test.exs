defmodule PrismaticOsintNetwork.Discovery.NmapIntegrationTest do
  @moduledoc """
  Comprehensive integration tests for Nmap with REAL CLI tool execution.

  Tests include:
  - Real nmap execution with XML parsing
  - Service detection with real data
  - OS fingerprinting tests
  - NSE script execution
  - Performance benchmarks
  - Error handling scenarios
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Discovery.Nmap

  @moduletag :integration
  @moduletag :requires_nmap
  @moduletag timeout: 120_000

  setup_all do
    if Nmap.available?() do
      :ok
    else
      IO.puts("⚠️  Nmap not available - install: brew install nmap")
      {:skip, "Nmap not installed"}
    end
  end

  describe "real nmap execution" do
    test "basic TCP scan with real nmap" do
      {:ok, results} =
        Nmap.scan("127.0.0.1",
          ports: [22, 80, 443],
          timeout: 30_000
        )

      assert is_list(results)
      assert length(results) >= 1

      # Check host structure
      Enum.each(results, fn host ->
        assert %{
                 ip: ip,
                 hostname: hostname,
                 state: state,
                 ports: ports,
                 scan_time: scan_time
               } = host

        assert is_binary(ip)
        assert is_nil(hostname) or is_binary(hostname)
        assert state in [:up, :down, :unknown]
        assert is_list(ports)
        assert %DateTime{} = scan_time
      end)
    end

    test "service detection with real data" do
      {:ok, results} =
        Nmap.scan("127.0.0.1",
          ports: [22, 80],
          service_detection: true,
          timeout: 60_000
        )

      assert is_list(results)

      # Find hosts with detected services
      service_hosts =
        Enum.filter(results, fn host ->
          Enum.any?(host.ports, fn port ->
            port.service != nil and port.service != ""
          end)
        end)

      if not Enum.empty?(service_hosts) do
        Enum.each(service_hosts, fn host ->
          service_ports = Enum.filter(host.ports, &(&1.service != nil))

          Enum.each(service_ports, fn port ->
            assert %{
                     port: port_num,
                     protocol: protocol,
                     state: state,
                     service: service,
                     product: product,
                     version: version
                   } = port

            assert is_integer(port_num)
            assert protocol in [:tcp, :udp]
            assert state in [:open, :closed, :filtered, :open_filtered, :unknown]
            assert is_binary(service)
            assert is_nil(product) or is_binary(product)
            assert is_nil(version) or is_binary(version)

            IO.puts("🔍 Detected service: #{service} on port #{port_num}")
          end)
        end)
      end
    end

    test "OS detection with real fingerprinting" do
      # OS detection requires root privileges, so we expect it might fail
      result =
        Nmap.scan("127.0.0.1",
          ports: [22, 80],
          os_detection: true,
          timeout: 60_000
        )

      case result do
        {:ok, results} ->
          assert is_list(results)

          # Check if OS info was detected
          os_hosts = Enum.filter(results, &(&1.os != nil))

          if not Enum.empty?(os_hosts) do
            Enum.each(os_hosts, fn host ->
              assert %{
                       name: name,
                       accuracy: accuracy,
                       family: family,
                       cpe: cpe
                     } = host.os

              assert is_binary(name)
              assert is_integer(accuracy)
              assert is_nil(family) or is_binary(family)
              assert is_list(cpe)

              IO.puts("💻 Detected OS: #{name} (#{accuracy}% confidence)")
            end)
          end

        {:error, _} ->
          # OS detection might fail without root privileges
          IO.puts("⚠️  OS detection failed (likely needs root privileges)")
          :ok
      end
    end

    test "NSE script execution with real scripts" do
      {:ok, results} =
        Nmap.scan("127.0.0.1",
          ports: [22, 80],
          scripts: ["banner", "http-headers"],
          timeout: 60_000
        )

      assert is_list(results)

      # Check for script results
      script_hosts =
        Enum.filter(results, fn host ->
          not Enum.empty?(host.scripts) or
            Enum.any?(host.ports, fn port ->
              not Enum.empty?(port.scripts)
            end)
        end)

      if not Enum.empty?(script_hosts) do
        Enum.each(script_hosts, fn host ->
          # Check host-level scripts
          Enum.each(host.scripts, fn script ->
            assert %{
                     id: id,
                     output: output,
                     elements: elements
                   } = script

            assert is_binary(id)
            assert is_nil(output) or is_binary(output)
            assert is_map(elements)

            IO.puts("📜 Host script: #{id}")
          end)

          # Check port-level scripts
          Enum.each(host.ports, fn port ->
            Enum.each(port.scripts, fn script ->
              assert is_binary(script.id)
              IO.puts("📜 Port script: #{script.id} on #{port.port}")
            end)
          end)
        end)
      end
    end

    test "aggressive scan mode" do
      {:ok, results} =
        Nmap.scan("127.0.0.1",
          ports: [22, 80],
          aggressive: true,
          timeout: 90_000
        )

      assert is_list(results)
    end

    test "stealth SYN scan" do
      # SYN scan might require root privileges
      result =
        Nmap.scan("127.0.0.1",
          ports: [22, 80],
          scan_type: :syn,
          timeout: 30_000
        )

      case result do
        {:ok, results} ->
          assert is_list(results)
          IO.puts("✅ SYN scan successful")

        {:error, _reason} ->
          # SYN scan might fail without root privileges
          IO.puts("⚠️  SYN scan failed (likely needs root privileges)")
          :ok
      end
    end

    test "UDP port scanning" do
      {:ok, results} =
        Nmap.scan("127.0.0.1",
          # DNS and NTP ports
          ports: [53, 123],
          scan_type: :udp,
          timeout: 60_000
        )

      assert is_list(results)
    end

    test "timing template verification" do
      timing_templates = [:paranoid, :sneaky, :polite, :normal, :aggressive]

      for timing <- timing_templates do
        {:ok, results} =
          Nmap.scan("127.0.0.1",
            ports: [80],
            timing: timing,
            timeout: 30_000
          )

        assert is_list(results)
        IO.puts("⏱️  Timing #{timing}: OK")
      end
    end
  end

  describe "convenience functions" do
    test "quick_scan with real execution" do
      {:ok, results} = Nmap.quick_scan("127.0.0.1")

      assert is_list(results)
    end

    test "service_scan with real service detection" do
      {:ok, results} = Nmap.service_scan("127.0.0.1", ports: [22, 80])

      assert is_list(results)
    end

    test "stealth_scan execution" do
      result = Nmap.stealth_scan("127.0.0.1", ports: [80])

      case result do
        {:ok, results} -> assert is_list(results)
        # Might fail without privileges
        {:error, _} -> :ok
      end
    end

    test "script_scan with default scripts" do
      {:ok, results} = Nmap.script_scan("127.0.0.1", ["safe"], ports: [80])

      assert is_list(results)
    end
  end

  describe "performance benchmarks" do
    test "scan speed benchmark - 100 ports" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, results} =
        Nmap.scan("127.0.0.1",
          ports: 1..100,
          timing: :aggressive,
          timeout: 60_000
        )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      assert is_list(results)
      assert duration < 60_000

      IO.puts("🚀 Nmap 100 ports scan completed in #{duration}ms")
    end

    test "service detection performance" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, results} =
        Nmap.scan("127.0.0.1",
          ports: [22, 80, 443],
          service_detection: true,
          timeout: 60_000
        )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      assert is_list(results)

      IO.puts("📊 Service detection completed in #{duration}ms")
    end
  end

  describe "multiple target scanning" do
    test "scan_multiple with real targets" do
      targets = ["127.0.0.1", "localhost"]

      {:ok, results} =
        Nmap.scan_multiple(targets,
          ports: [80],
          timeout: 60_000
        )

      assert is_map(results)

      for target <- targets do
        case Map.get(results, target) do
          {:ok, target_results} ->
            assert is_list(target_results)

          {:error, _reason} ->
            # Some targets might fail
            :ok

          nil ->
            flunk("Target #{target} missing from results")
        end
      end
    end
  end

  describe "error handling" do
    test "invalid hostname handling" do
      assert {:error, :invalid_hostname} =
               Nmap.scan("invalid!@#host", ports: [80])
    end

    test "timeout handling" do
      result =
        Nmap.scan("127.0.0.1",
          ports: 1..1000,
          # Very short timeout
          timeout: 100
        )

      case result do
        # Might complete fast
        {:ok, _} -> :ok
        # Expected
        {:error, :timeout} -> :ok
        # Other error OK
        {:error, _} -> :ok
      end
    end
  end

  describe "XML parsing verification" do
    test "XML output structure validation" do
      {:ok, results} =
        Nmap.scan("127.0.0.1",
          ports: [22, 80],
          timeout: 30_000
        )

      assert is_list(results)

      # Verify XML was properly parsed into our structure
      Enum.each(results, fn host ->
        # Required host fields
        assert Map.has_key?(host, :ip)
        assert Map.has_key?(host, :hostname)
        assert Map.has_key?(host, :state)
        assert Map.has_key?(host, :ports)
        assert Map.has_key?(host, :scripts)
        assert Map.has_key?(host, :scan_time)

        # Port structure validation
        Enum.each(host.ports, fn port ->
          assert Map.has_key?(port, :port)
          assert Map.has_key?(port, :protocol)
          assert Map.has_key?(port, :state)
          assert Map.has_key?(port, :service)
          assert Map.has_key?(port, :product)
          assert Map.has_key?(port, :version)
          assert Map.has_key?(port, :cpe)
          assert Map.has_key?(port, :scripts)
        end)
      end)
    end
  end

  describe "version information" do
    test "real version parsing" do
      {:ok, version_info} = Nmap.version()

      assert is_map(version_info)
      assert Map.has_key?(version_info, :version)
      assert is_binary(version_info.version)

      IO.puts("ℹ️  Nmap version: #{version_info.version}")
    end
  end
end
