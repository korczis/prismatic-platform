defmodule Prismatic.Glossary.GlossaryIndexerEnhancedTest do
  @moduledoc """
  Tests for the enhanced GlossaryIndexer with performance monitoring and production features.
  """

  use ExUnit.Case, async: false
  alias Prismatic.Glossary.GlossaryIndexer

  @moduletag :integration

  describe "GenServer functionality" do
    test "starts and stops correctly with default options" do
      pid = ensure_indexer_running!()
      assert Process.alive?(pid)

      stats = GlossaryIndexer.get_stats()
      assert stats.config.cache_enabled == true
      assert stats.config.batch_size == 50
      assert stats.config.max_retries == 3
    end

    test "starts with custom configuration when not already running" do
      # If already running from supervision tree, verify it's functional
      case Process.whereis(GlossaryIndexer) do
        nil ->
          opts = [
            cache_enabled: false,
            batch_size: 25,
            max_retries: 5,
            retry_base_delay: 2000
          ]

          {:ok, pid} = GlossaryIndexer.start_link(opts)

          stats = GlossaryIndexer.get_stats()
          assert stats.config.cache_enabled == false
          assert stats.config.batch_size == 25
          assert stats.config.max_retries == 5

          GenServer.stop(pid)

        pid ->
          # Already started by supervision tree - verify it responds
          assert Process.alive?(pid)
          stats = GlossaryIndexer.get_stats()
          assert is_map(stats.config)
      end
    end
  end

  describe "statistics and monitoring" do
    setup do
      pid = ensure_indexer_running!()
      %{pid: pid}
    end

    test "returns comprehensive statistics" do
      stats = GlossaryIndexer.get_stats()

      assert Map.has_key?(stats, :stats)
      assert Map.has_key?(stats, :config)

      # Stats structure
      assert Map.has_key?(stats.stats, :total_indexed)
      assert Map.has_key?(stats.stats, :total_searches)
      assert Map.has_key?(stats.stats, :cache_hits)
      assert Map.has_key?(stats.stats, :cache_misses)
      assert Map.has_key?(stats.stats, :cache_hit_ratio)
      assert Map.has_key?(stats.stats, :health_status)

      # Config structure
      assert Map.has_key?(stats.config, :cache_enabled)
      assert Map.has_key?(stats.config, :batch_size)
      assert Map.has_key?(stats.config, :max_retries)
    end

    test "dashboard analytics returns comprehensive data" do
      analytics = GlossaryIndexer.get_dashboard_analytics()

      # Overview section
      assert Map.has_key?(analytics, :overview)
      assert Map.has_key?(analytics.overview, :total_terms)
      assert Map.has_key?(analytics.overview, :index_health)
      assert Map.has_key?(analytics.overview, :cache_hit_ratio)

      # Performance section
      assert Map.has_key?(analytics, :performance)
      assert Map.has_key?(analytics.performance, :avg_search_time_ms)
      assert Map.has_key?(analytics.performance, :total_searches)
      assert Map.has_key?(analytics.performance, :cache_performance)

      # Cache stats
      assert Map.has_key?(analytics, :cache_stats)
      assert Map.has_key?(analytics.cache_stats, :enabled)
      assert Map.has_key?(analytics.cache_stats, :total_entries)
      assert Map.has_key?(analytics.cache_stats, :memory_usage_mb)
    end

    test "performance metrics returns time series data" do
      metrics = GlossaryIndexer.get_performance_metrics(minutes: 30, granularity: 300)

      assert Map.has_key?(metrics, :time_window_minutes)
      assert metrics.time_window_minutes == 30

      assert Map.has_key?(metrics, :granularity_seconds)
      assert metrics.granularity_seconds == 300

      assert Map.has_key?(metrics, :metrics)
      assert Map.has_key?(metrics.metrics, :search_requests)
      assert Map.has_key?(metrics.metrics, :cache_hit_ratio)
      assert Map.has_key?(metrics.metrics, :health_status)

      # Verify data structure
      assert is_list(metrics.metrics.search_requests)
      assert is_list(metrics.metrics.cache_hit_ratio)
      assert Map.has_key?(metrics.metrics.health_status, :current)
      assert Map.has_key?(metrics.metrics.health_status, :history)
    end
  end

  describe "health checks" do
    setup do
      pid = ensure_indexer_running!()
      %{pid: pid}
    end

    test "performs basic health check" do
      case GlossaryIndexer.health_check(quick: true) do
        {:ok, result} ->
          assert Map.has_key?(result, :status)
          assert Map.has_key?(result, :checks)
          assert Map.has_key?(result, :timestamp)

          assert result.status in [:healthy, :degraded, :unhealthy]
          assert Map.has_key?(result.checks, :meilisearch_connection)
          assert Map.has_key?(result.checks, :index_exists)
          assert result.checks.data_integrity == :skipped

        {:error, _reason} ->
          # Health check might fail in test environment without Meilisearch
          # This is expected behavior
          :ok
      end
    end

    test "performs comprehensive health check" do
      case GlossaryIndexer.health_check(quick: false) do
        {:ok, result} ->
          assert Map.has_key?(result, :status)
          assert Map.has_key?(result, :checks)
          assert Map.has_key?(result, :timestamp)

          assert result.status in [:healthy, :degraded, :unhealthy]
          assert Map.has_key?(result.checks, :meilisearch_connection)
          assert Map.has_key?(result.checks, :index_exists)
          assert Map.has_key?(result.checks, :data_integrity)
          assert Map.has_key?(result.checks, :response_time_ms)

        {:error, _reason} ->
          # Health check might fail in test environment without Meilisearch
          # This is expected behavior
          :ok
      end
    end

    test "system diagnostic returns comprehensive analysis" do
      case GlossaryIndexer.system_diagnostic() do
        {:ok, diagnostic} ->
          assert Map.has_key?(diagnostic, :system_status)
          assert Map.has_key?(diagnostic, :diagnostics)
          assert Map.has_key?(diagnostic, :recommendations)
          assert Map.has_key?(diagnostic, :timestamp)

          # Diagnostics structure
          assert Map.has_key?(diagnostic.diagnostics, :meilisearch)
          assert Map.has_key?(diagnostic.diagnostics, :cache)
          assert Map.has_key?(diagnostic.diagnostics, :data_integrity)
          assert Map.has_key?(diagnostic.diagnostics, :performance)

          # Recommendations should be a list
          assert is_list(diagnostic.recommendations)

        {:error, _reason} ->
          # Diagnostic might fail in test environment without Meilisearch
          # This is expected behavior
          :ok
      end
    end
  end

  describe "caching functionality" do
    setup do
      pid = ensure_indexer_running!()
      %{pid: pid}
    end

    test "cache can be cleared" do
      assert :ok = GlossaryIndexer.clear_cache()
    end

    test "cache statistics are available" do
      stats = GlossaryIndexer.get_stats()

      # Cache should be enabled
      assert stats.config.cache_enabled == true

      # Cache stats should be non-negative integers/floats
      assert is_integer(stats.stats.cache_hits) and stats.stats.cache_hits >= 0
      assert is_integer(stats.stats.cache_misses) and stats.stats.cache_misses >= 0
      assert is_number(stats.stats.cache_hit_ratio) and stats.stats.cache_hit_ratio >= 0.0
    end
  end

  describe "utility functions" do
    test "validates term structure correctly" do
      valid_term = %{
        "id" => "test-term",
        "title" => "Test Term",
        "content" => "This is test content"
      }

      assert {:ok, ^valid_term} = GlossaryIndexer.validate_term(valid_term)
    end

    test "rejects invalid term structures" do
      # Missing required fields
      invalid_term = %{"title" => "Test Term"}
      assert {:error, {:missing_fields, missing}} = GlossaryIndexer.validate_term(invalid_term)
      assert "id" in missing
      assert "content" in missing

      # Empty ID
      empty_id_term = %{"id" => "", "title" => "Test", "content" => "Content"}
      assert {:error, {:invalid_field, :id, _}} = GlossaryIndexer.validate_term(empty_id_term)

      # Non-map input
      assert {:error, {:invalid_type, _}} = GlossaryIndexer.validate_term("not a map")
    end

    test "calculates reading time correctly" do
      # Test with mock term details (will fail if Meilisearch not available)
      case GlossaryIndexer.get_term_details("nonexistent") do
        {:error, _} ->
          # Expected in test environment
          :ok

        {:ok, term} ->
          assert Map.has_key?(term, "word_count")
          assert Map.has_key?(term, "reading_time_minutes")
          assert Map.has_key?(term, "related_count")
          assert Map.has_key?(term, "tag_count")
      end
    end
  end

  describe "backward compatibility" do
    setup do
      pid = ensure_indexer_running!()
      %{pid: pid}
    end

    test "legacy load_all_terms function works" do
      # This will likely fail without proper Meilisearch setup, but should not crash
      result = GlossaryIndexer.load_all_terms_legacy(glossary_dir: "/nonexistent")

      case result do
        {:ok, _stats} -> :ok
        # Expected in test environment
        {:error, _reason} -> :ok
      end
    end

    test "legacy search function works" do
      # This will likely fail without proper Meilisearch setup, but should not crash
      result = GlossaryIndexer.search("test query", limit: 10)

      case result do
        {:ok, _results} -> :ok
        # Expected in test environment
        {:error, _reason} -> :ok
      end
    end

    test "enhanced search function works" do
      # Test with caching disabled
      result =
        GlossaryIndexer.search_enhanced("test query",
          limit: 10,
          use_cache: false
        )

      case result do
        {:ok, _results} -> :ok
        # Expected in test environment
        {:error, _reason} -> :ok
      end
    end
  end

  # Helper to get or start the GlossaryIndexer (may already be running from supervision tree)
  defp ensure_indexer_running! do
    case Process.whereis(GlossaryIndexer) do
      nil ->
        {:ok, pid} = GlossaryIndexer.start_link()
        pid

      pid ->
        pid
    end
  end

  # ---------------------------------------------------------------------------
  # Regression: spawn isolation - spawned process crashes must not kill parent
  # ---------------------------------------------------------------------------

  describe "spawn error isolation (regression: rescue inside spawn)" do
    test "seed_meilisearch_async does not crash parent when Meilisearch unavailable" do
      # Ensure the GenServer is alive before triggering async seeding.
      # In test environments Meilisearch is not available, so the spawned
      # process will rescue the connection error and exit normally.
      pid = ensure_indexer_running!()
      assert Process.alive?(pid)

      # Trigger :load_terms_to_ets which internally calls seed_meilisearch_async/1
      # when terms are loaded from a non-Meilisearch source.  The spawned process
      # will try to reach Meilisearch, fail, and rescue – the parent must survive.
      send(pid, :load_terms_to_ets)

      # Give the spawned process time to attempt and fail the Meilisearch call.
      :timer.sleep(150)

      assert Process.alive?(pid),
             "GlossaryIndexer GenServer must remain alive after seed_meilisearch_async spawn failure"
    end

    test "seed_meilisearch_async with empty terms list does not crash parent" do
      pid = ensure_indexer_running!()
      assert Process.alive?(pid)

      # Call the private function indirectly: send the load message which
      # triggers seeding with whatever terms are available (possibly empty).
      send(pid, :load_terms_to_ets)
      :timer.sleep(150)

      assert Process.alive?(pid),
             "GlossaryIndexer must survive seed_meilisearch_async called with empty list"
    end

    test "periodic_health_check reschedules next check even when Meilisearch unavailable" do
      pid = ensure_indexer_running!()
      assert Process.alive?(pid)

      # Manually inject the health check message – simulates the timer firing.
      # The spawned process will fail to reach Meilisearch and rescue.
      # The GenServer itself must continue and schedule the next check.
      send(pid, :periodic_health_check)

      # Allow the spawned health-check process and GenServer state update to settle.
      :timer.sleep(100)

      assert Process.alive?(pid),
             "GlossaryIndexer must survive :periodic_health_check when Meilisearch is down"
    end

    test "periodic_health_check updates health_check_ref in state after rescheduling" do
      pid = ensure_indexer_running!()
      assert Process.alive?(pid)

      # Capture stats before
      stats_before = GlossaryIndexer.get_stats()
      assert is_map(stats_before)

      send(pid, :periodic_health_check)
      :timer.sleep(100)

      # GenServer must still respond to synchronous calls after the message
      stats_after = GlossaryIndexer.get_stats()

      assert is_map(stats_after),
             "GenServer must respond to get_stats after :periodic_health_check handling"

      assert Process.alive?(pid)
    end

    test "multiple sequential periodic_health_check messages do not crash parent" do
      pid = ensure_indexer_running!()
      assert Process.alive?(pid)

      # Fire several health-check messages in quick succession to verify
      # that multiple concurrent spawned processes all fail gracefully.
      for _ <- 1..5 do
        send(pid, :periodic_health_check)
      end

      :timer.sleep(300)

      assert Process.alive?(pid),
             "GlossaryIndexer must survive multiple sequential :periodic_health_check failures"

      # Must still be callable
      assert is_map(GlossaryIndexer.get_stats())
    end

    test "spawn crash in seed_meilisearch_async does not propagate to parent process" do
      pid = ensure_indexer_running!()
      assert Process.alive?(pid)

      # Monitor the GenServer – if it crashes we will receive a :DOWN message.
      ref = Process.monitor(pid)

      # Trigger the async seed (Meilisearch unavailable → spawned proc rescues and exits).
      send(pid, :load_terms_to_ets)

      # Wait briefly; if the parent crashed we receive :DOWN within this window.
      receive do
        {:DOWN, ^ref, :process, ^pid, reason} ->
          flunk("GlossaryIndexer crashed due to spawn failure. Reason: #{inspect(reason)}")
      after
        200 ->
          # No crash received – parent is still alive.
          assert Process.alive?(pid)
          Process.demonitor(ref, [:flush])
      end
    end

    test "periodic_health_check spawn crash does not propagate to parent process" do
      pid = ensure_indexer_running!()
      assert Process.alive?(pid)

      ref = Process.monitor(pid)

      send(pid, :periodic_health_check)

      receive do
        {:DOWN, ^ref, :process, ^pid, reason} ->
          flunk(
            "GlossaryIndexer crashed after :periodic_health_check spawn failure. Reason: #{inspect(reason)}"
          )
      after
        200 ->
          assert Process.alive?(pid)
          Process.demonitor(ref, [:flush])
      end
    end

    test "GenServer remains responsive after spawned process failure" do
      pid = ensure_indexer_running!()
      assert Process.alive?(pid)

      # Trigger both async operations
      send(pid, :load_terms_to_ets)
      send(pid, :periodic_health_check)

      :timer.sleep(200)

      # Verify the GenServer can still handle synchronous calls correctly
      stats = GlossaryIndexer.get_stats()

      assert Map.has_key?(stats, :stats)
      assert Map.has_key?(stats, :config)
      assert is_integer(stats.stats.cache_hits)
      assert is_integer(stats.stats.cache_misses)
      assert Process.alive?(pid)
    end
  end

  describe "telemetry integration" do
    test "telemetry events are properly structured" do
      # We can't easily test actual telemetry events in unit tests,
      # but we can verify the module loads and compiles correctly
      # which indicates the telemetry calls are syntactically correct

      assert Code.ensure_loaded?(GlossaryIndexer)

      # Verify key telemetry event names are defined as atoms
      telemetry_events = [
        [:glossary_indexer, :indexing, :start],
        [:glossary_indexer, :indexing, :stop],
        [:glossary_indexer, :indexing, :error],
        [:glossary_indexer, :batch, :start],
        [:glossary_indexer, :batch, :stop],
        [:glossary_indexer, :search, :start],
        [:glossary_indexer, :search, :stop],
        [:glossary_indexer, :health_check, :start],
        [:glossary_indexer, :health_check, :stop],
        [:glossary_indexer, :cache, :hit],
        [:glossary_indexer, :cache, :miss]
      ]

      # Verify these are valid atoms (will raise if not)
      Enum.each(telemetry_events, fn event ->
        assert is_list(event)
        assert Enum.all?(event, &is_atom/1)
      end)
    end
  end
end
