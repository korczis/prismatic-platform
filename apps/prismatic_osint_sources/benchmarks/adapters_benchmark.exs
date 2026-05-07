# OSINT Adapters Benchmark Suite
# ===============================
# Weapon-grade E2E benchmarks with real queries
# NO MOCKS - NO STUBS - PRODUCTION GRADE
#
# Run with: mix run apps/prismatic_osint_sources/benchmarks/adapters_benchmark.exs
# Or: cd apps/prismatic_osint_sources && mix run benchmarks/adapters_benchmark.exs

alias PrismaticOsintSources.Adapters.Global.{
  BGPView,
  BuiltWith,
  CrtSh,
  DNSDumpster,
  DomainBigData,
  IPinfo,
  RIPEStat,
  Robtex,
  ThreatCrowd,
  ViewDNS,
  Whoisology
}

# ============================================================================
# Test Data - Real World Queries
# ============================================================================

real_domains = [
  "google.com",
  "cloudflare.com",
  "github.com"
]

real_ips = [
  "8.8.8.8",
  "1.1.1.1",
  "208.67.222.222"
]

real_asns = [
  "AS15169",
  "AS13335"
]

# ============================================================================
# Initialize Adapters (No Auth Required)
# ============================================================================

IO.puts("\n🚀 Initializing OSINT Adapters for Benchmarking...")

{:ok, bgpview_state} = BGPView.init([])
{:ok, threatcrowd_state} = ThreatCrowd.init([])
{:ok, crtsh_state} = CrtSh.init([])
{:ok, robtex_state} = Robtex.init([])
{:ok, dnsdumpster_state} = DNSDumpster.init([])
{:ok, ripestat_state} = RIPEStat.init([])

# Optional auth-based adapters (skip if no key)
ipinfo_state =
  case IPinfo.init([]) do
    {:ok, state} -> state
    _ -> nil
  end

IO.puts("✅ Adapters initialized successfully\n")

# ============================================================================
# Benchmark: IP Lookup Adapters
# ============================================================================

IO.puts("📊 Running IP Lookup Benchmarks...")

ip_benchmarks =
  %{
    "BGPView IP Lookup" => fn ->
      BGPView.run(Enum.random(real_ips), bgpview_state)
    end,
    "ThreatCrowd IP Lookup" => fn ->
      ThreatCrowd.run(Enum.random(real_ips), threatcrowd_state)
    end,
    "Robtex IP Lookup" => fn ->
      Robtex.run(Enum.random(real_ips), robtex_state)
    end,
    "RIPEStat IP Lookup" => fn ->
      RIPEStat.run(Enum.random(real_ips), ripestat_state)
    end
  }

ip_benchmarks =
  if ipinfo_state do
    Map.put(ip_benchmarks, "IPinfo IP Lookup", fn ->
      IPinfo.run(Enum.random(real_ips), ipinfo_state)
    end)
  else
    ip_benchmarks
  end

Benchee.run(
  ip_benchmarks,
  time: 30,
  warmup: 5,
  parallel: 1,
  memory_time: 2,
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: false
  ],
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ],
  before_each: fn _ ->
    # Rate limit compliance - wait between requests
    Process.sleep(1500)
  end
)

# ============================================================================
# Benchmark: Domain Lookup Adapters
# ============================================================================

IO.puts("\n📊 Running Domain Lookup Benchmarks...")

Benchee.run(
  %{
    "CrtSh Certificate Search" => fn ->
      CrtSh.run(Enum.random(real_domains), crtsh_state)
    end,
    "ThreatCrowd Domain Lookup" => fn ->
      ThreatCrowd.run(Enum.random(real_domains), threatcrowd_state)
    end,
    "DNSDumpster Domain Lookup" => fn ->
      DNSDumpster.run(Enum.random(real_domains), dnsdumpster_state)
    end
  },
  time: 30,
  warmup: 5,
  parallel: 1,
  memory_time: 2,
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: false
  ],
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ],
  before_each: fn _ ->
    Process.sleep(2000)
  end
)

# ============================================================================
# Benchmark: ASN Lookup Adapters
# ============================================================================

IO.puts("\n📊 Running ASN Lookup Benchmarks...")

Benchee.run(
  %{
    "BGPView ASN Lookup" => fn ->
      BGPView.run(Enum.random(real_asns), bgpview_state)
    end,
    "RIPEStat ASN Lookup" => fn ->
      RIPEStat.run(Enum.random(real_asns), ripestat_state)
    end
  },
  time: 20,
  warmup: 5,
  parallel: 1,
  memory_time: 2,
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: false
  ],
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ],
  before_each: fn _ ->
    Process.sleep(1500)
  end
)

# ============================================================================
# Benchmark: Initialization Performance
# ============================================================================

IO.puts("\n📊 Running Adapter Initialization Benchmarks...")

Benchee.run(
  %{
    "BGPView.init" => fn -> BGPView.init([]) end,
    "ThreatCrowd.init" => fn -> ThreatCrowd.init([]) end,
    "CrtSh.init" => fn -> CrtSh.init([]) end,
    "Robtex.init" => fn -> Robtex.init([]) end,
    "DNSDumpster.init" => fn -> DNSDumpster.init([]) end,
    "RIPEStat.init" => fn -> RIPEStat.init([]) end
  },
  time: 5,
  warmup: 2,
  parallel: 1,
  memory_time: 2,
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: false
  ],
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ============================================================================
# Benchmark: Concurrent Execution
# ============================================================================

IO.puts("\n📊 Running Concurrent Execution Benchmarks...")

Benchee.run(
  %{
    "Sequential 3 IP lookups" => fn ->
      for ip <- Enum.take(real_ips, 3) do
        BGPView.run(ip, bgpview_state)
        Process.sleep(500)
      end
    end,
    "Parallel 3 IP lookups" => fn ->
      tasks =
        for ip <- Enum.take(real_ips, 3) do
          Task.async(fn ->
            Process.sleep(500)
            BGPView.run(ip, bgpview_state)
          end)
        end

      Task.await_many(tasks, 30_000)
    end
  },
  time: 20,
  warmup: 3,
  parallel: 1,
  memory_time: 2,
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: false
  ],
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ============================================================================
# Benchmark: Finding Generation Performance
# ============================================================================

IO.puts("\n📊 Running Finding Generation Benchmarks...")

# Pre-fetch some data to benchmark finding generation
IO.puts("   Fetching sample data...")

{:ok, bgpview_sample} =
  try do
    BGPView.run("8.8.8.8", bgpview_state)
  rescue
    _ -> {:ok, []}
  end

{:ok, crtsh_sample} =
  try do
    Process.sleep(2000)
    CrtSh.run("google.com", crtsh_state)
  rescue
    _ -> {:ok, []}
  end

IO.puts("   Sample data fetched.")

Benchee.run(
  %{
    "BGPView finding count" => fn ->
      length(bgpview_sample)
    end,
    "CrtSh finding count" => fn ->
      length(crtsh_sample)
    end,
    "BGPView metadata extraction" => fn ->
      Enum.map(bgpview_sample, & &1.metadata)
    end,
    "CrtSh metadata extraction" => fn ->
      Enum.map(crtsh_sample, & &1.metadata)
    end
  },
  time: 5,
  warmup: 2,
  parallel: 1,
  memory_time: 2,
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: false
  ],
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ============================================================================
# Summary Report
# ============================================================================

IO.puts("""

================================================================================
                     OSINT ADAPTERS BENCHMARK COMPLETE
================================================================================

📋 Adapters Tested:
   - BGPView (IP, ASN)
   - ThreatCrowd (IP, Domain)
   - CrtSh (Domain/Certificate)
   - Robtex (IP)
   - DNSDumpster (Domain)
   - RIPEStat (IP, ASN)
   #{if ipinfo_state, do: "- IPinfo (IP)", else: ""}

📊 Test Data:
   - Domains: #{inspect(real_domains)}
   - IPs: #{inspect(real_ips)}
   - ASNs: #{inspect(real_asns)}

🔒 Rate Limiting:
   - 1.5-2s delay between requests enforced
   - Real API calls, no mocks

📈 Performance Metrics Collected:
   - Latency (mean, median, std dev)
   - Memory usage
   - Concurrent execution patterns

================================================================================
""")
