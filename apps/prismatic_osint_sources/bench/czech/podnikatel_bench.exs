# Benchee benchmarks for Podnikatel.cz adapter
#
# Run with: mix run apps/prismatic_osint_sources/bench/czech/podnikatel_bench.exs
# Or with: MIX_ENV=dev mix bench.osint podnikatel

alias PrismaticOsintSources.Adapters.Czech.Podnikatel

# Known valid ICOs for benchmarking
valid_icos = [
  # ČEZ
  "27082440",
  # Komerční banka
  "45274649",
  # Seznam.cz
  "64949681",
  # Avast
  "26168685",
  # T-Mobile
  "25788001",
  # O2
  "28195604",
  # Škoda Auto
  "27074358"
]

# Known invalid ICOs
invalid_icos = [
  "12345678",
  "00000000",
  "99999999"
]

IO.puts("""
╔═══════════════════════════════════════════════════════════════════════════════╗
║         🔬 PODNIKATEL.CZ ADAPTER BENCHMARK SUITE                              ║
╠═══════════════════════════════════════════════════════════════════════════════╣
║  Testing: ICO validation, metadata, caching, search operations                ║
║  Framework: Benchee with memory profiling                                     ║
╚═══════════════════════════════════════════════════════════════════════════════╝
""")

# Ensure cache table exists
Podnikatel.ensure_cache_table()

# Benchmark 1: ICO Validation Performance
IO.puts("\n📊 Benchmark 1: ICO Validation Performance\n")

Benchee.run(
  %{
    "valid_ico?/1 - valid ICO" => fn ->
      Enum.each(valid_icos, &Podnikatel.valid_ico?/1)
    end,
    "valid_ico?/1 - invalid ICO" => fn ->
      Enum.each(invalid_icos, &Podnikatel.valid_ico?/1)
    end,
    "valid_ico?/1 - single valid" => fn ->
      Podnikatel.valid_ico?("27082440")
    end,
    "valid_ico?/1 - non-string" => fn ->
      Podnikatel.valid_ico?(12_345_678)
    end
  },
  time: 5,
  memory_time: 2,
  warmup: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# Benchmark 2: Metadata Performance
IO.puts("\n📊 Benchmark 2: Metadata Retrieval Performance\n")

Benchee.run(
  %{
    "metadata/0" => fn ->
      Podnikatel.metadata()
    end,
    "rate_limit_info/0" => fn ->
      Podnikatel.rate_limit_info()
    end
  },
  time: 3,
  memory_time: 2,
  warmup: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# Benchmark 3: Cache Operations
IO.puts("\n📊 Benchmark 3: ETS Cache Operations\n")

# Pre-populate cache for read tests
:ets.insert(:podnikatel_cache, {"test_key", %{data: "test"}, DateTime.utc_now()})

Benchee.run(
  %{
    "ensure_cache_table/0" => fn ->
      Podnikatel.ensure_cache_table()
    end,
    "ETS lookup (hit)" => fn ->
      :ets.lookup(:podnikatel_cache, "test_key")
    end,
    "ETS lookup (miss)" => fn ->
      :ets.lookup(:podnikatel_cache, "nonexistent_key")
    end,
    "ETS insert" => fn ->
      key = "bench_#{System.unique_integer([:positive])}"
      :ets.insert(:podnikatel_cache, {key, %{data: "test"}, DateTime.utc_now()})
    end
  },
  time: 3,
  memory_time: 2,
  warmup: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# Benchmark 4: Query Normalization (internal function pattern)
IO.puts("\n📊 Benchmark 4: Query Processing Patterns\n")

Benchee.run(
  %{
    "String.trim + Regex" => fn ->
      query = "  Test Company  "
      trimmed = String.trim(query)
      String.match?(trimmed, ~r/[^\d\s]/)
    end,
    "ICO detection (8 digits)" => fn ->
      query = "27082440"
      String.match?(query, ~r/^\d{8}$/)
    end,
    "Combined query analysis" => fn ->
      query = "Test Company Praha"
      trimmed = String.trim(query)

      cond do
        String.match?(trimmed, ~r/^\d{8}$/) && Podnikatel.valid_ico?(trimmed) -> :ico
        String.match?(trimmed, ~r/[^\d\s]/) -> :name
        true -> :search_term
      end
    end
  },
  time: 3,
  memory_time: 2,
  warmup: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# Optional: Network benchmarks (only if explicitly enabled)
if System.get_env("BENCH_NETWORK") == "true" do
  IO.puts("\n📊 Benchmark 5: Network Operations (ENABLED)\n")
  IO.puts("⚠️  Warning: This will make real HTTP requests\n")

  Benchee.run(
    %{
      "health_check/0" => fn ->
        Podnikatel.health_check()
      end,
      "search/2 - short query" => fn ->
        Podnikatel.search("ČEZ", limit: 3)
      end,
      "get_details/2 - cached" => fn ->
        # Should hit cache after first call
        Podnikatel.get_details("27082440")
      end
    },
    time: 10,
    warmup: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ]
  )
else
  IO.puts("\n⏭️  Skipping network benchmarks (set BENCH_NETWORK=true to enable)\n")
end

IO.puts("""

╔═══════════════════════════════════════════════════════════════════════════════╗
║         ✅ BENCHMARK COMPLETE                                                 ║
╠═══════════════════════════════════════════════════════════════════════════════╣
║  Results above show:                                                          ║
║  • IPS (iterations per second) - higher is better                             ║
║  • Average time per operation                                                 ║
║  • Memory usage per operation                                                 ║
║  • Standard deviation (consistency)                                           ║
║                                                                               ║
║  For network benchmarks: BENCH_NETWORK=true mix run <this_file>               ║
╚═══════════════════════════════════════════════════════════════════════════════╝
""")
