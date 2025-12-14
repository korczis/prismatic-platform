# Benchee benchmarks for Visitor Intelligence
#
# Run with:
#   mix run bench/visitor_intelligence_bench.exs
#
# Or specific benchmark:
#   mix run bench/visitor_intelligence_bench.exs --only scoring

defmodule VisitorIntelligenceBench do
  @moduledoc """
  Performance benchmarks for Visitor Intelligence components.

  Measures:
  - Event processing throughput
  - Scoring calculation speed
  - Enrichment latency
  - Cache performance
  - Pipeline throughput
  """

  alias PrismaticVisitorIntelligence.Scoring.{EngagementScorer, IntentAnalyzer}
  alias PrismaticVisitorIntelligence.Pipeline.{BroadwayPipeline, GenStageCoordinator}
  alias PrismaticVisitorIntelligence.Compliance.DecisionEngine
  alias PrismaticVisitorIntelligence.Context
  alias PrismaticVisitorIntelligence.Cache

  def run(opts \\ []) do
    only = Keyword.get(opts, :only)

    benchmarks = [
      {"scoring", &run_scoring_benchmarks/0},
      {"compliance", &run_compliance_benchmarks/0},
      {"context", &run_context_benchmarks/0},
      {"pipeline", &run_pipeline_benchmarks/0},
      {"cache", &run_cache_benchmarks/0}
    ]

    benchmarks = if only do
      Enum.filter(benchmarks, fn {name, _} -> name == only end)
    else
      benchmarks
    end

    IO.puts("\n🚀 Visitor Intelligence Performance Benchmarks\n")
    IO.puts("=" |> String.duplicate(60))

    Enum.each(benchmarks, fn {name, func} ->
      IO.puts("\n📊 Running #{name} benchmarks...\n")
      func.()
    end)
  end

  # Helper functions for generating test data
  def build_event(attrs \\ %{}) do
    Map.merge(
      %{
        event_id: "evt_" <> random_string(16),
        type: "pageview",
        ip_address: random_ip(),
        user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
        page_url: "/pricing",
        referrer: "https://google.com",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        session_id: "sess_" <> random_string(12),
        visitor_fingerprint: "fp_" <> random_string(16),
        headers: %{},
        page_views: 5,
        time_on_site_seconds: 300,
        scroll_depth_percent: 75,
        is_returning: true,
        visit_count: 3,
        pages_visited: ["/home", "/features", "/pricing"]
      },
      attrs
    )
  end

  def build_events(count) do
    Enum.map(1..count, fn i ->
      build_event(%{
        session_id: "sess_batch_#{i}",
        page_url: "/page-#{rem(i, 10)}"
      })
    end)
  end

  defp random_string(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.encode16(case: :lower)
    |> binary_part(0, length)
  end

  defp random_ip do
    Enum.map(1..4, fn _ -> :rand.uniform(255) end)
    |> Enum.join(".")
  end

  # Scoring Benchmarks
  def run_scoring_benchmarks do
    minimal_event = %{page_views: 1}

    simple_event = %{
      page_views: 3,
      time_on_site_seconds: 120
    }

    full_event = build_event()

    high_intent_event = %{
      page_url: "/signup",
      pages_visited: ["/pricing", "/demo", "/contact", "/trial"],
      visit_count: 5,
      page_views: 15,
      time_on_site_seconds: 600
    }

    Benchee.run(
      %{
        "EngagementScorer.calculate - minimal" => fn -> EngagementScorer.calculate(minimal_event) end,
        "EngagementScorer.calculate - simple" => fn -> EngagementScorer.calculate(simple_event) end,
        "EngagementScorer.calculate - full" => fn -> EngagementScorer.calculate(full_event) end,
        "IntentAnalyzer.calculate - minimal" => fn -> IntentAnalyzer.calculate(minimal_event) end,
        "IntentAnalyzer.calculate - high_intent" => fn -> IntentAnalyzer.calculate(high_intent_event) end,
        "IntentAnalyzer.classify_intent" => fn -> IntentAnalyzer.classify_intent(0.75) end,
        "IntentAnalyzer.recommended_actions" => fn -> IntentAnalyzer.recommended_actions(0.75) end
      },
      warmup: 2,
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # Compliance Benchmarks
  def run_compliance_benchmarks do
    standard_event = %{
      ip_address: "203.0.113.42",
      headers: %{}
    }

    dnt_event = %{
      ip_address: "203.0.113.42",
      headers: %{"dnt" => "1"}
    }

    gdpr_event = %{
      ip_address: "185.1.2.3",
      country_code: "DE",
      headers: %{}
    }

    ccpa_event = %{
      ip_address: "203.0.113.42",
      country_code: "US-CA",
      headers: %{}
    }

    Benchee.run(
      %{
        "DecisionEngine.check_consent - standard" => fn -> DecisionEngine.check_consent(standard_event) end,
        "DecisionEngine.check_consent - DNT" => fn -> DecisionEngine.check_consent(dnt_event) end,
        "DecisionEngine.evaluate_consent - GDPR" => fn -> DecisionEngine.evaluate_consent(gdpr_event) end,
        "DecisionEngine.evaluate_consent - CCPA" => fn -> DecisionEngine.evaluate_consent(ccpa_event) end,
        "DecisionEngine.processing_allowed? - essential" => fn -> DecisionEngine.processing_allowed?(standard_event, :essential) end,
        "DecisionEngine.processing_allowed? - marketing" => fn -> DecisionEngine.processing_allowed?(dnt_event, :marketing) end,
        "DecisionEngine.required_consent_for_region - DE" => fn -> DecisionEngine.required_consent_for_region("DE") end
      },
      warmup: 2,
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # Context Benchmarks
  def run_context_benchmarks do
    # Setup test tables
    ensure_tables_exist()

    Benchee.run(
      %{
        "Context.get_or_create_session - new" => fn ->
          Context.get_or_create_session(%{
            session_id: "sess_bench_#{:rand.uniform(1_000_000)}",
            ip_address: random_ip()
          })
        end,
        "Context.list_active_sessions - 10" => fn -> Context.list_active_sessions(limit: 10) end,
        "Context.list_active_sessions - 100" => fn -> Context.list_active_sessions(limit: 100) end,
        "Context.get_realtime_analytics" => fn -> Context.get_realtime_analytics() end,
        "Context.search_visitors" => fn -> Context.search_visitors("pricing", limit: 10) end
      },
      warmup: 2,
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # Pipeline Benchmarks
  def run_pipeline_benchmarks do
    single_event = build_event()
    batch_10 = build_events(10)
    batch_100 = build_events(100)
    batch_1000 = build_events(1000)

    Benchee.run(
      %{
        "BroadwayPipeline.push_event - single" => fn -> BroadwayPipeline.push_event(single_event) end,
        "BroadwayPipeline.push_events - batch 10" => fn -> BroadwayPipeline.push_events(batch_10) end,
        "BroadwayPipeline.push_events - batch 100" => fn -> BroadwayPipeline.push_events(batch_100) end,
        "BroadwayPipeline.push_events - batch 1000" => fn -> BroadwayPipeline.push_events(batch_1000) end,
        "GenStageCoordinator.enrich_single" => fn ->
          GenStageCoordinator.enrich_single(%{ip_address: random_ip()})
        end,
        "GenStageCoordinator.enrich_batch - 10" => fn ->
          events = Enum.map(1..10, fn i -> %{ip_address: random_ip(), session_id: "sess_#{i}"} end)
          GenStageCoordinator.enrich_batch(events)
        end
      },
      warmup: 2,
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # Cache Benchmarks
  def run_cache_benchmarks do
    ensure_tables_exist()

    # Pre-populate some cache entries
    for i <- 1..100 do
      Cache.put(:visitor_sessions, "bench_key_#{i}", %{id: i, data: random_string(100)}, ttl: 60_000)
    end

    Benchee.run(
      %{
        "Cache.put - new key" => fn ->
          Cache.put(:visitor_sessions, "new_key_#{:rand.uniform(1_000_000)}", %{data: "test"}, ttl: 60_000)
        end,
        "Cache.get - existing key" => fn -> Cache.get(:visitor_sessions, "bench_key_50") end,
        "Cache.get - missing key" => fn -> Cache.get(:visitor_sessions, "missing_key") end,
        "Cache.get_or_compute - hit" => fn ->
          Cache.get_or_compute(:visitor_sessions, "bench_key_50", fn -> %{computed: true} end)
        end,
        "Cache.get_or_compute - miss" => fn ->
          Cache.get_or_compute(:visitor_sessions, "new_compute_#{:rand.uniform(1_000_000)}", fn -> %{computed: true} end)
        end,
        "Cache.delete" => fn ->
          key = "delete_key_#{:rand.uniform(1_000_000)}"
          Cache.put(:visitor_sessions, key, %{}, ttl: 60_000)
          Cache.delete(:visitor_sessions, key)
        end
      },
      warmup: 2,
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  defp ensure_tables_exist do
    tables = [
      :visitor_sessions,
      :visitor_company_profiles,
      :visitor_enrichment_cache,
      :visitor_rate_limits
    ]

    Enum.each(tables, fn table ->
      if :ets.whereis(table) == :undefined do
        :ets.new(table, [:set, :public, :named_table])
      end
    end)
  end
end

# Parse command line args
args = System.argv()

only = case Enum.find_index(args, &(&1 == "--only")) do
  nil -> nil
  idx -> Enum.at(args, idx + 1)
end

# Run benchmarks
VisitorIntelligenceBench.run(only: only)
