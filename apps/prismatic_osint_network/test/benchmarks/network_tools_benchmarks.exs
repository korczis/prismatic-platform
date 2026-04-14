defmodule PrismaticOsintNetwork.Benchmarks.NetworkToolsBenchmarks do
  @moduledoc """
  Performance benchmarks for network security tools.

  Measures execution time, memory usage, and throughput for
  various scanning operations.

  Run with: mix test test/benchmarks/network_tools_benchmarks.exs --include benchmark
  """

  use ExUnit.Case

  alias PrismaticOsintNetwork.Discovery.{Masscan, Nmap}
  alias PrismaticOsintNetwork.Tools.{Dig, HttpProbe, Scanner, Traceroute, Whois}

  @moduletag :benchmark
  @moduletag timeout: 300_000

  # =============================================================================
  # HTTP PROBE BENCHMARKS
  # =============================================================================

  describe "HttpProbe Performance" do
    @tag :benchmark
    test "single URL probe latency" do
      iterations = 5
      target = "https://example.com"

      times =
        for _ <- 1..iterations do
          {time, {:ok, _}} =
            :timer.tc(fn ->
              HttpProbe.probe(target, timeout: 10_000)
            end)

          time / 1_000
        end

      avg = Enum.sum(times) / length(times)
      min = Enum.min(times)
      max = Enum.max(times)

      IO.puts("""

      HttpProbe Single URL Benchmark:
        Target: #{target}
        Iterations: #{iterations}
        Avg: #{Float.round(avg, 2)}ms
        Min: #{Float.round(min, 2)}ms
        Max: #{Float.round(max, 2)}ms
      """)

      # Should complete in reasonable time
      assert avg < 15_000
    end

    @tag :benchmark
    test "multi-port probe throughput" do
      ports = [80, 443, 8080, 8443]
      target = "example.com"

      {time, {:ok, result}} =
        :timer.tc(fn ->
          HttpProbe.run(target, ports: ports, timeout: 30_000)
        end)

      time_ms = time / 1_000
      probes_per_sec = length(result.results.probes) / (time_ms / 1_000)

      IO.puts("""

      HttpProbe Multi-Port Benchmark:
        Target: #{target}
        Ports: #{inspect(ports)}
        Total Time: #{Float.round(time_ms, 2)}ms
        Probes: #{length(result.results.probes)}
        Throughput: #{Float.round(probes_per_sec, 2)} probes/sec
      """)

      assert time_ms < 60_000
    end

    @tag :benchmark
    test "batch probe throughput" do
      targets = ["example.com", "google.com", "github.com"]

      {time, {:ok, results}} =
        :timer.tc(fn ->
          HttpProbe.probe_many(targets, ports: [443], timeout: 30_000)
        end)

      time_ms = time / 1_000
      targets_per_sec = length(targets) / (time_ms / 1_000)

      IO.puts("""

      HttpProbe Batch Benchmark:
        Targets: #{length(targets)}
        Total Time: #{Float.round(time_ms, 2)}ms
        Results: #{length(results)}
        Throughput: #{Float.round(targets_per_sec, 2)} targets/sec
      """)

      assert time_ms < 120_000
    end
  end

  # =============================================================================
  # SCANNER ORCHESTRATION BENCHMARKS
  # =============================================================================

  describe "Scanner Orchestration Performance" do
    @tag :benchmark
    test "unified scan with http_probe only" do
      target = "example.com"

      {time, {:ok, result}} =
        :timer.tc(fn ->
          Scanner.scan(target, tools: [:http_probe], timeout: 30_000)
        end)

      time_ms = time / 1_000

      IO.puts("""

      Scanner Unified (http_probe only) Benchmark:
        Target: #{target}
        Total Time: #{Float.round(time_ms, 2)}ms
        Tools Run: #{inspect(result.metadata.tools_run)}
      """)

      assert time_ms < 60_000
    end

    @tag :benchmark
    test "parallel vs sequential scan" do
      target = "example.com"
      tools = [:http_probe]

      # Parallel
      {parallel_time, {:ok, _}} =
        :timer.tc(fn ->
          Scanner.scan(target, tools: tools, parallel: true, timeout: 30_000)
        end)

      # Sequential
      {sequential_time, {:ok, _}} =
        :timer.tc(fn ->
          Scanner.scan(target, tools: tools, parallel: false, timeout: 30_000)
        end)

      parallel_ms = parallel_time / 1_000
      sequential_ms = sequential_time / 1_000

      IO.puts("""

      Scanner Parallel vs Sequential Benchmark:
        Target: #{target}
        Tools: #{inspect(tools)}
        Parallel Time: #{Float.round(parallel_ms, 2)}ms
        Sequential Time: #{Float.round(sequential_ms, 2)}ms
        Speedup: #{Float.round(sequential_ms / max(parallel_ms, 1), 2)}x
      """)
    end
  end

  # =============================================================================
  # PARSING BENCHMARKS
  # =============================================================================

  describe "Output Parsing Performance" do
    @tag :benchmark
    test "dig output parsing" do
      # Sample dig output
      output = """
      ; <<>> DiG 9.18.18 <<>> example.com A
      ;; global options: +cmd
      ;; Got answer:
      ;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 12345
      ;; flags: qr rd ra; QUERY: 1, ANSWER: 5, AUTHORITY: 0, ADDITIONAL: 1

      ;; ANSWER SECTION:
      example.com.		300	IN	A	93.184.216.34
      example.com.		300	IN	A	93.184.216.35
      example.com.		300	IN	A	93.184.216.36
      example.com.		300	IN	A	93.184.216.37
      example.com.		300	IN	A	93.184.216.38

      ;; Query time: 42 msec
      ;; SERVER: 8.8.8.8#53(8.8.8.8)
      ;; MSG SIZE  rcvd: 123
      """

      iterations = 1000

      {time, _} =
        :timer.tc(fn ->
          for _ <- 1..iterations do
            Dig.parse_output(output)
          end
        end)

      time_ms = time / 1_000
      avg_us = time / iterations

      IO.puts("""

      Dig Parse Output Benchmark:
        Iterations: #{iterations}
        Total Time: #{Float.round(time_ms, 2)}ms
        Avg per parse: #{Float.round(avg_us, 2)}us
        Throughput: #{round(iterations / (time_ms / 1_000))} parses/sec
      """)

      # Parsing should be fast
      assert avg_us < 1000
    end

    @tag :benchmark
    test "whois output parsing" do
      output = """
      Domain Name: EXAMPLE.COM
      Registry Domain ID: 2336799_DOMAIN_COM-VRSN
      Registrar: RESERVED-Internet Assigned Numbers Authority
      Creation Date: 1995-08-14T04:00:00Z
      Updated Date: 2023-08-14T07:01:38Z
      Registry Expiry Date: 2024-08-13T04:00:00Z
      Domain Status: clientDeleteProhibited
      Domain Status: clientTransferProhibited
      Name Server: A.IANA-SERVERS.NET
      Name Server: B.IANA-SERVERS.NET
      DNSSEC: signedDelegation
      """

      iterations = 1000

      {time, _} =
        :timer.tc(fn ->
          for _ <- 1..iterations do
            Whois.parse_output(output)
          end
        end)

      time_ms = time / 1_000
      avg_us = time / iterations

      IO.puts("""

      Whois Parse Output Benchmark:
        Iterations: #{iterations}
        Total Time: #{Float.round(time_ms, 2)}ms
        Avg per parse: #{Float.round(avg_us, 2)}us
        Throughput: #{round(iterations / (time_ms / 1_000))} parses/sec
      """)

      assert avg_us < 2000
    end

    @tag :benchmark
    test "traceroute output parsing" do
      output = """
      traceroute to 8.8.8.8 (8.8.8.8), 30 hops max, 60 byte packets
       1  router.local (192.168.1.1)  1.234 ms  1.456 ms  1.789 ms
       2  isp-gateway.net (10.0.0.1)  5.678 ms  5.901 ms  6.123 ms
       3  core-router.net (172.16.0.1)  15.234 ms  15.567 ms  15.890 ms
       4  * * *
       5  google-peer.net (209.85.128.1)  20.123 ms  20.456 ms  20.789 ms
       6  dns.google (8.8.8.8)  25.123 ms  25.456 ms  25.789 ms
      """

      iterations = 1000

      {time, _} =
        :timer.tc(fn ->
          for _ <- 1..iterations do
            Traceroute.parse_output(output)
          end
        end)

      time_ms = time / 1_000
      avg_us = time / iterations

      IO.puts("""

      Traceroute Parse Output Benchmark:
        Iterations: #{iterations}
        Total Time: #{Float.round(time_ms, 2)}ms
        Avg per parse: #{Float.round(avg_us, 2)}us
        Throughput: #{round(iterations / (time_ms / 1_000))} parses/sec
      """)

      assert avg_us < 2000
    end
  end

  # =============================================================================
  # MEMORY BENCHMARKS
  # =============================================================================

  describe "Memory Usage" do
    @tag :benchmark
    test "http_probe memory footprint" do
      # Measure memory before
      :erlang.garbage_collect()
      mem_before = :erlang.memory(:total)

      # Run multiple probes
      for _ <- 1..10 do
        HttpProbe.run("example.com", ports: [80], timeout: 5_000)
      end

      # Measure memory after
      :erlang.garbage_collect()
      mem_after = :erlang.memory(:total)

      mem_diff_kb = (mem_after - mem_before) / 1024

      IO.puts("""

      HttpProbe Memory Benchmark:
        Probes: 10
        Memory Before: #{round(mem_before / 1024)}KB
        Memory After: #{round(mem_after / 1024)}KB
        Difference: #{round(mem_diff_kb)}KB
      """)
    end

    @tag :benchmark
    test "large output parsing memory" do
      # Generate large output
      records =
        for i <- 1..1000 do
          "example#{i}.com.\t\t300\tIN\tA\t192.168.#{div(i, 256)}.#{rem(i, 256)}"
        end

      large_output = """
      ;; ANSWER SECTION:
      #{Enum.join(records, "\n")}

      ;; AUTHORITY SECTION:
      """

      :erlang.garbage_collect()
      mem_before = :erlang.memory(:total)

      {:ok, result} = Dig.parse_output(large_output)

      :erlang.garbage_collect()
      mem_after = :erlang.memory(:total)

      mem_diff_kb = (mem_after - mem_before) / 1024

      IO.puts("""

      Large Output Parsing Memory Benchmark:
        Records: 1000
        Parsed Records: #{length(result.answer)}
        Memory Used: #{round(mem_diff_kb)}KB
      """)
    end
  end

  # =============================================================================
  # TOOL-SPECIFIC BENCHMARKS (when available)
  # =============================================================================

  describe "Nmap Performance (requires nmap)" do
    setup do
      if Nmap.available?() do
        :ok
      else
        {:skip, "nmap not installed"}
      end
    end

    @tag :benchmark
    test "nmap quick scan timing" do
      {time, {:ok, _}} =
        :timer.tc(fn ->
          Nmap.quick_scan("127.0.0.1")
        end)

      time_ms = time / 1_000

      IO.puts("""

      Nmap Quick Scan Benchmark:
        Target: 127.0.0.1
        Time: #{Float.round(time_ms, 2)}ms
      """)
    end
  end

  describe "Dig Performance (requires dig)" do
    setup do
      if Dig.available?() do
        :ok
      else
        {:skip, "dig not installed"}
      end
    end

    @tag :benchmark
    test "dig lookup timing" do
      iterations = 5

      times =
        for _ <- 1..iterations do
          {time, {:ok, _}} =
            :timer.tc(fn ->
              Dig.run("google.com", record_types: [:a], timeout: 10_000)
            end)

          time / 1_000
        end

      avg = Enum.sum(times) / length(times)

      IO.puts("""

      Dig Lookup Benchmark:
        Target: google.com
        Iterations: #{iterations}
        Avg Time: #{Float.round(avg, 2)}ms
      """)
    end
  end
end
