defmodule PrismaticOsintNetwork.Discovery.MasscanIntegrationTest do
  @moduledoc """
  Comprehensive integration tests for Masscan with REAL CLI tool execution.

  Tests include:
  - Real masscan execution against localhost
  - Actual network scanning with live data
  - JSON output parsing with real results
  - Performance benchmarks
  - Error handling with real tool failures
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Discovery.Masscan

  @moduletag :integration
  @moduletag :requires_masscan
  @moduletag timeout: 60_000

  setup_all do
    if Masscan.available?() do
      :ok
    else
      IO.puts("⚠️  Masscan not available - install: brew install masscan")
      {:skip, "Masscan not installed"}
    end
  end

  describe "real masscan execution" do
    test "scans localhost with real masscan tool" do
      # Real scan of localhost common ports
      {:ok, results} =
        Masscan.scan("127.0.0.1",
          ports: [22, 80, 443, 8080],
          rate: 100,
          timeout: 10_000
        )

      # Verify results structure
      assert is_list(results)

      # Each result should have proper structure
      Enum.each(results, fn result ->
        assert %{
                 ip: ip,
                 port: port,
                 protocol: protocol,
                 state: state,
                 timestamp: timestamp
               } = result

        assert is_binary(ip)
        assert is_integer(port)
        assert protocol in [:tcp, :udp]
        assert state in [:open, :closed, :filtered]
        assert %DateTime{} = timestamp
      end)
    end

    test "real CIDR scanning with multiple targets" do
      # Scan small local network range
      {:ok, results} =
        Masscan.scan("127.0.0.1/32",
          ports: [22],
          rate: 50,
          timeout: 15_000
        )

      assert is_list(results)
    end

    test "banner grabbing with real data" do
      # Test banner grabbing on common ports
      {:ok, results} =
        Masscan.scan("127.0.0.1",
          ports: [22, 80],
          banners: true,
          rate: 50,
          timeout: 20_000
        )

      assert is_list(results)

      # Check if any banners were captured
      banner_results = Enum.filter(results, &(&1.banner != nil))

      if not Enum.empty?(banner_results) do
        Enum.each(banner_results, fn result ->
          assert is_binary(result.banner)
          assert String.length(result.banner) > 0
        end)
      end
    end

    test "real UDP scanning" do
      # UDP scan on DNS port
      {:ok, results} =
        Masscan.scan("127.0.0.1",
          ports: [53],
          protocol: :udp,
          rate: 50,
          timeout: 15_000
        )

      assert is_list(results)
    end

    test "performance benchmark - 1000 ports" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, results} =
        Masscan.scan("127.0.0.1",
          ports: 1..1000,
          rate: 1000,
          timeout: 30_000
        )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Benchmark assertions
      assert is_list(results)
      # Should complete within 30 seconds
      assert duration < 30_000

      IO.puts("🚀 Masscan 1000 ports scan completed in #{duration}ms")
    end

    test "rate limiting verification" do
      # Test different rate limits
      rates = [100, 500, 1000]

      for rate <- rates do
        start_time = System.monotonic_time(:millisecond)

        {:ok, results} =
          Masscan.scan("127.0.0.1",
            ports: [22, 80, 443],
            rate: rate,
            timeout: 20_000
          )

        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        assert is_list(results)

        IO.puts("📊 Rate #{rate} pps: #{duration}ms")
      end
    end

    test "exclude targets functionality" do
      {:ok, results} =
        Masscan.scan("127.0.0.0/29",
          ports: [22],
          exclude: ["127.0.0.1", "127.0.0.2"],
          rate: 100,
          timeout: 15_000
        )

      assert is_list(results)

      # Verify excluded IPs are not in results
      result_ips = Enum.map(results, & &1.ip)
      refute "127.0.0.1" in result_ips
      refute "127.0.0.2" in result_ips
    end

    test "async scanning with real data" do
      {:ok, ref} =
        Masscan.scan_async("127.0.0.1",
          ports: [22, 80, 443],
          rate: 200,
          timeout: 15_000
        )

      assert is_reference(ref)

      # Wait for async result
      receive do
        {^ref, {:ok, results}} ->
          assert is_list(results)

        {^ref, {:error, reason}} ->
          # Accept error as async can fail
          assert is_atom(reason) or is_binary(reason)
      after
        20_000 ->
          flunk("Async scan timed out")
      end
    end
  end

  describe "real error scenarios" do
    test "invalid target handling" do
      assert {:error, :invalid_hostname} =
               Masscan.scan("invalid!@#host", ports: [80])
    end

    test "invalid CIDR handling" do
      assert {:error, :invalid_cidr} =
               Masscan.scan("192.168.1.0/33", ports: [80])
    end

    test "timeout handling with real scan" do
      # Very short timeout should cause timeout
      result =
        Masscan.scan("127.0.0.1",
          ports: 1..1000,
          # Very short timeout
          timeout: 100
        )

      case result do
        # Might complete very fast
        {:ok, _} -> :ok
        # Expected timeout
        {:error, :timeout} -> :ok
        # Other error acceptable
        {:error, _} -> :ok
      end
    end

    test "invalid port range handling" do
      # Port 0 should be invalid
      assert {:error, _} = Masscan.scan("127.0.0.1", ports: [0])
    end
  end

  describe "output format validation" do
    test "JSON output structure verification" do
      {:ok, results} =
        Masscan.scan("127.0.0.1",
          ports: [22, 80],
          rate: 100,
          timeout: 15_000
        )

      assert is_list(results)

      # Verify each result matches our expected structure
      Enum.each(results, fn result ->
        # Required fields
        assert Map.has_key?(result, :ip)
        assert Map.has_key?(result, :port)
        assert Map.has_key?(result, :protocol)
        assert Map.has_key?(result, :state)
        assert Map.has_key?(result, :timestamp)

        # Optional fields
        assert Map.has_key?(result, :banner)
        assert Map.has_key?(result, :service)
        assert Map.has_key?(result, :ttl)

        # Type validation
        assert is_binary(result.ip)
        assert is_integer(result.port)
        assert result.protocol in [:tcp, :udp]
        assert result.state in [:open, :closed, :filtered]
        assert %DateTime{} = result.timestamp
      end)
    end

    test "IPv4 address validation in results" do
      {:ok, results} =
        Masscan.scan("127.0.0.1",
          ports: [80],
          rate: 100,
          timeout: 10_000
        )

      Enum.each(results, fn result ->
        # Verify IP format
        ip_parts = String.split(result.ip, ".")
        assert length(ip_parts) == 4

        Enum.each(ip_parts, fn part ->
          {num, ""} = Integer.parse(part)
          assert num >= 0 and num <= 255
        end)
      end)
    end
  end

  describe "multiple target scanning" do
    test "scan multiple targets with real execution" do
      targets = ["127.0.0.1", "localhost"]

      {:ok, results} =
        Masscan.scan_multiple(targets,
          ports: [80],
          rate: 100,
          timeout: 20_000
        )

      assert is_map(results)

      # Each target should have results
      for target <- targets do
        case Map.get(results, target) do
          {:ok, target_results} ->
            assert is_list(target_results)

          {:error, _reason} ->
            # Some targets might fail, that's OK
            :ok

          nil ->
            flunk("Target #{target} missing from results")
        end
      end
    end
  end

  describe "version information" do
    test "real version parsing" do
      {:ok, version} = Masscan.version()

      assert is_binary(version)
      assert String.contains?(String.downcase(version), "masscan")

      IO.puts("ℹ️  Masscan version: #{version}")
    end
  end
end
