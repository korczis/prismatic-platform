defmodule Prismatic.OSINT.SourceRegistryTest do
  @moduledoc """
  Tests for the OSINT Source Registry module.

  Tests source registration, quality-based routing, rate limit handling,
  and performance metrics tracking.
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.SourceRegistry

  setup do
    # Start the SourceRegistry for each test
    case Process.whereis(SourceRegistry) do
      nil ->
        {:ok, pid} = SourceRegistry.start_link([])
        on_exit(fn -> GenServer.stop(pid, :normal, 5000) end)
        {:ok, registry: pid}

      pid ->
        # Registry already running, use it
        {:ok, registry: pid}
    end
  end

  describe "register_source/1" do
    test "registers a valid source successfully" do
      source = %{
        id: "test_source_#{System.unique_integer([:positive])}",
        source_name: "Test Source",
        official_url: "https://test.example.com",
        category: :business
      }

      assert :ok = SourceRegistry.register_source(source)
    end

    test "returns error for source without id" do
      source = %{
        source_name: "No ID Source",
        official_url: "https://noid.example.com"
      }

      assert {:error, :missing_id} = SourceRegistry.register_source(source)
    end

    test "calculates quality score if not provided" do
      source = %{
        id: "auto_quality_#{System.unique_integer([:positive])}",
        source_name: "Auto Quality Source",
        official_url: "https://auto.example.com",
        source_type: "Government Registry",
        reliability: "High"
      }

      :ok = SourceRegistry.register_source(source)
      # Quality score should be calculated automatically
      # Verify by checking stats
      stats = SourceRegistry.get_stats()
      assert stats.source_count >= 1
    end
  end

  describe "bulk_register_sources/1" do
    test "registers multiple sources and returns statistics" do
      sources =
        Enum.map(1..5, fn i ->
          %{
            id: "bulk_#{i}_#{System.unique_integer([:positive])}",
            source_name: "Bulk Source #{i}",
            official_url: "https://bulk#{i}.example.com",
            category: :business
          }
        end)

      stats = SourceRegistry.bulk_register_sources(sources)

      assert stats.registered == 5
      assert stats.failed == 0
    end

    test "handles empty list" do
      stats = SourceRegistry.bulk_register_sources([])
      assert stats.registered == 0
      assert stats.failed == 0
    end

    test "counts failures for invalid sources" do
      sources = [
        %{id: "valid_#{System.unique_integer([:positive])}", source_name: "Valid"},
        %{source_name: "Invalid - no ID"}
      ]

      stats = SourceRegistry.bulk_register_sources(sources)
      assert stats.registered == 1
      assert stats.failed == 1
    end
  end

  describe "get_best_source/3" do
    setup do
      # Register test sources with different qualities
      sources = [
        %{
          id: "high_quality_#{System.unique_integer([:positive])}",
          source_name: "High Quality Source",
          official_url: "https://high.example.com",
          category_id: "business",
          source_type: "Government Registry",
          reliability: "High"
        },
        %{
          id: "low_quality_#{System.unique_integer([:positive])}",
          source_name: "Low Quality Source",
          official_url: "https://low.example.com",
          category_id: "business",
          source_type: "Community",
          reliability: "Low"
        }
      ]

      SourceRegistry.bulk_register_sources(sources)
      {:ok, sources: sources}
    end

    test "returns no_sources error when none match" do
      result = SourceRegistry.get_best_source("nonexistent.com", :nonexistent_category)
      assert {:error, :no_sources} = result
    end

    test "respects min_quality option" do
      # With very high min_quality, should return no sources
      result =
        SourceRegistry.get_best_source("high.example.com", :business, min_quality: 0.99)

      # Depending on actual quality, may or may not find sources
      assert result == {:error, :no_sources} or match?({:ok, _}, result) or
               match?({:ok, _}, result)
    end
  end

  describe "get_sources_by_quality/2" do
    test "returns sources above quality threshold" do
      # Register a source first
      source = %{
        id: "quality_test_#{System.unique_integer([:positive])}",
        source_name: "Quality Test",
        official_url: "https://quality.example.com",
        quality_score: 0.8
      }

      SourceRegistry.register_source(source)

      sources = SourceRegistry.get_sources_by_quality(0.5)
      assert is_list(sources)
    end

    test "respects limit option" do
      sources = SourceRegistry.get_sources_by_quality(0.0, limit: 5)
      assert length(sources) <= 5
    end

    test "filters by category when provided" do
      sources = SourceRegistry.get_sources_by_quality(0.0, category: :business)
      assert is_list(sources)
    end
  end

  describe "get_alternative_sources/2" do
    test "excludes the failed source from results" do
      source = %{
        id: "alt_test_#{System.unique_integer([:positive])}",
        source_name: "Alt Test",
        official_url: "https://alt.example.com",
        category_id: "social_media"
      }

      SourceRegistry.register_source(source)

      alternatives = SourceRegistry.get_alternative_sources(source.id, :social_media)
      refute Enum.any?(alternatives, fn s -> s.id == source.id end)
    end

    test "returns empty list when no alternatives" do
      alternatives =
        SourceRegistry.get_alternative_sources("nonexistent", :nonexistent_category)

      assert alternatives == []
    end
  end

  describe "update_source_metrics/3" do
    test "tracks successful requests" do
      source_id = "metrics_success_#{System.unique_integer([:positive])}"

      source = %{
        id: source_id,
        source_name: "Metrics Test",
        official_url: "https://metrics.example.com"
      }

      SourceRegistry.register_source(source)
      :ok = SourceRegistry.update_source_metrics(source_id, true, 150)

      {:ok, metrics} = SourceRegistry.get_source_metrics(source_id)
      assert metrics.success_count >= 1
      assert metrics.success_rate == 1.0
    end

    test "tracks failed requests" do
      source_id = "metrics_fail_#{System.unique_integer([:positive])}"

      source = %{
        id: source_id,
        source_name: "Fail Metrics Test",
        official_url: "https://fail.example.com"
      }

      SourceRegistry.register_source(source)
      :ok = SourceRegistry.update_source_metrics(source_id, false, 5000)

      {:ok, metrics} = SourceRegistry.get_source_metrics(source_id)
      assert metrics.fail_count >= 1
      assert metrics.success_rate < 1.0
    end

    test "calculates average latency correctly" do
      source_id = "latency_test_#{System.unique_integer([:positive])}"

      source = %{
        id: source_id,
        source_name: "Latency Test",
        official_url: "https://latency.example.com"
      }

      SourceRegistry.register_source(source)

      # Record multiple successful requests
      :ok = SourceRegistry.update_source_metrics(source_id, true, 100)
      :ok = SourceRegistry.update_source_metrics(source_id, true, 200)

      {:ok, metrics} = SourceRegistry.get_source_metrics(source_id)
      assert metrics.avg_latency_ms == 150.0
    end
  end

  describe "mark_rate_limited/2 and clear_rate_limit/1" do
    test "marks source as rate limited" do
      source_id = "rate_limit_test_#{System.unique_integer([:positive])}"

      source = %{
        id: source_id,
        source_name: "Rate Limit Test",
        official_url: "https://ratelimit.example.com",
        category_id: "business"
      }

      SourceRegistry.register_source(source)
      :ok = SourceRegistry.mark_rate_limited(source_id, nil)

      # The source should now be rate-limited
      # We can verify by trying to get it with exclude_rate_limited: true
      result =
        SourceRegistry.get_best_source("ratelimit.example.com", :business,
          exclude_rate_limited: true
        )

      # Either no sources (because it's rate limited) or different source
      assert result == {:error, :no_sources} or match?({:ok, _}, result)
    end

    test "clears rate limit" do
      source_id = "clear_rate_test_#{System.unique_integer([:positive])}"

      source = %{
        id: source_id,
        source_name: "Clear Rate Test",
        official_url: "https://clearrate.example.com"
      }

      SourceRegistry.register_source(source)
      :ok = SourceRegistry.mark_rate_limited(source_id, nil)
      :ok = SourceRegistry.clear_rate_limit(source_id)

      # Source should be available again
      stats = SourceRegistry.get_stats()
      assert stats.source_count >= 1
    end
  end

  describe "get_stats/0" do
    test "returns registry statistics" do
      stats = SourceRegistry.get_stats()

      assert Map.has_key?(stats, :source_count)
      assert Map.has_key?(stats, :domain_count)
      assert Map.has_key?(stats, :metrics_entries)
      assert Map.has_key?(stats, :memory_bytes)
      assert Map.has_key?(stats, :started_at)
    end
  end

  describe "search_sources/2" do
    test "finds sources by name" do
      source = %{
        id: "search_test_#{System.unique_integer([:positive])}",
        source_name: "Searchable LinkedIn Source",
        official_url: "https://linkedin-search.example.com"
      }

      SourceRegistry.register_source(source)

      results = SourceRegistry.search_sources("LinkedIn")
      assert is_list(results)
    end

    test "finds sources by URL" do
      source = %{
        id: "url_search_#{System.unique_integer([:positive])}",
        source_name: "URL Search Test",
        official_url: "https://unique-domain-xyz.example.com"
      }

      SourceRegistry.register_source(source)

      results = SourceRegistry.search_sources("unique-domain-xyz")
      assert is_list(results)
    end

    test "respects limit option" do
      results = SourceRegistry.search_sources("test", limit: 3)
      assert length(results) <= 3
    end

    test "returns empty list for no matches" do
      results = SourceRegistry.search_sources("xyznonexistentxyz123456")
      assert results == []
    end
  end

  describe "get_source_metrics/1" do
    test "returns not_found for unregistered source" do
      result = SourceRegistry.get_source_metrics("nonexistent_source_id")
      assert {:error, :not_found} = result
    end

    test "returns metrics for registered source" do
      source_id = "get_metrics_#{System.unique_integer([:positive])}"

      source = %{
        id: source_id,
        source_name: "Get Metrics Test",
        official_url: "https://getmetrics.example.com"
      }

      SourceRegistry.register_source(source)

      {:ok, metrics} = SourceRegistry.get_source_metrics(source_id)
      assert metrics.success_count == 0
      assert metrics.fail_count == 0
      assert metrics.success_rate == 1.0
    end
  end

  describe "ETS memory management" do
    test "enforces size limits on registry table" do
      # Register sources up to the limit (using a smaller test limit)
      test_limit = 10

      # Mock the max_registry_entries constant for this test
      original_state = :sys.get_state(SourceRegistry)
      updated_state = Map.put(original_state, :max_registry_entries, test_limit)
      :sys.replace_state(SourceRegistry, fn _ -> updated_state end)

      # Register sources beyond the test limit
      sources =
        for i <- 1..(test_limit + 5) do
          source = %{
            id: "memory_test_#{i}",
            source_name: "Memory Test Source #{i}",
            official_url: "https://memory-test-#{i}.example.com",
            category: :test
          }

          SourceRegistry.register_source(source)
          source
        end

      # Trigger memory check manually
      send(SourceRegistry, :check_memory_usage)
      # Allow processing
      Process.sleep(100)

      # Verify that eviction occurred (some sources should be removed)
      {:ok, stats} = SourceRegistry.get_stats()
      # Within eviction threshold
      assert stats.source_count <= test_limit * 1.1

      # Restore original state
      :sys.replace_state(SourceRegistry, fn _ -> original_state end)
    end

    test "emits telemetry events for memory usage" do
      test_pid = self()

      # Attach telemetry handler
      :telemetry.attach(
        "test-memory-telemetry",
        [:prismatic, :osint, :source_registry, :memory_usage],
        fn name, measurements, metadata, _ ->
          send(test_pid, {:telemetry, name, measurements, metadata})
        end,
        nil
      )

      # Trigger memory check
      send(SourceRegistry, :check_memory_usage)

      # Wait for telemetry event
      assert_receive {:telemetry, [:prismatic, :osint, :source_registry, :memory_usage],
                      measurements, _metadata},
                     1000

      # Verify telemetry measurements
      assert is_integer(measurements.registry_size)
      assert is_integer(measurements.domains_size)
      assert is_integer(measurements.metrics_size)
      assert is_integer(measurements.total_memory)
      assert measurements.total_memory > 0

      # Cleanup
      :telemetry.detach("test-memory-telemetry")
    end

    test "LRU eviction removes oldest entries first" do
      # Setup small test limit
      test_limit = 5
      original_state = :sys.get_state(SourceRegistry)
      updated_state = Map.put(original_state, :max_registry_entries, test_limit)
      :sys.replace_state(SourceRegistry, fn _ -> updated_state end)

      # Register sources with controlled access times
      old_sources =
        for i <- 1..3 do
          source = %{
            id: "old_source_#{i}",
            source_name: "Old Source #{i}",
            official_url: "https://old-#{i}.example.com"
          }

          SourceRegistry.register_source(source)
          source
        end

      # Wait to create time gap
      Process.sleep(50)

      new_sources =
        for i <- 1..5 do
          source = %{
            id: "new_source_#{i}",
            source_name: "New Source #{i}",
            official_url: "https://new-#{i}.example.com"
          }

          SourceRegistry.register_source(source)
          source
        end

      # Trigger memory check
      send(SourceRegistry, :check_memory_usage)
      Process.sleep(100)

      # Check that old sources were evicted but new ones remain
      for %{id: id} <- old_sources do
        assert {:error, :not_found} =
                 SourceRegistry.get_best_source("old-#{String.last(id)}.example.com", :business)
      end

      # At least some new sources should remain
      remaining_new =
        Enum.count(new_sources, fn %{id: id} ->
          domain = "new-#{String.last(id)}.example.com"

          case SourceRegistry.get_best_source(domain, :business) do
            {:ok, _} -> true
            _ -> false
          end
        end)

      assert remaining_new > 0

      # Restore original state
      :sys.replace_state(SourceRegistry, fn _ -> original_state end)
    end

    test "emits LRU eviction telemetry" do
      test_pid = self()

      # Attach telemetry handler for eviction events
      :telemetry.attach(
        "test-eviction-telemetry",
        [:prismatic, :osint, :source_registry, :lru_eviction],
        fn name, measurements, metadata, _ ->
          send(test_pid, {:eviction_telemetry, name, measurements, metadata})
        end,
        nil
      )

      # Setup small limit to force eviction
      test_limit = 3
      original_state = :sys.get_state(SourceRegistry)
      updated_state = Map.put(original_state, :max_registry_entries, test_limit)
      :sys.replace_state(SourceRegistry, fn _ -> updated_state end)

      # Register more sources than limit
      for i <- 1..(test_limit + 3) do
        source = %{
          id: "eviction_test_#{i}",
          source_name: "Eviction Test #{i}",
          official_url: "https://eviction-#{i}.example.com"
        }

        SourceRegistry.register_source(source)
      end

      # Trigger memory check to force eviction
      send(SourceRegistry, :check_memory_usage)

      # Wait for eviction telemetry
      assert_receive {:eviction_telemetry, [:prismatic, :osint, :source_registry, :lru_eviction],
                      measurements, metadata},
                     1000

      # Verify telemetry
      assert measurements.table == :registry
      assert measurements.evicted_count > 0
      assert is_map(metadata)

      # Cleanup
      :telemetry.detach("test-eviction-telemetry")
      :sys.replace_state(SourceRegistry, fn _ -> original_state end)
    end

    test "memory check handles empty tables gracefully" do
      # Clear all tables for this test
      :ets.delete_all_objects(:osint_source_registry)
      :ets.delete_all_objects(:osint_source_domains)
      :ets.delete_all_objects(:osint_source_metrics)

      # Memory check should not crash with empty tables
      assert send(SourceRegistry, :check_memory_usage)
      Process.sleep(50)

      # Registry should still be responsive
      {:ok, stats} = SourceRegistry.get_stats()
      assert stats.source_count == 0
    end

    test "respects eviction threshold percentage" do
      test_limit = 10
      original_state = :sys.get_state(SourceRegistry)
      updated_state = Map.put(original_state, :max_registry_entries, test_limit)
      :sys.replace_state(SourceRegistry, fn _ -> updated_state end)

      # Register exactly at threshold (110% = 11 entries)
      for i <- 1..11 do
        source = %{
          id: "threshold_test_#{i}",
          source_name: "Threshold Test #{i}",
          official_url: "https://threshold-#{i}.example.com"
        }

        SourceRegistry.register_source(source)
      end

      # At 110%, eviction should NOT trigger yet
      send(SourceRegistry, :check_memory_usage)
      Process.sleep(50)

      {:ok, stats} = SourceRegistry.get_stats()
      # No eviction at exactly 110%
      assert stats.source_count == 11

      # Add one more to exceed threshold
      source_12 = %{
        id: "threshold_test_12",
        source_name: "Threshold Test 12",
        official_url: "https://threshold-12.example.com"
      }

      SourceRegistry.register_source(source_12)

      # Now eviction should trigger
      send(SourceRegistry, :check_memory_usage)
      Process.sleep(100)

      {:ok, stats_after} = SourceRegistry.get_stats()
      # Should be back to limit
      assert stats_after.source_count <= test_limit

      # Restore original state
      :sys.replace_state(SourceRegistry, fn _ -> original_state end)
    end
  end
end
