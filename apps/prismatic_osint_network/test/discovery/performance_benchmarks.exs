defmodule PrismaticOsintNetwork.Discovery.PerformanceBenchmarks do
  @moduledoc """
  Performance benchmarks for discovery modules.

  Benchmarks include:
  - Speed comparisons between masscan and nmap
  - Scalability testing with different port ranges
  - Memory usage profiling
  - Concurrency performance
  - Real-world scenario timing
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintNetwork.Discovery.{HardcoreScanner, Masscan, Nmap}

  @moduletag :benchmark
  @moduletag :performance
  # 10 minutes for benchmarks
  @moduletag timeout: 600_000

  setup_all do
    tools = HardcoreScanner.check_tools()

    if tools.masscan and tools.nmap do
      :ok
    else
      {:skip, "Both masscan and nmap required for benchmarks"}
    end
  end

  describe "speed benchmarks" do
    test "masscan vs nmap speed comparison - 100 ports" do
      ports = 1..100
      target = "127.0.0.1"

      # Benchmark Masscan
      {masscan_duration, masscan_result} =
        :timer.tc(fn ->
          Masscan.scan(target,
            ports: ports,
            rate: 1000,
            timeout: 60_000
          )
        end)

      # Benchmark Nmap
      {nmap_duration, nmap_result} =
        :timer.tc(fn ->
          Nmap.scan(target,
            ports: ports,
            timing: :aggressive,
            timeout: 60_000
          )
        end)

      # Convert to milliseconds
      masscan_ms = div(masscan_duration, 1000)
      nmap_ms = div(nmap_duration, 1000)

      IO.puts("🏃 Speed Comparison (100 ports):")
      IO.puts("   Masscan: #{masscan_ms}ms")
      IO.puts("   Nmap:    #{nmap_ms}ms")

      case {masscan_result, nmap_result} do
        {{:ok, m_results}, {:ok, n_results}} ->
          IO.puts("   Results: Masscan=#{length(m_results)}, Nmap=#{length(n_results)} hosts")

          # Masscan should typically be faster for port scanning
          speedup_ratio = nmap_ms / max(masscan_ms, 1)
          IO.puts("   Speedup: #{Float.round(speedup_ratio, 2)}x")

        _ ->
          IO.puts("   One or both tools failed")
      end
    end

    test "port range scalability test" do
      target = "127.0.0.1"

      port_ranges = [
        {1..10, "10 ports"},
        {1..100, "100 ports"},
        {1..1000, "1000 ports"}
      ]

      IO.puts("📊 Scalability Test:")

      for {ports, description} <- port_ranges do
        # Test Masscan scalability
        {masscan_duration, masscan_result} =
          :timer.tc(fn ->
            Masscan.scan(target,
              ports: ports,
              rate: 2000,
              timeout: 120_000
            )
          end)

        masscan_ms = div(masscan_duration, 1000)

        case masscan_result do
          {:ok, results} ->
            port_count = Enum.count(ports)
            rate = div(port_count * 1000, max(masscan_ms, 1))
            IO.puts("   #{description}: #{masscan_ms}ms (#{rate} ports/sec)")

          {:error, reason} ->
            IO.puts("   #{description}: FAILED - #{inspect(reason)}")
        end
      end
    end

    test "rate limiting performance impact" do
      target = "127.0.0.1"
      ports = 1..50
      rates = [100, 500, 1000, 2000, 5000]

      IO.puts("⚡ Rate Limiting Impact:")

      for rate <- rates do
        {duration, result} =
          :timer.tc(fn ->
            Masscan.scan(target,
              ports: ports,
              rate: rate,
              timeout: 60_000
            )
          end)

        duration_ms = div(duration, 1000)

        case result do
          {:ok, _results} ->
            IO.puts("   Rate #{rate} pps: #{duration_ms}ms")

          {:error, reason} ->
            IO.puts("   Rate #{rate} pps: FAILED - #{inspect(reason)}")
        end
      end
    end
  end

  describe "memory usage benchmarks" do
    test "memory consumption during large scans" do
      target = "127.0.0.1"

      # Measure memory before
      {memory_before, _} = :erlang.process_info(self(), :memory)

      # Perform large scan
      {:ok, results} =
        HardcoreScanner.comprehensive_scan(target,
          ports: 1..1000,
          timeout: 180_000
        )

      # Measure memory after
      {memory_after, _} = :erlang.process_info(self(), :memory)

      memory_used = memory_after - memory_before
      memory_mb = Float.round(memory_used / (1024 * 1024), 2)

      IO.puts("🧠 Memory Usage:")
      IO.puts("   Before scan: #{Float.round(memory_before / (1024 * 1024), 2)} MB")
      IO.puts("   After scan:  #{Float.round(memory_after / (1024 * 1024), 2)} MB")
      IO.puts("   Memory used: #{memory_mb} MB")
      IO.puts("   Results:     #{length(results.hosts)} hosts")

      # Memory usage should be reasonable (< 50MB for local scan)
      assert memory_used < 50 * 1024 * 1024,
             "Excessive memory usage: #{memory_mb} MB"
    end

    test "memory cleanup after scans" do
      initial_memory = :erlang.memory(:total)

      # Perform multiple scans
      for _i <- 1..5 do
        {:ok, _} =
          HardcoreScanner.fast_discovery("127.0.0.1",
            ports: [22, 80, 443],
            timeout: 30_000
          )
      end

      # Force garbage collection
      :erlang.garbage_collect()
      :timer.sleep(100)

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory
      memory_growth_mb = Float.round(memory_growth / (1024 * 1024), 2)

      IO.puts("🗑️  Memory Cleanup:")
      IO.puts("   Initial:    #{Float.round(initial_memory / (1024 * 1024), 2)} MB")
      IO.puts("   Final:      #{Float.round(final_memory / (1024 * 1024), 2)} MB")
      IO.puts("   Growth:     #{memory_growth_mb} MB")

      # Memory growth should be minimal after cleanup
      assert memory_growth < 10 * 1024 * 1024,
             "Excessive memory growth: #{memory_growth_mb} MB"
    end
  end

  describe "concurrency benchmarks" do
    test "concurrent scanning performance" do
      targets = ["127.0.0.1", "localhost"]
      ports = [22, 80, 443]

      # Sequential scanning
      {sequential_duration, sequential_results} =
        :timer.tc(fn ->
          Enum.map(targets, fn target ->
            HardcoreScanner.fast_discovery(target,
              ports: ports,
              timeout: 30_000
            )
          end)
        end)

      # Concurrent scanning
      {concurrent_duration, concurrent_results} =
        :timer.tc(fn ->
          targets
          |> Task.async_stream(
            fn target ->
              HardcoreScanner.fast_discovery(target,
                ports: ports,
                timeout: 30_000
              )
            end,
            timeout: 45_000
          )
          |> Enum.map(fn {:ok, result} -> result end)
        end)

      sequential_ms = div(sequential_duration, 1000)
      concurrent_ms = div(concurrent_duration, 1000)

      IO.puts("🔄 Concurrency Performance:")
      IO.puts("   Sequential: #{sequential_ms}ms")
      IO.puts("   Concurrent: #{concurrent_ms}ms")

      if concurrent_ms > 0 do
        speedup = Float.round(sequential_ms / concurrent_ms, 2)
        IO.puts("   Speedup:    #{speedup}x")

        # Concurrent should be at least somewhat faster
        assert speedup >= 0.8, "Concurrency provided no benefit"
      end

      # Both should have similar result counts
      seq_count = Enum.count(sequential_results, &match?({:ok, _}, &1))
      conc_count = Enum.count(concurrent_results, &match?({:ok, _}, &1))

      assert seq_count == conc_count, "Concurrent results differ from sequential"
    end

    test "async scan performance" do
      target = "127.0.0.1"
      ports = [22, 80, 443, 8080]

      # Start multiple async scans
      {spawn_duration, refs} =
        :timer.tc(fn ->
          Enum.map(1..5, fn _i ->
            {:ok, ref} =
              Masscan.scan_async(target,
                ports: ports,
                rate: 1000,
                timeout: 30_000
              )

            ref
          end)
        end)

      # Wait for all results
      {wait_duration, results} =
        :timer.tc(fn ->
          Enum.map(refs, fn ref ->
            receive do
              {^ref, result} -> result
            after
              45_000 ->
                {:error, :timeout}
            end
          end)
        end)

      spawn_ms = div(spawn_duration, 1000)
      wait_ms = div(wait_duration, 1000)

      IO.puts("⚡ Async Performance:")
      IO.puts("   Spawn time: #{spawn_ms}ms")
      IO.puts("   Wait time:  #{wait_ms}ms")
      IO.puts("   Total time: #{spawn_ms + wait_ms}ms")

      success_count = Enum.count(results, &match?({:ok, _}, &1))
      IO.puts("   Successful: #{success_count}/#{length(refs)} scans")

      # Spawn should be very fast
      assert spawn_ms < 1000, "Async spawn too slow: #{spawn_ms}ms"
    end
  end

  describe "real-world scenario benchmarks" do
    test "enterprise network discovery simulation" do
      # Simulate discovering a small enterprise network
      # Single host simulation
      target = "127.0.0.1/32"
      common_ports = [21, 22, 23, 25, 53, 80, 110, 135, 139, 143, 443, 993, 995, 1433, 3389]

      {duration, result} =
        :timer.tc(fn ->
          HardcoreScanner.full_assessment(target,
            ports: common_ports,
            include_web: true,
            include_ssl: true,
            timeout: 300_000
          )
        end)

      duration_ms = div(duration, 1000)
      duration_min = Float.round(duration_ms / 60_000, 2)

      case result do
        {:ok, scan_result} ->
          IO.puts("🏢 Enterprise Discovery Simulation:")
          IO.puts("   Target:     #{target}")
          IO.puts("   Ports:      #{length(common_ports)} ports")
          IO.puts("   Duration:   #{duration_ms}ms (#{duration_min} min)")
          IO.puts("   Hosts:      #{scan_result.summary.hosts_up}/#{scan_result.summary.total_hosts}")
          IO.puts("   Open ports: #{scan_result.summary.open_ports}")
          IO.puts("   Services:   #{scan_result.summary.services_detected}")
          IO.puts("   Risk level: #{scan_result.summary.risk_level}")

          # Should complete in reasonable time for production use
          assert duration_ms < 300_000, "Enterprise scan too slow: #{duration_min} min"

        {:error, reason} ->
          IO.puts("❌ Enterprise simulation failed: #{inspect(reason)}")
          assert false, "Enterprise simulation failed"
      end
    end

    test "vulnerability assessment timing" do
      target = "127.0.0.1"
      ports = [22, 80, 443]

      {duration, result} =
        :timer.tc(fn ->
          HardcoreScanner.vulnerability_scan(target, [:ssl, :web], timeout: 180_000)
        end)

      duration_ms = div(duration, 1000)

      case result do
        {:ok, results} ->
          vuln_count =
            Enum.sum(
              Enum.map(results, fn host ->
                length(Map.get(host, :vulnerabilities, []))
              end)
            )

          IO.puts("🔍 Vulnerability Assessment:")
          IO.puts("   Duration:        #{duration_ms}ms")
          IO.puts("   Hosts scanned:   #{length(results)}")
          IO.puts("   Vulnerabilities: #{vuln_count}")

        {:error, reason} ->
          IO.puts("⚠️  Vulnerability scan failed: #{inspect(reason)}")
      end
    end

    test "continuous monitoring simulation" do
      # Simulate continuous monitoring with repeated scans
      target = "127.0.0.1"
      ports = [22, 80, 443]
      scan_count = 3

      IO.puts("📡 Continuous Monitoring Simulation:")

      {total_duration, scan_results} =
        :timer.tc(fn ->
          for i <- 1..scan_count do
            {duration, result} =
              :timer.tc(fn ->
                HardcoreScanner.fast_discovery(target,
                  ports: ports,
                  timeout: 30_000
                )
              end)

            duration_ms = div(duration, 1000)
            IO.puts("   Scan #{i}: #{duration_ms}ms")

            # Brief pause between scans
            :timer.sleep(1000)

            result
          end
        end)

      total_ms = div(total_duration, 1000)
      avg_ms = div(total_ms, scan_count)

      successful_scans = Enum.count(scan_results, &match?({:ok, _}, &1))

      IO.puts("   Total time:    #{total_ms}ms")
      IO.puts("   Average scan:  #{avg_ms}ms")
      IO.puts("   Success rate:  #{successful_scans}/#{scan_count}")

      # Should maintain consistent performance
      assert successful_scans >= scan_count - 1, "Too many scan failures"
    end
  end

  describe "tool efficiency comparison" do
    test "masscan efficiency for large port ranges" do
      target = "127.0.0.1"
      large_range = 1..5000

      {duration, result} =
        :timer.tc(fn ->
          Masscan.scan(target,
            ports: large_range,
            rate: 5000,
            timeout: 120_000
          )
        end)

      duration_ms = div(duration, 1000)
      port_count = Enum.count(large_range)

      case result do
        {:ok, results} ->
          rate = div(port_count * 1000, max(duration_ms, 1))

          IO.puts("⚡ Masscan Efficiency (Large Range):")
          IO.puts("   Ports:    #{port_count}")
          IO.puts("   Duration: #{duration_ms}ms")
          IO.puts("   Rate:     #{rate} ports/sec")
          IO.puts("   Results:  #{length(results)} findings")

          # Should achieve reasonable scanning rate
          assert rate > 100, "Masscan too slow: #{rate} ports/sec"

        {:error, reason} ->
          IO.puts("❌ Large range scan failed: #{inspect(reason)}")
      end
    end

    test "nmap efficiency for service detection" do
      target = "127.0.0.1"
      service_ports = [22, 25, 53, 80, 110, 143, 443, 993, 995]

      {duration, result} =
        :timer.tc(fn ->
          Nmap.scan(target,
            ports: service_ports,
            service_detection: true,
            timing: :aggressive,
            timeout: 120_000
          )
        end)

      duration_ms = div(duration, 1000)

      case result do
        {:ok, results} ->
          service_count =
            results
            |> Enum.flat_map(& &1.ports)
            |> Enum.count(&(&1.service != nil))

          IO.puts("🔍 Nmap Service Detection Efficiency:")
          IO.puts("   Ports:    #{length(service_ports)}")
          IO.puts("   Duration: #{duration_ms}ms")
          IO.puts("   Services: #{service_count} detected")

          if service_count > 0 do
            time_per_service = div(duration_ms, service_count)
            IO.puts("   Speed:    #{time_per_service}ms per service")
          end

        {:error, reason} ->
          IO.puts("❌ Service detection failed: #{inspect(reason)}")
      end
    end
  end
end
