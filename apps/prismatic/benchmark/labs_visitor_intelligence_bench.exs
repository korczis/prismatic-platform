# Labs Visitor Intelligence Benchmarks
#
# Run with: mix run benchmark/labs_visitor_intelligence_bench.exs
#
# These benchmarks measure the performance of visitor intelligence functions
# to ensure they meet real-time requirements.

alias Prismatic.Labs

# Sample IP addresses for testing
sample_ips = [
  "192.168.1.1",
  "10.0.0.1",
  "8.8.8.8",
  "1.1.1.1",
  "203.0.113.42",
  "185.0.0.1",
  "104.16.0.1",
  "172.16.0.1"
]

# Setup test data
IO.puts("\n=== Labs Visitor Intelligence Benchmarks ===\n")
IO.puts("Benchmarking key performance metrics for real-time visitor tracking\n")

Benchee.run(
  %{
    "visitor_intelligence_stats" => fn ->
      Labs.visitor_intelligence_stats()
    end,

    "visitor_intelligence_lookup_private_ip" => fn ->
      Labs.visitor_intelligence_lookup("192.168.1.1")
    end,

    "visitor_intelligence_lookup_public_ip" => fn ->
      Labs.visitor_intelligence_lookup("8.8.8.8")
    end,

    "visitor_intelligence_lookup_random" => fn ->
      ip = Enum.random(sample_ips)
      Labs.visitor_intelligence_lookup(ip)
    end,

    "ip_validation_valid" => fn ->
      :inet.parse_address(~c"192.168.1.1")
    end,

    "ip_validation_invalid" => fn ->
      :inet.parse_address(~c"not-an-ip")
    end,

    "batch_lookup_10_ips" => fn ->
      Enum.map(sample_ips |> Enum.take(8), &Labs.visitor_intelligence_lookup/1)
    end
  },
  time: 5,
  memory_time: 2,
  warmup: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true},
    {Benchee.Formatters.HTML, file: "benchmark/output/labs_visitor_intelligence.html"}
  ],
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: true
  ]
)

IO.puts("\n=== Performance Targets ===")
IO.puts("Target: stats query < 10ms (99th percentile)")
IO.puts("Target: IP lookup < 5ms (99th percentile)")
IO.puts("Target: batch lookup (10 IPs) < 50ms")
IO.puts("\nBenchmark complete. HTML report saved to benchmark/output/labs_visitor_intelligence.html")
