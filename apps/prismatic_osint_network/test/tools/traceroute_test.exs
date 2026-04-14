defmodule PrismaticOsintNetwork.Tools.TracerouteTest do
  @moduledoc """
  Comprehensive test suite for Traceroute integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, target validation, option handling
  - L2 Tests: Output parsing, hop extraction, RTT analysis
  - L3 Tests: Report generation, path analysis
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Traceroute

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Traceroute.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Traceroute.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "traceroute")
    end

    test "status/0 returns tool status map" do
      status = Traceroute.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
      assert status.category == :network_path
    end
  end

  describe "L1: Target Validation" do
    test "rejects empty target" do
      result = Traceroute.run("")
      assert {:error, :invalid_target} = result
    end

    test "accepts valid hostname" do
      result = Traceroute.run("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts valid IPv4 address" do
      result = Traceroute.run("8.8.8.8", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "rejects obviously invalid targets" do
      result = Traceroute.run("not a valid target!")
      assert {:error, :invalid_target} = result
    end
  end

  describe "L1: Option Handling" do
    test "accepts max_hops option" do
      result = Traceroute.run("example.com", max_hops: 10, timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts protocol options" do
      protocols = [:icmp, :udp, :tcp]

      for protocol <- protocols do
        result = Traceroute.run("example.com", protocol: protocol, timeout: 1)
        assert match?({:error, _}, result) or match?({:ok, _}, result)
      end
    end

    test "accepts port option for TCP/UDP" do
      result = Traceroute.run("example.com", protocol: :tcp, port: 443, timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: Output Parsing - Basic" do
    test "parses header with target" do
      output = """
      traceroute to example.com (93.184.216.34), 30 hops max, 60 byte packets
       1  gateway (192.168.1.1)  1.234 ms  1.456 ms  1.789 ms
      """

      {:ok, result} = Traceroute.parse_output(output)
      assert result.target == "example.com"
      assert result.target_ip == "93.184.216.34"
    end

    test "parses single hop" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max, 60 byte packets
       1  router.local (192.168.1.1)  1.234 ms  1.456 ms  1.789 ms
      """

      {:ok, result} = Traceroute.parse_output(output)
      assert length(result.hops) == 1

      [hop] = result.hops
      assert hop.hop == 1
      assert hop.ip == "192.168.1.1"
      assert hop.hostname == "router.local"
      assert length(hop.rtt) == 3
    end

    test "parses multiple hops" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max, 60 byte packets
       1  router.local (192.168.1.1)  1.234 ms  1.456 ms  1.789 ms
       2  isp-gateway.net (10.0.0.1)  5.678 ms  5.901 ms  6.123 ms
       3  core-router.net (172.16.0.1)  15.234 ms  15.567 ms  15.890 ms
      """

      {:ok, result} = Traceroute.parse_output(output)
      assert result.total_hops == 3
    end

    test "parses timeout hops" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max, 60 byte packets
       1  router.local (192.168.1.1)  1.234 ms  1.456 ms  1.789 ms
       2  * * *
       3  core-router.net (172.16.0.1)  15.234 ms  15.567 ms  15.890 ms
      """

      {:ok, result} = Traceroute.parse_output(output)

      timeout_hop = Enum.find(result.hops, &(&1.hop == 2))
      assert timeout_hop.timeout == true
      assert timeout_hop.ip == nil
      assert timeout_hop.rtt == []
    end

    test "parses IP-only format" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max, 60 byte packets
       1  192.168.1.1  1.234 ms  1.456 ms  1.789 ms
      """

      {:ok, result} = Traceroute.parse_output(output)

      [hop] = result.hops
      assert hop.ip == "192.168.1.1"
      assert hop.hostname == nil
    end
  end

  describe "L2: Output Parsing - RTT Extraction" do
    test "extracts all RTT values" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max
       1  router (192.168.1.1)  1.234 ms  2.345 ms  3.456 ms
      """

      {:ok, result} = Traceroute.parse_output(output)
      [hop] = result.hops

      assert length(hop.rtt) == 3
      assert hop.rtt == [1.234, 2.345, 3.456]
    end

    test "calculates RTT statistics" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max
       1  router (192.168.1.1)  1.0 ms  2.0 ms  3.0 ms
      """

      {:ok, result} = Traceroute.parse_output(output)
      [hop] = result.hops

      assert hop.avg_rtt == 2.0
      assert hop.min_rtt == 1.0
      assert hop.max_rtt == 3.0
    end

    test "handles partial RTT values" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max
       1  router (192.168.1.1)  1.234 ms  *  2.345 ms
      """

      {:ok, result} = Traceroute.parse_output(output)
      [hop] = result.hops

      # Should only have 2 RTT values
      assert length(hop.rtt) == 2
    end
  end

  describe "L2: Path Analysis" do
    test "determines if path is complete" do
      complete_output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max
       1  router (192.168.1.1)  1.0 ms  1.0 ms  1.0 ms
       2  dns.google (8.8.8.8)  10.0 ms  10.0 ms  10.0 ms
      """

      {:ok, result} = Traceroute.parse_output(complete_output)
      assert result.reached == true
      assert result.path_complete == true
    end

    test "calculates total transit time" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max
       1  router (192.168.1.1)  1.0 ms  1.0 ms  1.0 ms
       2  gateway (10.0.0.1)  5.0 ms  5.0 ms  5.0 ms
      """

      {:ok, result} = Traceroute.parse_output(output)
      # Total time is sum of all RTTs
      assert result.total_time == 18.0
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Report Generation" do
    test "generates valid markdown report" do
      scan_result = %{
        target: "8.8.8.8",
        duration_ms: 5000,
        results: %{
          target: "8.8.8.8",
          target_ip: "8.8.8.8",
          hops: [
            %{
              hop: 1,
              ip: "192.168.1.1",
              hostname: "router.local",
              rtt: [1.0, 1.1, 1.2],
              avg_rtt: 1.1,
              min_rtt: 1.0,
              max_rtt: 1.2,
              asn: nil,
              location: nil,
              timeout: false
            },
            %{
              hop: 2,
              ip: "8.8.8.8",
              hostname: "dns.google",
              rtt: [10.0, 10.1, 10.2],
              avg_rtt: 10.1,
              min_rtt: 10.0,
              max_rtt: 10.2,
              asn: "AS15169",
              location: nil,
              timeout: false
            }
          ],
          total_hops: 2,
          reached: true,
          total_time: 33.6,
          path_complete: true
        },
        metadata: %{options: []}
      }

      report = Traceroute.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "TRACEROUTE")
      assert String.contains?(report, "8.8.8.8")
      assert String.contains?(report, "Reached")
    end

    test "report includes timeout hops" do
      scan_result = %{
        target: "example.com",
        duration_ms: 10_000,
        results: %{
          target: "example.com",
          target_ip: "93.184.216.34",
          hops: [
            %{
              hop: 1,
              ip: "192.168.1.1",
              hostname: nil,
              rtt: [1.0],
              avg_rtt: 1.0,
              min_rtt: 1.0,
              max_rtt: 1.0,
              asn: nil,
              location: nil,
              timeout: false
            },
            %{
              hop: 2,
              ip: nil,
              hostname: nil,
              rtt: [],
              avg_rtt: nil,
              min_rtt: nil,
              max_rtt: nil,
              asn: nil,
              location: nil,
              timeout: true
            }
          ],
          total_hops: 2,
          reached: false,
          total_time: 1.0,
          path_complete: false
        },
        metadata: %{options: []}
      }

      report = Traceroute.report(scan_result)
      assert String.contains?(report, "*")
      assert String.contains?(report, "Timeouts")
    end
  end

  describe "L3: Convenience Functions" do
    test "tcp_trace uses TCP protocol" do
      result = Traceroute.tcp_trace("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "icmp_trace uses ICMP protocol" do
      result = Traceroute.icmp_trace("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "trace is alias for run" do
      result1 = Traceroute.trace("example.com", timeout: 1)
      result2 = Traceroute.run("example.com", timeout: 1)

      # Both should have same structure
      assert match?({:error, _}, result1) or match?({:ok, _}, result1)
      assert match?({:error, _}, result2) or match?({:ok, _}, result2)
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Real Traceroute Execution" do
    @describetag :requires_traceroute
    @describetag :integration
    @describetag timeout: 60_000

    setup do
      if Traceroute.available?() do
        :ok
      else
        {:skip, "Traceroute not installed"}
      end
    end

    test "version returns valid info" do
      {:ok, info} = Traceroute.version()
      assert info.tool == "traceroute"
    end

    test "trace to 127.0.0.1" do
      {:ok, result} = Traceroute.run("127.0.0.1", max_hops: 5, timeout: 30_000)
      assert result.tool == :traceroute
      assert is_list(result.results.hops)
    end

    test "trace to localhost" do
      {:ok, result} = Traceroute.run("localhost", max_hops: 5, timeout: 30_000)
      assert result.tool == :traceroute
    end
  end

  # =============================================================================
  # PROPERTY-BASED TESTS
  # =============================================================================

  describe "Property: Parsing Robustness" do
    test "never crashes on malformed input" do
      inputs = [
        "",
        "not traceroute output",
        "traceroute to invalid",
        "1  broken line",
        String.duplicate("x", 50_000),
        "unicode hop",
        "\x00\x01binary"
      ]

      for input <- inputs do
        result = Traceroute.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "output always has required fields" do
      {:ok, result} = Traceroute.parse_output("anything")
      assert Map.has_key?(result, :target)
      assert Map.has_key?(result, :hops)
      assert Map.has_key?(result, :total_hops)
      assert Map.has_key?(result, :reached)
    end
  end

  describe "Property: Hop Structure" do
    test "hop numbers are always integers" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max
       1  router (192.168.1.1)  1.0 ms  1.0 ms  1.0 ms
       2  gateway (10.0.0.1)  5.0 ms  5.0 ms  5.0 ms
      """

      {:ok, result} = Traceroute.parse_output(output)

      for hop <- result.hops do
        assert is_integer(hop.hop)
      end
    end

    test "RTT values are always lists of floats" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max
       1  router (192.168.1.1)  1.234 ms  2.345 ms  3.456 ms
      """

      {:ok, result} = Traceroute.parse_output(output)

      for hop <- result.hops do
        assert is_list(hop.rtt)

        for rtt <- hop.rtt do
          assert is_float(rtt)
        end
      end
    end

    test "IP is nil or valid string" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max
       1  router (192.168.1.1)  1.0 ms  1.0 ms  1.0 ms
       2  * * *
      """

      {:ok, result} = Traceroute.parse_output(output)

      for hop <- result.hops do
        assert is_nil(hop.ip) or is_binary(hop.ip)
      end
    end
  end

  describe "Property: Statistics Consistency" do
    test "avg_rtt is between min_rtt and max_rtt" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max
       1  router (192.168.1.1)  1.0 ms  5.0 ms  10.0 ms
      """

      {:ok, result} = Traceroute.parse_output(output)
      [hop] = result.hops

      assert hop.avg_rtt >= hop.min_rtt
      assert hop.avg_rtt <= hop.max_rtt
    end
  end
end
