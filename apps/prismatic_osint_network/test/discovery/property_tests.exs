defmodule PrismaticOsintNetwork.Discovery.PropertyTests do
  @moduledoc """
  Property-based tests for discovery modules using StreamData.

  Tests randomized inputs and edge cases:
  - Input validation with random data
  - Port range edge cases
  - IP address boundary conditions
  - CIDR notation validation
  - Timeout edge cases
  - Error recovery scenarios
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintNetwork.Discovery.{HardcoreScanner, Masscan, Nmap}

  @moduletag :property
  @moduletag timeout: 60_000

  describe "input validation properties" do
    property "rejects invalid IP addresses consistently" do
      check all(invalid_ip <- invalid_ip_generator()) do
        # Both tools should reject invalid IPs consistently
        masscan_result = Masscan.scan(invalid_ip, ports: [80])
        nmap_result = Nmap.scan(invalid_ip, ports: [80])

        assert match?({:error, _}, masscan_result)
        assert match?({:error, _}, nmap_result)

        # Error types should be reasonable
        {:error, masscan_error} = masscan_result
        {:error, nmap_error} = nmap_result

        assert masscan_error in [:invalid_hostname, :invalid_cidr, :invalid_target]
        assert nmap_error in [:invalid_hostname, :invalid_cidr, :invalid_target]
      end
    end

    property "handles valid IP addresses" do
      check all(valid_ip <- valid_ip_generator()) do
        # Should not immediately reject valid IPs (might fail for other reasons)
        masscan_result = Masscan.scan(valid_ip, ports: [80])
        nmap_result = Nmap.scan(valid_ip, ports: [80])

        # Should not fail due to IP validation
        case masscan_result do
          {:error, :invalid_hostname} -> flunk("Valid IP rejected by Masscan: #{valid_ip}")
          {:error, :invalid_cidr} -> flunk("Valid IP rejected by Masscan: #{valid_ip}")
          _ -> :ok
        end

        case nmap_result do
          {:error, :invalid_hostname} -> flunk("Valid IP rejected by Nmap: #{valid_ip}")
          {:error, :invalid_cidr} -> flunk("Valid IP rejected by Nmap: #{valid_ip}")
          _ -> :ok
        end
      end
    end

    property "port range validation is consistent" do
      check all(port <- integer(0..70_000)) do
        # Port 0 and ports > 65535 should be consistently rejected
        expected_valid = port >= 1 and port <= 65_535

        masscan_result = Masscan.scan("127.0.0.1", ports: [port])
        nmap_result = Nmap.scan("127.0.0.1", ports: [port])

        if not expected_valid do
          assert match?({:error, _}, masscan_result)
          assert match?({:error, _}, nmap_result)
        end
      end
    end

    property "CIDR notation validation" do
      check all({network, prefix} <- cidr_generator()) do
        cidr = "#{network}/#{prefix}"

        masscan_result = Masscan.scan(cidr, ports: [80])

        case prefix do
          p when p >= 0 and p <= 32 ->
            # Valid CIDR should not be rejected for format
            case masscan_result do
              {:error, :invalid_cidr} -> flunk("Valid CIDR rejected: #{cidr}")
              _ -> :ok
            end

          _ ->
            # Invalid prefix should be rejected
            assert {:error, :invalid_cidr} = masscan_result
        end
      end
    end
  end

  describe "timeout behavior properties" do
    property "timeout values are respected" do
      check all(timeout <- integer(100..5000)) do
        start_time = System.monotonic_time(:millisecond)

        # Quick scan with specified timeout
        _result =
          HardcoreScanner.fast_discovery("127.0.0.1",
            ports: [80],
            timeout: timeout
          )

        end_time = System.monotonic_time(:millisecond)
        actual_duration = end_time - start_time

        # Should not exceed timeout by more than 50% (accounting for overhead)
        max_allowed = timeout + div(timeout, 2)

        assert actual_duration <= max_allowed,
               "Scan took #{actual_duration}ms, expected max #{max_allowed}ms"
      end
    end

    property "very short timeouts handle gracefully" do
      check all(short_timeout <- integer(1..99)) do
        result =
          Masscan.scan("127.0.0.1",
            ports: [80],
            timeout: short_timeout
          )

        # Very short timeouts should either succeed quickly or timeout gracefully
        case result do
          # Completed quickly
          {:ok, _results} -> :ok
          # Timed out gracefully
          {:error, :timeout} -> :ok
          # Other error is acceptable
          {:error, _other} -> :ok
        end
      end
    end
  end

  describe "port specification properties" do
    property "port lists are handled correctly" do
      check all(port_list <- list_of(integer(1..65_535), min_length: 1, max_length: 20)) do
        unique_ports = Enum.uniq(port_list)

        masscan_result = Masscan.scan("127.0.0.1", ports: unique_ports)
        nmap_result = Nmap.scan("127.0.0.1", ports: unique_ports)

        # Should not fail due to port list format
        case masscan_result do
          {:error, :invalid_port_specification} ->
            flunk("Valid port list rejected by Masscan: #{inspect(unique_ports)}")

          _ ->
            :ok
        end

        case nmap_result do
          {:error, :invalid_port_specification} ->
            flunk("Valid port list rejected by Nmap: #{inspect(unique_ports)}")

          _ ->
            :ok
        end
      end
    end

    property "port ranges are handled correctly" do
      check all({start_port, end_port} <- {integer(1..1000), integer(1001..2000)}) do
        port_range = start_port..end_port

        masscan_result = Masscan.scan("127.0.0.1", ports: port_range)
        nmap_result = Nmap.scan("127.0.0.1", ports: port_range)

        # Should not fail due to port range format
        case masscan_result do
          {:error, :invalid_port_specification} ->
            flunk("Valid port range rejected by Masscan: #{inspect(port_range)}")

          _ ->
            :ok
        end

        case nmap_result do
          {:error, :invalid_port_specification} ->
            flunk("Valid port range rejected by Nmap: #{inspect(port_range)}")

          _ ->
            :ok
        end
      end
    end
  end

  describe "rate limiting properties" do
    property "masscan respects rate limits" do
      check all(rate <- integer(1..10_000)) do
        start_time = System.monotonic_time(:millisecond)

        result =
          Masscan.scan("127.0.0.1",
            ports: [80],
            rate: rate,
            timeout: 10_000
          )

        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        # Rate limiting should not cause immediate failures
        case result do
          {:error, :invalid_rate} ->
            flunk("Valid rate rejected: #{rate}")

          _ ->
            :ok
        end

        # Very high rates should not cause infinite delays
        assert duration < 15_000, "Rate #{rate} caused excessive delay: #{duration}ms"
      end
    end
  end

  describe "error recovery properties" do
    property "consecutive errors don't cause crashes" do
      check all(error_inputs <- list_of(invalid_input_generator(), max_length: 10)) do
        # Run multiple invalid scans in sequence
        Enum.each(error_inputs, fn input ->
          case input do
            {:invalid_ip, ip} ->
              _result = HardcoreScanner.fast_discovery(ip, ports: [80])

            {:invalid_port, port} ->
              _result = HardcoreScanner.fast_discovery("127.0.0.1", ports: [port])

            {:invalid_timeout, timeout} ->
              _result =
                HardcoreScanner.fast_discovery("127.0.0.1",
                  ports: [80],
                  timeout: timeout
                )
          end
        end)

        # Should not crash the process
        assert Process.alive?(self())
      end
    end
  end

  describe "data structure properties" do
    property "successful scans return consistent structures" do
      check all(_attempt <- integer(1..5)) do
        result =
          HardcoreScanner.comprehensive_scan("127.0.0.1",
            ports: [80],
            timeout: 30_000
          )

        case result do
          {:ok, scan_result} ->
            # Verify structure consistency
            assert_scan_result_structure(scan_result)

          {:error, _reason} ->
            # Errors are acceptable, but should be reasonable
            :ok
        end
      end
    end
  end

  # Helper functions and generators

  defp invalid_ip_generator do
    one_of([
      constant(""),
      constant("invalid"),
      constant("256.256.256.256"),
      constant("192.168.1"),
      constant("192.168.1.1.1"),
      constant("192.168.-1.1"),
      constant("192.168.1.256"),
      string(:ascii, min_length: 1, max_length: 50),
      binary(min_length: 1, max_length: 20)
    ])
  end

  defp valid_ip_generator do
    map(
      {integer(0..255), integer(0..255), integer(0..255), integer(0..255)},
      fn {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}" end
    )
  end

  defp cidr_generator do
    {valid_ip_generator(), integer(-10..40)}
  end

  defp invalid_input_generator do
    one_of([
      map(invalid_ip_generator(), &{:invalid_ip, &1}),
      map(integer(-1000..0), &{:invalid_port, &1}),
      map(integer(-1000..0), &{:invalid_timeout, &1})
    ])
  end

  defp assert_scan_result_structure(scan_result) do
    assert %{
             target: target,
             scan_start: scan_start,
             scan_end: scan_end,
             hosts: hosts,
             summary: summary,
             tools_used: tools_used
           } = scan_result

    assert is_binary(target)
    assert %DateTime{} = scan_start
    assert %DateTime{} = scan_end
    assert is_list(hosts)
    assert is_map(summary)
    assert is_list(tools_used)

    # Verify summary structure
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

    # Verify host structures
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
    end)
  end
end
