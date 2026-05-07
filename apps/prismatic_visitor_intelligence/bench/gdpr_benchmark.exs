# GDPR Services Benchmark
#
# Run with: mix run bench/gdpr_benchmark.exs
#
# Benchmarks critical GDPR operations for performance validation:
# - Consent management (store/retrieve/revoke)
# - Suppression list operations
# - Data export generation
# - ETS cache operations

# Ensure ETS tables exist
defmodule BenchHelper do
  @tables [
    {:visitor_consent, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    {:visitor_suppression_list, [:set, :public, :named_table, read_concurrency: true]},
    {:visitor_sessions, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    {:visitor_enrichment_cache, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    {:visitor_company_profiles, [:set, :public, :named_table, read_concurrency: true]}
  ]

  def init_tables do
    Enum.each(@tables, fn {table_name, opts} ->
      unless table_exists?(table_name) do
        :ets.new(table_name, opts)
      end
    end)
  end

  defp table_exists?(table_name) do
    case :ets.whereis(table_name) do
      :undefined -> false
      _ -> true
    end
  end
end

BenchHelper.init_tables()

alias PrismaticVisitorIntelligence.Cache
alias PrismaticVisitorIntelligence.Compliance.ConsentManager
alias PrismaticVisitorIntelligence.GDPR.{DataExportService, SuppressionList}

IO.puts("\n🔬 GDPR Services Benchmark Suite")
IO.puts("================================\n")

# Setup test data
test_fingerprints = Enum.map(1..1000, fn i -> "bench_visitor_#{i}" end)

# Pre-populate some consent records
Enum.each(Enum.take(test_fingerprints, 100), fn fingerprint ->
  ConsentManager.record_consent(%{
    fingerprint: fingerprint,
    categories: ["essential", "analytics"],
    created_at: DateTime.utc_now(),
    version: "1.0"
  })
end)

# === Benchmark 1: Consent Operations ===
IO.puts("\n📋 Benchmark 1: Consent Management Operations\n")

Benchee.run(
  %{
    "ConsentManager.record_consent/1" => fn ->
      fingerprint = "bench_#{:rand.uniform(1_000_000)}"
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential", "analytics"],
        created_at: DateTime.utc_now(),
        version: "1.0"
      })
    end,
    "ConsentManager.get_consent/1 (existing)" => fn ->
      fingerprint = Enum.random(Enum.take(test_fingerprints, 100))
      ConsentManager.get_consent(fingerprint)
    end,
    "ConsentManager.get_consent/1 (missing)" => fn ->
      ConsentManager.get_consent("nonexistent_#{:rand.uniform(1_000_000)}")
    end,
    "ConsentManager.has_consent?/1" => fn ->
      fingerprint = Enum.random(test_fingerprints)
      ConsentManager.has_consent?(fingerprint)
    end,
    "ConsentManager.revoke_consent/1" => fn ->
      fingerprint = "revoke_#{:rand.uniform(1_000_000)}"
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential"],
        created_at: DateTime.utc_now(),
        version: "1.0"
      })
      ConsentManager.revoke_consent(fingerprint)
    end
  },
  time: 3,
  warmup: 1,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console
  ]
)

# === Benchmark 2: Suppression List Operations ===
IO.puts("\n🚫 Benchmark 2: Suppression List Operations\n")

Benchee.run(
  %{
    "SuppressionList.add/1" => fn ->
      fingerprint = "suppress_#{:rand.uniform(1_000_000)}"
      SuppressionList.add(fingerprint)
    end,
    "SuppressionList.suppressed?/1 (true)" => fn ->
      fingerprint = "known_suppressed_#{:rand.uniform(100)}"
      SuppressionList.add(fingerprint)
      SuppressionList.suppressed?(fingerprint)
    end,
    "SuppressionList.suppressed?/1 (false)" => fn ->
      SuppressionList.suppressed?("not_suppressed_#{:rand.uniform(1_000_000)}")
    end,
    "SuppressionList.remove/1" => fn ->
      fingerprint = "remove_#{:rand.uniform(1_000_000)}"
      SuppressionList.add(fingerprint)
      SuppressionList.remove(fingerprint)
    end
  },
  time: 3,
  warmup: 1,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console
  ]
)

# === Benchmark 3: ETS Cache Operations ===
IO.puts("\n💾 Benchmark 3: ETS Cache Operations\n")

# Pre-populate cache
Enum.each(1..500, fn i ->
  Cache.put(:visitor_sessions, "cache_test_#{i}", %{
    visitor_id: "v_#{i}",
    session_id: "s_#{i}",
    page_views: i,
    last_seen: DateTime.utc_now()
  })
end)

Benchee.run(
  %{
    "Cache.put/4 (small payload)" => fn ->
      key = "bench_#{:rand.uniform(1_000_000)}"
      Cache.put(:visitor_sessions, key, %{visitor_id: key, timestamp: DateTime.utc_now()})
    end,
    "Cache.put/4 (large payload)" => fn ->
      key = "bench_large_#{:rand.uniform(1_000_000)}"
      Cache.put(:visitor_sessions, key, %{
        visitor_id: key,
        events: Enum.map(1..100, fn i -> %{type: "pageview", page: "/page_#{i}"} end),
        metadata: %{
          user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64)",
          ip: "192.168.1.1",
          referrer: "https://google.com/search?q=test",
          tags: Enum.map(1..20, fn i -> "tag_#{i}" end)
        }
      })
    end,
    "Cache.get/2 (hit)" => fn ->
      key = "cache_test_#{:rand.uniform(500)}"
      Cache.get(:visitor_sessions, key)
    end,
    "Cache.get/2 (miss)" => fn ->
      Cache.get(:visitor_sessions, "nonexistent_#{:rand.uniform(1_000_000)}")
    end,
    "Cache.delete/2" => fn ->
      key = "delete_#{:rand.uniform(1_000_000)}"
      Cache.put(:visitor_sessions, key, %{test: true})
      Cache.delete(:visitor_sessions, key)
    end
  },
  time: 3,
  warmup: 1,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console
  ]
)

# === Benchmark 4: Data Export Operations ===
IO.puts("\n📤 Benchmark 4: Data Export Operations\n")

# Setup export test data
export_fingerprint = "export_bench_visitor"
ConsentManager.record_consent(%{
  fingerprint: export_fingerprint,
  categories: ["essential", "analytics", "enrichment"],
  created_at: DateTime.utc_now(),
  version: "1.0"
})
Cache.put(:visitor_sessions, export_fingerprint, %{
  visitor_id: export_fingerprint,
  session_id: "export_session",
  page_views: 50,
  events: Enum.map(1..50, fn i -> %{type: "pageview", page: "/page_#{i}"} end)
})

Benchee.run(
  %{
    "DataExportService.export_visitor_data/2 (JSON)" => fn ->
      DataExportService.export_visitor_data(export_fingerprint, :json)
    end,
    "DataExportService.export_visitor_data/2 (CSV)" => fn ->
      DataExportService.export_visitor_data(export_fingerprint, :csv)
    end,
    "DataExportService.export_visitor_data/2 (no data)" => fn ->
      DataExportService.export_visitor_data("nonexistent_#{:rand.uniform(1_000_000)}", :json)
    end
  },
  time: 3,
  warmup: 1,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console
  ]
)

# === Benchmark 5: Full GDPR Lifecycle ===
IO.puts("\n🔄 Benchmark 5: Full GDPR Lifecycle (Create → Export → Delete)\n")

Benchee.run(
  %{
    "Full lifecycle: consent → export → delete" => fn ->
      fingerprint = "lifecycle_#{:rand.uniform(1_000_000)}"

      # 1. Record consent (Art. 7)
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential", "analytics"],
        created_at: DateTime.utc_now(),
        version: "1.0"
      })

      # 2. Store session data
      Cache.put(:visitor_sessions, fingerprint, %{
        visitor_id: fingerprint,
        session_id: "sess_#{fingerprint}",
        page_views: 5
      })

      # 3. Export data (Art. 15/20)
      DataExportService.export_visitor_data(fingerprint, :json)

      # 4. Delete data (Art. 17)
      ConsentManager.revoke_consent(fingerprint)
      Cache.delete(:visitor_sessions, fingerprint)
      SuppressionList.add(fingerprint)
    end
  },
  time: 5,
  warmup: 2,
  memory_time: 2,
  formatters: [
    Benchee.Formatters.Console
  ]
)

# Cleanup
IO.puts("\n🧹 Cleaning up benchmark data...")
Enum.each(test_fingerprints, fn fp ->
  ConsentManager.revoke_consent(fp)
  Cache.delete(:visitor_sessions, fp)
end)

ConsentManager.revoke_consent(export_fingerprint)
Cache.delete(:visitor_sessions, export_fingerprint)

IO.puts("✅ Benchmark complete!\n")
