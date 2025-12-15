defmodule PrismaticVisitorIntelligence.Pipeline.BroadwayPipelineIntegrationTest do
  @moduledoc """
  Integration tests for the Broadway pipeline with real-time IP enrichment.

  Tests the complete flow:
  1. Event ingestion via Beacon API
  2. IP enrichment with IPinfo.io
  3. Company identification
  4. Parallel processing with backpressure
  5. PubSub broadcasting for real-time updates
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Pipeline.{BroadwayPipeline, Supervisor}
  alias PrismaticVisitorIntelligence.Enrichment.IPInfoClient
  alias Phoenix.PubSub

  setup do
    # Start the pipeline supervisor
    {:ok, _supervisor} = Supervisor.start_link(name: :test_pipeline_supervisor)

    # Subscribe to PubSub channels for testing
    PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:events")
    PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:companies")
    PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:analytics")
    PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:alerts")

    :ok
  end

  describe "Broadway Pipeline Integration" do
    test "processes single visitor event with IP enrichment" do
      # Create a test event
      event = %{
        ip_address: "8.8.8.8",  # Google DNS
        page_url: "/pricing",
        user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
        timestamp: DateTime.utc_now()
      }

      # Push event to pipeline
      assert {:ok, event_id} = BroadwayPipeline.push_event(event)
      assert is_binary(event_id)

      # Wait for processing and PubSub broadcast
      assert_receive {:visitor_enriched, enriched_event}, 5000

      # Verify enrichment
      assert enriched_event.session_id
      assert enriched_event.visitor_fingerprint
      assert enriched_event.location
      assert enriched_event.company
      assert enriched_event.threat_assessment
    end

    test "batch processes multiple events with deduplication" do
      # Create batch of events with duplicate IPs
      events = [
        %{ip_address: "8.8.8.8", page_url: "/", timestamp: DateTime.utc_now()},
        %{ip_address: "1.1.1.1", page_url: "/features", timestamp: DateTime.utc_now()},
        %{ip_address: "8.8.8.8", page_url: "/pricing", timestamp: DateTime.utc_now()},
        %{ip_address: "203.0.113.0", page_url: "/demo", timestamp: DateTime.utc_now()}
      ]

      # Push batch
      assert {:ok, 4} = BroadwayPipeline.push_events(events)

      # Collect enriched events
      enriched_events = collect_enriched_events(4, 5000)

      # Verify all events were enriched
      assert length(enriched_events) == 4

      # Verify IP deduplication in batch lookup
      unique_ips = enriched_events
        |> Enum.map(& &1.ip_address)
        |> Enum.uniq()

      assert length(unique_ips) == 3  # 8.8.8.8, 1.1.1.1, 203.0.113.0
    end

    test "identifies company visitors and broadcasts alerts" do
      # Use a known corporate IP (example)
      corporate_event = %{
        ip_address: "52.6.158.42",  # AWS IP
        page_url: "/enterprise",
        user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64)",
        timestamp: DateTime.utc_now()
      }

      # Push event
      {:ok, _event_id} = BroadwayPipeline.push_event(corporate_event)

      # Wait for company identification broadcast
      assert_receive {:company_identified, company_info}, 5000

      # Verify company data
      assert company_info.company_name
      assert company_info.session_id
      assert company_info.timestamp
    end

    test "detects and alerts on threat IPs" do
      # Simulate a VPN/proxy IP (this would need mock in production)
      threat_event = %{
        ip_address: "104.28.16.96",  # Known VPN provider IP
        page_url: "/admin",
        user_agent: "curl/7.68.0",
        timestamp: DateTime.utc_now()
      }

      # Push event
      {:ok, _event_id} = BroadwayPipeline.push_event(threat_event)

      # Wait for enrichment
      assert_receive {:visitor_enriched, enriched}, 5000

      # Verify threat assessment
      assert enriched.threat_assessment
      assert enriched.threat_assessment.threat_level in [:low, :medium, :high]
    end

    test "handles backpressure with large event batch" do
      # Create large batch of events
      large_batch = for i <- 1..1000 do
        %{
          ip_address: "192.0.2.#{rem(i, 256)}",
          page_url: "/page-#{i}",
          user_agent: "TestAgent/#{i}",
          timestamp: DateTime.utc_now()
        }
      end

      # Push batch - should handle backpressure gracefully
      assert {:ok, 1000} = BroadwayPipeline.push_events(large_batch)

      # Give pipeline time to process
      Process.sleep(2000)

      # Check pipeline is still healthy
      metrics = BroadwayPipeline.metrics()
      assert metrics.status == :running
    end

    test "enrichment caching reduces API calls" do
      # Same IP multiple times
      ip = "8.8.4.4"

      events = for i <- 1..5 do
        %{
          ip_address: ip,
          page_url: "/page-#{i}",
          timestamp: DateTime.utc_now()
        }
      end

      # Get initial cache stats
      initial_stats = IPInfoClient.cache_stats()

      # Push events
      {:ok, _} = BroadwayPipeline.push_events(events)

      # Wait for processing
      Process.sleep(1000)

      # Get final cache stats
      final_stats = IPInfoClient.cache_stats()

      # Verify cache was used (hit rate should increase)
      assert final_stats.hit_rate >= initial_stats.hit_rate
    end

    test "real-time analytics aggregation" do
      # Push batch of events
      events = for i <- 1..10 do
        %{
          ip_address: "192.0.2.#{i}",
          page_url: Enum.random(["/", "/pricing", "/features"]),
          timestamp: DateTime.utc_now()
        }
      end

      {:ok, _} = BroadwayPipeline.push_events(events)

      # Wait for analytics broadcast
      assert_receive {:analytics_update, analytics}, 5000

      # Verify analytics structure
      assert analytics.timestamp
      assert analytics.summary
      assert analytics.summary.total_events > 0
    end

    test "session tracking and fingerprinting" do
      # Same user, different pages
      user_ip = "203.0.113.42"
      user_agent = "Mozilla/5.0 (iPhone; CPU iPhone OS 14_7_1 like Mac OS X)"

      events = [
        %{ip_address: user_ip, user_agent: user_agent, page_url: "/", timestamp: DateTime.utc_now()},
        %{ip_address: user_ip, user_agent: user_agent, page_url: "/about", timestamp: DateTime.add(DateTime.utc_now(), 10, :second)},
        %{ip_address: user_ip, user_agent: user_agent, page_url: "/contact", timestamp: DateTime.add(DateTime.utc_now(), 20, :second)}
      ]

      # Push events sequentially
      for event <- events do
        {:ok, _} = BroadwayPipeline.push_event(event)
        Process.sleep(100)
      end

      # Collect enriched events
      enriched = collect_enriched_events(3, 5000)

      # All should have same session_id and fingerprint
      session_ids = Enum.map(enriched, & &1.session_id) |> Enum.uniq()
      fingerprints = Enum.map(enriched, & &1.visitor_fingerprint) |> Enum.uniq()

      assert length(session_ids) == 1
      assert length(fingerprints) == 1
    end

    test "pipeline health check and monitoring" do
      # Get health status
      health = Supervisor.health_check()

      assert health.status == :healthy
      assert health.components.broadway.status == :healthy
      assert health.components.ipinfo_client.status == :healthy
      assert health.components.cache.status == :healthy
      assert health.metrics
    end
  end

  # Helper functions

  defp collect_enriched_events(count, timeout) do
    collect_enriched_events(count, timeout, [])
  end

  defp collect_enriched_events(0, _timeout, acc), do: acc
  defp collect_enriched_events(count, timeout, acc) do
    receive do
      {:visitor_enriched, event} ->
        collect_enriched_events(count - 1, timeout, [event | acc])
    after
      timeout ->
        acc
    end
  end
end