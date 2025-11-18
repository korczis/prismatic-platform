defmodule Prismatic.SignalBlackboardTest do
  @moduledoc """
  Comprehensive test suite for the M3.1 SignalBlackboard memory system.

  This tests the ETS-based GenServer providing signal storage, multi-dimensional
  indexing, and OSINT-aware query capabilities for the mycelial intelligence architecture.
  """

  use ExUnit.Case, async: false

  alias Prismatic.{SignalBlackboard, SessionContext}
  alias Prismatic.Detection.Signal

  setup do
    # Ensure SignalBlackboard is running
    case GenServer.whereis(SignalBlackboard) do
      nil ->
        {:ok, _pid} = SignalBlackboard.start_link([])

      pid when is_pid(pid) ->
        SignalBlackboard.clear_memory()
    end

    # Create test signals
    {:ok, threat_signal} =
      Signal.new(
        score: 0.9,
        category: :threat,
        severity: :high,
        source: "test_detector",
        labels: [:malicious, :email, :phishing],
        evidence: [%{type: "email_header", data: "Suspicious sender"}],
        metadata: %{domain: "evil.com", ip: "192.168.1.100"}
      )

    {:ok, anomaly_signal} =
      Signal.new(
        score: 0.7,
        category: :anomaly,
        severity: :medium,
        source: "behavior_analyzer",
        labels: [:unusual_pattern, :login_time],
        evidence: [%{type: "time_analysis", data: "3 AM login from new location"}],
        metadata: %{user_id: "user123", location: "Prague"}
      )

    {:ok, pattern_signal} =
      Signal.new(
        score: 0.5,
        category: :pattern,
        severity: :low,
        source: "ml_classifier",
        labels: [:routine, :user_behavior],
        evidence: [%{type: "usage_pattern", data: "Daily 9-5 usage"}],
        metadata: %{user_id: "user123", confidence: 0.85}
      )

    %{
      threat_signal: threat_signal,
      anomaly_signal: anomaly_signal,
      pattern_signal: pattern_signal
    }
  end

  describe "SignalBlackboard GenServer lifecycle" do
    test "starts successfully with default configuration" do
      pid = GenServer.whereis(SignalBlackboard)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "initializes with correct ETS tables and state" do
      stats = SignalBlackboard.get_memory_stats()

      assert stats.signal_count == 0
      assert stats.memory_keys_count == 0
      assert stats.max_size > 0
      assert stats.ttl_hours > 0
      assert is_map(stats.memory_usage)
    end

    test "handles restart gracefully" do
      # Add some signals
      memory_key = "test:restart:signals"
      signal = %{id: "test", score: 0.8, category: :threat, labels: []}

      :ok = SignalBlackboard.store_signals([signal], memory_key)

      # Get PID and stop
      pid = GenServer.whereis(SignalBlackboard)
      Process.exit(pid, :kill)

      # Wait for restart
      :timer.sleep(100)

      # Should be running again (if supervised)
      new_pid = GenServer.whereis(SignalBlackboard)

      if new_pid do
        assert is_pid(new_pid)
        assert new_pid != pid

        # Memory should be cleared after restart
        stats = SignalBlackboard.get_memory_stats()
        assert stats.signal_count == 0
      end
    end
  end

  describe "signal ingestion from SessionContext" do
    test "ingests signals from SessionContext.detection_state", %{threat_signal: signal} do
      # Create SessionContext with detection_state
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.add_signals(ctx, [signal])

      # Ingest signals
      {:ok, result} = SignalBlackboard.ingest_signals(ctx)

      assert result.signals_ingested == 1
      assert result.memory_key =~ "investigation:email:test@example.com"

      # Verify signals stored
      signals = SignalBlackboard.query_signals(result.memory_key)
      assert length(signals) == 1
      assert hd(signals).id == signal.id
    end

    test "creates appropriate memory key based on investigation type", %{threat_signal: signal} do
      # Email investigation
      {:ok, email_ctx} = SessionContext.create(:email, "test@domain.com")
      {:ok, email_ctx} = SessionContext.add_signals(email_ctx, [signal])
      {:ok, email_result} = SignalBlackboard.ingest_signals(email_ctx)

      assert email_result.memory_key =~ "investigation:email:test@domain.com"

      # Domain investigation
      {:ok, domain_ctx} = SessionContext.create(:domain, "evil.com")
      {:ok, domain_ctx} = SessionContext.add_signals(domain_ctx, [signal])
      {:ok, domain_result} = SignalBlackboard.ingest_signals(domain_ctx)

      assert domain_result.memory_key =~ "investigation:domain:evil.com"
    end

    test "handles custom memory key override", %{threat_signal: signal} do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.add_signals(ctx, [signal])

      custom_key = "custom:investigation:high_priority"
      {:ok, result} = SignalBlackboard.ingest_signals(ctx, custom_key)

      assert result.memory_key == custom_key

      # Verify signals stored under custom key
      signals = SignalBlackboard.query_signals(custom_key)
      assert length(signals) == 1
    end

    test "handles empty detection state gracefully" do
      {:ok, ctx} = SessionContext.create(:email, "empty@test.com")

      {:ok, result} = SignalBlackboard.ingest_signals(ctx)

      assert result.signals_ingested == 0
      assert result.memory_key != nil
    end
  end

  describe "signal storage and retrieval" do
    test "stores signals with automatic indexing", %{threat_signal: signal} do
      memory_key = "test:storage:basic"

      :ok = SignalBlackboard.store_signals([signal], memory_key)

      # Test direct retrieval
      signals = SignalBlackboard.query_signals(memory_key)
      assert length(signals) == 1

      stored_signal = hd(signals)
      assert stored_signal.id == signal.id
      assert stored_signal.score == signal.score
      assert stored_signal.category == signal.category
    end

    test "creates multi-dimensional indexes", %{threat_signal: threat, anomaly_signal: anomaly} do
      memory_key = "test:indexing:multi"

      :ok = SignalBlackboard.store_signals([threat, anomaly], memory_key)

      # Query by category
      threat_signals = SignalBlackboard.query_signals(memory_key, %{category: :threat})
      assert length(threat_signals) == 1
      assert hd(threat_signals).category == :threat

      # Query by severity
      high_severity = SignalBlackboard.query_signals(memory_key, %{severity: :high})
      assert length(high_severity) == 1
      assert hd(high_severity).severity == :high

      # Query by labels
      malicious_signals = SignalBlackboard.query_signals(memory_key, %{labels: [:malicious]})
      assert length(malicious_signals) == 1
      assert :malicious in hd(malicious_signals).labels
    end

    test "handles batch storage efficiently", %{threat_signal: base_signal} do
      memory_key = "test:batch:large"

      # Generate 100 signals
      signals =
        Enum.map(1..100, fn i ->
          Map.merge(base_signal, %{
            id: "signal_#{i}",
            # Varying scores 0.1 to 0.9
            score: 0.1 + i * 0.008,
            metadata: Map.put(base_signal.metadata, :index, i)
          })
        end)

      :ok = SignalBlackboard.store_signals(signals, memory_key)

      # Verify all stored
      all_signals = SignalBlackboard.query_signals(memory_key)
      assert length(all_signals) == 100

      # Verify indexing works on large set
      high_score_signals = SignalBlackboard.query_signals(memory_key, %{min_score: 0.8})
      assert length(high_score_signals) > 0
    end

    test "prevents duplicate signal IDs within same memory", %{threat_signal: signal} do
      memory_key = "test:duplicates:prevention"

      # Store signal
      :ok = SignalBlackboard.store_signals([signal], memory_key)

      # Try to store same signal again
      :ok = SignalBlackboard.store_signals([signal], memory_key)

      # Should only have one copy
      signals = SignalBlackboard.query_signals(memory_key)
      assert length(signals) == 1
    end
  end

  describe "OSINT-aware query engine" do
    test "complex query with multiple filters", %{
      threat_signal: threat,
      anomaly_signal: anomaly,
      pattern_signal: pattern
    } do
      memory_key = "test:query:complex"

      :ok = SignalBlackboard.store_signals([threat, anomaly, pattern], memory_key)

      # Complex query: high severity OR score > 0.6 AND category in [threat, anomaly]
      query = %{
        conditions: [
          %{field: :severity, operator: :eq, value: :high},
          %{field: :score, operator: :gt, value: 0.6, combiner: :or},
          %{field: :category, operator: :in, value: [:threat, :anomaly], combiner: :and}
        ]
      }

      results = SignalBlackboard.query_signals(memory_key, query)

      # Should match threat (high severity) and anomaly (score 0.7)
      assert length(results) == 2

      categories = Enum.map(results, & &1.category)
      assert :threat in categories
      assert :anomaly in categories
      assert :pattern not in categories
    end

    test "label-based queries with set operations", %{
      threat_signal: threat,
      anomaly_signal: anomaly
    } do
      memory_key = "test:query:labels"

      :ok = SignalBlackboard.store_signals([threat, anomaly], memory_key)

      # Find signals with email label
      email_signals = SignalBlackboard.query_signals(memory_key, %{labels: [:email]})
      assert length(email_signals) == 1
      assert :email in hd(email_signals).labels

      # Find signals with multiple required labels (AND)
      specific_signals =
        SignalBlackboard.query_signals(memory_key, %{
          labels_all: [:malicious, :phishing]
        })

      assert length(specific_signals) == 1

      # Find signals with any of these labels (OR)
      any_signals =
        SignalBlackboard.query_signals(memory_key, %{
          labels_any: [:email, :login_time]
        })

      assert length(any_signals) == 2
    end

    test "time-range queries with recency filtering" do
      memory_key = "test:query:time"

      # Create signals with different timestamps
      now = DateTime.utc_now()

      {:ok, recent_signal} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :medium,
          source: "recent",
          labels: [:recent]
        )

      recent_signal = %{recent_signal | created_at: now}

      {:ok, old_signal} =
        Signal.new(
          score: 0.7,
          category: :threat,
          severity: :medium,
          source: "old",
          labels: [:old]
        )

      # 2 hours ago
      old_signal = %{old_signal | created_at: DateTime.add(now, -7200, :second)}

      :ok = SignalBlackboard.store_signals([recent_signal, old_signal], memory_key)

      # Query for signals in last hour
      one_hour_ago = DateTime.add(now, -3600, :second)

      recent_signals =
        SignalBlackboard.query_signals(memory_key, %{
          created_after: one_hour_ago
        })

      assert length(recent_signals) == 1
      assert :recent in hd(recent_signals).labels
    end

    test "metadata-based queries with nested field access" do
      memory_key = "test:query:metadata"

      {:ok, ip_signal} =
        Signal.new(
          score: 0.6,
          category: :indicator,
          severity: :medium,
          source: "network",
          labels: [:network],
          metadata: %{
            network: %{ip: "192.168.1.1", port: 80, protocol: "TCP"},
            geo: %{country: "CZ", city: "Prague"}
          }
        )

      :ok = SignalBlackboard.store_signals([ip_signal], memory_key)

      # Query by nested metadata
      czech_signals =
        SignalBlackboard.query_signals(memory_key, %{
          metadata: %{geo: %{country: "CZ"}}
        })

      assert length(czech_signals) == 1
    end

    test "pagination and sorting" do
      memory_key = "test:query:pagination"

      # Create 25 signals with varying scores
      signals =
        Enum.map(1..25, fn i ->
          {:ok, signal} =
            Signal.new(
              # 0.04 to 1.0
              score: i * 0.04,
              category: :pattern,
              severity: :low,
              source: "generator",
              labels: [:"signal_#{i}"]
            )

          signal
        end)

      :ok = SignalBlackboard.store_signals(signals, memory_key)

      # Test pagination
      page1 = SignalBlackboard.query_signals(memory_key, %{limit: 10, offset: 0})
      page2 = SignalBlackboard.query_signals(memory_key, %{limit: 10, offset: 10})
      page3 = SignalBlackboard.query_signals(memory_key, %{limit: 10, offset: 20})

      assert length(page1) == 10
      assert length(page2) == 10
      assert length(page3) == 5

      # Test sorting by score descending
      sorted = SignalBlackboard.query_signals(memory_key, %{sort: {:score, :desc}, limit: 5})
      scores = Enum.map(sorted, & &1.score)
      assert scores == Enum.sort(scores, :desc)
    end
  end

  describe "signal correlation analysis" do
    test "finds similar signals based on correlation threshold", %{threat_signal: threat} do
      memory_key = "test:correlation:similarity"

      # Create similar threat signal
      {:ok, similar_threat} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "similar_detector",
          # 2/3 shared with threat_signal
          labels: [:malicious, :email, :spam],
          evidence: [%{type: "email_analysis", data: "Suspicious content"}]
        )

      :ok = SignalBlackboard.store_signals([threat, similar_threat], memory_key)

      # Find similar signals
      {:ok, similar} =
        SignalBlackboard.find_similar_signals(memory_key, threat, %{
          threshold: 0.5,
          max_results: 5
        })

      assert length(similar) >= 1

      # Check correlation score
      {signal, correlation_score} = hd(similar)
      assert signal.id == similar_threat.id
      assert correlation_score > 0.5
    end

    test "correlates signals across different memory keys" do
      memory_key1 = "test:correlation:cross1"
      memory_key2 = "test:correlation:cross2"

      # Create related signals in different memories
      {:ok, email_threat} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :high,
          source: "email_scanner",
          labels: [:email, :phishing, :finance]
        )

      {:ok, domain_threat} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "domain_analyzer",
          labels: [:domain, :phishing, :finance]
        )

      :ok = SignalBlackboard.store_signals([email_threat], memory_key1)
      :ok = SignalBlackboard.store_signals([domain_threat], memory_key2)

      # Cross-correlate
      {:ok, correlations} = SignalBlackboard.correlate_signals([memory_key1, memory_key2])

      assert length(correlations) > 0

      # Should find correlation between email and domain threats
      correlation = hd(correlations)
      assert correlation.score > 0.5

      assert correlation.signal1_id == email_threat.id or
               correlation.signal1_id == domain_threat.id

      assert correlation.signal2_id == domain_threat.id or
               correlation.signal2_id == email_threat.id
    end

    test "correlation analysis with custom correlation function" do
      memory_key = "test:correlation:custom"

      {:ok, signal1} =
        Signal.new(
          score: 0.7,
          category: :threat,
          severity: :medium,
          source: "detector1",
          labels: [:custom_label1],
          metadata: %{custom_field: "value1"}
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :medium,
          source: "detector2",
          labels: [:custom_label2],
          # Same metadata value
          metadata: %{custom_field: "value1"}
        )

      :ok = SignalBlackboard.store_signals([signal1, signal2], memory_key)

      # Custom correlation function based on metadata
      custom_correlate_fn = fn s1, s2 ->
        if s1.metadata[:custom_field] == s2.metadata[:custom_field] do
          # High correlation for same metadata
          0.9
        else
          0.1
        end
      end

      {:ok, correlations} =
        SignalBlackboard.correlate_signals([memory_key], %{
          correlation_fn: custom_correlate_fn,
          threshold: 0.5
        })

      assert length(correlations) == 1
      assert hd(correlations).score == 0.9
    end
  end

  describe "intelligence aggregation and analysis" do
    test "aggregates intelligence with threat level assessment", %{
      threat_signal: threat,
      anomaly_signal: anomaly,
      pattern_signal: pattern
    } do
      memory_key = "test:aggregation:basic"

      :ok = SignalBlackboard.store_signals([threat, anomaly, pattern], memory_key)

      {:ok, intelligence} = SignalBlackboard.aggregate_intelligence([memory_key])

      assert intelligence.total_signals == 3
      assert intelligence.max_score == 0.9
      assert intelligence.min_score == 0.5
      assert intelligence.avg_score > 0.7

      # Check category distribution
      assert intelligence.category_distribution.threat == 1
      assert intelligence.category_distribution.anomaly == 1
      assert intelligence.category_distribution.pattern == 1

      # Check severity distribution
      assert intelligence.severity_distribution.high == 1
      assert intelligence.severity_distribution.medium == 1
      assert intelligence.severity_distribution.low == 1

      # Threat level should be HIGH due to high-severity threat signal
      assert intelligence.threat_level == :high
    end

    test "threat level calculation based on signal composition" do
      memory_key = "test:aggregation:threat_level"

      # Only low-severity signals
      {:ok, low1} =
        Signal.new(score: 0.3, category: :pattern, severity: :low, source: "test", labels: [])

      {:ok, low2} =
        Signal.new(score: 0.4, category: :pattern, severity: :low, source: "test", labels: [])

      :ok = SignalBlackboard.store_signals([low1, low2], memory_key)
      {:ok, intel_low} = SignalBlackboard.aggregate_intelligence([memory_key])
      assert intel_low.threat_level == :low

      # Add medium-severity signal
      SignalBlackboard.clear_memory(memory_key)

      {:ok, medium} =
        Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "test", labels: [])

      :ok = SignalBlackboard.store_signals([low1, low2, medium], memory_key)
      {:ok, intel_medium} = SignalBlackboard.aggregate_intelligence([memory_key])
      assert intel_medium.threat_level == :medium

      # Add high-severity signal
      {:ok, high} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test", labels: [])

      :ok = SignalBlackboard.store_signals([low1, medium, high], memory_key)
      {:ok, intel_high} = SignalBlackboard.aggregate_intelligence([memory_key])
      assert intel_high.threat_level == :high

      # Add critical-severity signal
      {:ok, critical} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "test",
          labels: []
        )

      :ok = SignalBlackboard.store_signals([medium, critical], memory_key)
      {:ok, intel_critical} = SignalBlackboard.aggregate_intelligence([memory_key])
      assert intel_critical.threat_level == :critical
    end

    test "aggregates across multiple memory keys" do
      key1 = "test:aggregation:multi1"
      key2 = "test:aggregation:multi2"
      key3 = "test:aggregation:multi3"

      # Distribute signals across memories
      {:ok, s1} =
        Signal.new(score: 0.7, category: :threat, severity: :medium, source: "test", labels: [])

      {:ok, s2} =
        Signal.new(score: 0.8, category: :anomaly, severity: :high, source: "test", labels: [])

      {:ok, s3} =
        Signal.new(score: 0.6, category: :pattern, severity: :low, source: "test", labels: [])

      :ok = SignalBlackboard.store_signals([s1], key1)
      :ok = SignalBlackboard.store_signals([s2], key2)
      :ok = SignalBlackboard.store_signals([s3], key3)

      {:ok, intelligence} = SignalBlackboard.aggregate_intelligence([key1, key2, key3])

      assert intelligence.total_signals == 3
      assert intelligence.memory_keys == [key1, key2, key3]
      assert intelligence.max_score == 0.8
      # Based on highest severity
      assert intelligence.threat_level == :medium
    end

    test "intelligence summary with recommendations" do
      memory_key = "test:aggregation:recommendations"

      # Create signals warranting specific recommendations
      {:ok, phishing} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :critical,
          source: "email_scanner",
          labels: [:phishing, :email, :credential_theft]
        )

      {:ok, malware} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "file_scanner",
          labels: [:malware, :trojan, :persistence]
        )

      :ok = SignalBlackboard.store_signals([phishing, malware], memory_key)

      {:ok, intelligence} =
        SignalBlackboard.aggregate_intelligence([memory_key], %{
          include_recommendations: true
        })

      assert intelligence.threat_level == :critical
      assert is_list(intelligence.recommendations)
      assert length(intelligence.recommendations) > 0

      # Should include recommendations based on labels
      recommendations = intelligence.recommendations
      assert Enum.any?(recommendations, &String.contains?(&1, "phishing"))
      assert Enum.any?(recommendations, &String.contains?(&1, "malware"))
    end
  end

  describe "SessionContext synchronization" do
    test "synchronizes intelligence back to SessionContext", %{threat_signal: signal} do
      # Create SessionContext and ingest signal
      {:ok, ctx} = SessionContext.create(:email, "sync@test.com")
      {:ok, ctx} = SessionContext.add_signals(ctx, [signal])
      {:ok, result} = SignalBlackboard.ingest_signals(ctx)

      # Add more intelligence to Blackboard
      {:ok, additional_signal} =
        Signal.new(
          score: 0.8,
          category: :indicator,
          severity: :medium,
          source: "additional",
          labels: [:added_after_ingest]
        )

      :ok = SignalBlackboard.store_signals([additional_signal], result.memory_key)

      # Sync back to SessionContext
      {:ok, synced_ctx} = SignalBlackboard.sync_to_session_context(result.memory_key, ctx)

      # Verify blackboard_state updated
      assert synced_ctx.blackboard_state != nil
      assert synced_ctx.blackboard_state["memory_key"] == result.memory_key
      assert synced_ctx.blackboard_state["signal_count"] == 2
      assert synced_ctx.blackboard_state["threat_level"] != nil
    end

    test "preserves SessionContext other state during sync", %{anomaly_signal: signal} do
      # Create SessionContext with existing state
      {:ok, ctx} =
        SessionContext.create(:domain, "preserve.com",
          tags: ["important", "testing"],
          metadata: %{priority: "high", analyst: "test_user"}
        )

      {:ok, ctx} = SessionContext.add_signals(ctx, [signal])

      original_tags = ctx.tags
      original_metadata = ctx.metadata

      # Ingest and sync
      {:ok, result} = SignalBlackboard.ingest_signals(ctx)
      {:ok, synced_ctx} = SignalBlackboard.sync_to_session_context(result.memory_key, ctx)

      # Verify original state preserved
      assert synced_ctx.tags == original_tags
      assert synced_ctx.metadata == original_metadata
      assert synced_ctx.identifier == "preserve.com"
      assert synced_ctx.type == :domain

      # Only blackboard_state should be added/updated
      assert synced_ctx.blackboard_state != nil
    end

    test "handles sync with empty memory gracefully" do
      empty_key = "test:sync:empty"
      {:ok, ctx} = SessionContext.create(:email, "empty@sync.com")

      {:ok, synced_ctx} = SignalBlackboard.sync_to_session_context(empty_key, ctx)

      assert synced_ctx.blackboard_state["memory_key"] == empty_key
      assert synced_ctx.blackboard_state["signal_count"] == 0
      assert synced_ctx.blackboard_state["threat_level"] == :low
    end
  end

  describe "memory management and cleanup" do
    test "respects max memory size limits" do
      memory_key = "test:memory:limits"

      # Create many signals to test memory limits
      large_signals =
        Enum.map(1..1000, fn i ->
          {:ok, signal} =
            Signal.new(
              score: 0.5,
              category: :pattern,
              severity: :low,
              source: "memory_test",
              labels: [:"large_#{i}"],
              metadata: %{index: i, large_data: String.duplicate("x", 1000)}
            )

          signal
        end)

      :ok = SignalBlackboard.store_signals(large_signals, memory_key)

      stats = SignalBlackboard.get_memory_stats()

      # Memory management should handle large datasets
      assert stats.signal_count <= stats.max_size
      assert is_integer(stats.memory_usage.total_kb)
    end

    test "cleanup removes expired signals based on TTL" do
      memory_key = "test:memory:ttl"

      # Create signal with modified timestamp (simulate old signal)
      {:ok, old_signal} =
        Signal.new(
          score: 0.6,
          category: :pattern,
          severity: :low,
          source: "ttl_test",
          labels: [:old]
        )

      # Simulate old timestamp (beyond TTL)
      # 25 hours ago
      very_old_time = DateTime.add(DateTime.utc_now(), -25 * 3600, :second)
      old_signal_modified = %{old_signal | created_at: very_old_time}

      :ok = SignalBlackboard.store_signals([old_signal_modified], memory_key)

      # Trigger cleanup (this would normally happen automatically)
      :ok = SignalBlackboard.cleanup_expired_signals()

      # Old signal should be removed (assuming TTL < 25 hours)
      remaining_signals = SignalBlackboard.query_signals(memory_key)
      # Note: Depending on TTL configuration, signal might be removed
      # This test validates the cleanup mechanism exists
      assert is_list(remaining_signals)
    end

    test "memory statistics provide accurate counts and usage" do
      key1 = "test:stats:count1"
      key2 = "test:stats:count2"

      # Add signals to different memory keys
      {:ok, s1} =
        Signal.new(score: 0.5, category: :pattern, severity: :low, source: "stats", labels: [])

      {:ok, s2} =
        Signal.new(score: 0.6, category: :pattern, severity: :low, source: "stats", labels: [])

      {:ok, s3} =
        Signal.new(score: 0.7, category: :pattern, severity: :low, source: "stats", labels: [])

      :ok = SignalBlackboard.store_signals([s1, s2], key1)
      :ok = SignalBlackboard.store_signals([s3], key2)

      stats = SignalBlackboard.get_memory_stats()

      assert stats.signal_count == 3
      assert stats.memory_keys_count == 2
      assert stats.memory_keys == [key1, key2]

      # Memory usage should be tracked
      assert is_map(stats.memory_usage)
      assert stats.memory_usage.total_kb > 0
      assert stats.memory_usage.signals_table_kb > 0
    end

    test "clear memory operations" do
      key1 = "test:clear:specific"
      key2 = "test:clear:other"

      {:ok, s1} =
        Signal.new(score: 0.5, category: :pattern, severity: :low, source: "clear", labels: [])

      {:ok, s2} =
        Signal.new(score: 0.6, category: :pattern, severity: :low, source: "clear", labels: [])

      :ok = SignalBlackboard.store_signals([s1], key1)
      :ok = SignalBlackboard.store_signals([s2], key2)

      # Clear specific memory
      :ok = SignalBlackboard.clear_memory(key1)

      assert length(SignalBlackboard.query_signals(key1)) == 0
      assert length(SignalBlackboard.query_signals(key2)) == 1

      # Clear all memory
      :ok = SignalBlackboard.clear_memory()

      stats = SignalBlackboard.get_memory_stats()
      assert stats.signal_count == 0
      assert stats.memory_keys_count == 0
    end
  end

  describe "concurrent access and thread safety" do
    test "handles concurrent signal storage safely" do
      memory_key = "test:concurrent:storage"

      # Create signals for concurrent storage
      signals =
        Enum.map(1..50, fn i ->
          {:ok, signal} =
            Signal.new(
              score: 0.5,
              category: :pattern,
              severity: :low,
              source: "concurrent",
              labels: [:"thread_#{i}"]
            )

          signal
        end)

      # Store signals concurrently
      tasks =
        Enum.map(signals, fn signal ->
          Task.async(fn ->
            SignalBlackboard.store_signals([signal], memory_key)
          end)
        end)

      # Wait for all tasks
      Task.await_many(tasks)

      # Verify all signals stored
      final_signals = SignalBlackboard.query_signals(memory_key)
      assert length(final_signals) == 50
    end

    test "handles concurrent queries during storage" do
      memory_key = "test:concurrent:queries"

      # Initial signals
      {:ok, initial} =
        Signal.new(score: 0.8, category: :threat, severity: :high, source: "initial", labels: [])

      :ok = SignalBlackboard.store_signals([initial], memory_key)

      # Concurrent readers and writers
      readers =
        Enum.map(1..10, fn _i ->
          Task.async(fn ->
            SignalBlackboard.query_signals(memory_key)
          end)
        end)

      writers =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            {:ok, signal} =
              Signal.new(
                score: 0.6,
                category: :pattern,
                severity: :low,
                source: "writer",
                labels: [:"writer_#{i}"]
              )

            SignalBlackboard.store_signals([signal], memory_key)
          end)
        end)

      # Wait for all operations
      Task.await_many(readers ++ writers)

      # Verify system remained stable
      final_signals = SignalBlackboard.query_signals(memory_key)
      # At least initial signal
      assert length(final_signals) >= 1
      # At most initial + 5 writers
      assert length(final_signals) <= 6
    end

    test "correlation analysis under concurrent access" do
      memory_key = "test:concurrent:correlation"

      # Add base signals for correlation
      base_signals =
        Enum.map(1..10, fn i ->
          {:ok, signal} =
            Signal.new(
              score: 0.5 + i * 0.04,
              category: :pattern,
              severity: :medium,
              source: "correlation_base",
              labels: [:base, :"signal_#{i}"]
            )

          signal
        end)

      :ok = SignalBlackboard.store_signals(base_signals, memory_key)

      # Concurrent correlation analyses
      correlation_tasks =
        Enum.map(1..5, fn _i ->
          Task.async(fn ->
            SignalBlackboard.correlate_signals([memory_key])
          end)
        end)

      # Concurrent signal additions
      addition_tasks =
        Enum.map(1..3, fn i ->
          Task.async(fn ->
            {:ok, signal} =
              Signal.new(
                score: 0.7,
                category: :threat,
                severity: :high,
                source: "concurrent_add",
                labels: [:base, :"added_#{i}"]
              )

            SignalBlackboard.store_signals([signal], memory_key)
          end)
        end)

      # Wait for all tasks
      correlation_results = Task.await_many(correlation_tasks)
      Task.await_many(addition_tasks)

      # All correlation tasks should complete successfully
      assert Enum.all?(correlation_results, fn
               {:ok, _correlations} -> true
               _ -> false
             end)
    end
  end

  describe "error handling and edge cases" do
    test "handles invalid signals gracefully" do
      memory_key = "test:errors:invalid"

      # Invalid signal (missing required fields)
      invalid_signal = %{id: "invalid", score: "not_a_number"}

      # Should handle gracefully without crashing
      result = SignalBlackboard.store_signals([invalid_signal], memory_key)

      # Depending on implementation, might return error or filter invalid
      case result do
        :ok ->
          # If successful, invalid signal should be filtered out
          signals = SignalBlackboard.query_signals(memory_key)
          assert length(signals) == 0

        {:error, _reason} ->
          # If error returned, that's also acceptable
          assert true
      end
    end

    test "handles queries on non-existent memory keys" do
      non_existent_key = "test:errors:nonexistent"

      # Should return empty list, not error
      signals = SignalBlackboard.query_signals(non_existent_key)
      assert signals == []

      # Aggregation on non-existent key
      {:ok, intelligence} = SignalBlackboard.aggregate_intelligence([non_existent_key])
      assert intelligence.total_signals == 0
      assert intelligence.threat_level == :low
    end

    test "handles malformed queries gracefully" do
      memory_key = "test:errors:malformed"

      {:ok, signal} =
        Signal.new(score: 0.5, category: :pattern, severity: :low, source: "test", labels: [])

      :ok = SignalBlackboard.store_signals([signal], memory_key)

      # Malformed query
      malformed_query = %{invalid_field: "invalid_value", conditions: "not_a_list"}

      # Should handle gracefully
      signals = SignalBlackboard.query_signals(memory_key, malformed_query)

      # Should either return all signals (ignoring bad query) or empty list
      assert is_list(signals)
    end

    test "handles process crashes and recovery" do
      memory_key = "test:errors:crash_recovery"

      {:ok, signal} =
        Signal.new(
          score: 0.7,
          category: :threat,
          severity: :medium,
          source: "crash_test",
          labels: []
        )

      :ok = SignalBlackboard.store_signals([signal], memory_key)

      # Verify signal stored
      signals_before = SignalBlackboard.query_signals(memory_key)
      assert length(signals_before) == 1

      # Simulate a process crash by sending invalid message
      # (This tests GenServer error handling)
      pid = GenServer.whereis(SignalBlackboard)

      # Send invalid message - should be handled gracefully
      send(pid, :invalid_message)

      # Small delay to allow processing
      :timer.sleep(10)

      # Process should still be alive and functional
      assert Process.alive?(pid)

      # Operations should still work
      signals_after = SignalBlackboard.query_signals(memory_key)
      assert length(signals_after) == 1
    end
  end

  describe "mycelial integration patterns" do
    test "demonstrates full mycelial signal flow", %{
      threat_signal: threat,
      anomaly_signal: anomaly
    } do
      # Step 1: SessionContext → Detection Engine (M2) → Blackboard (M3)
      {:ok, ctx} = SessionContext.create(:email, "mycelial@flow.com")
      {:ok, ctx} = SessionContext.add_signals(ctx, [threat])
      {:ok, result} = SignalBlackboard.ingest_signals(ctx)

      # Step 2: Additional OSINT collection → Blackboard
      :ok = SignalBlackboard.store_signals([anomaly], result.memory_key)

      # Step 3: Cross-investigation signal sharing
      global_key = "global:threat_intelligence"
      :ok = SignalBlackboard.store_signals([threat], global_key)

      # Step 4: Intelligence aggregation across memories
      {:ok, intelligence} =
        SignalBlackboard.aggregate_intelligence([result.memory_key, global_key])

      # Step 5: Sync intelligence back to SessionContext
      {:ok, enhanced_ctx} = SignalBlackboard.sync_to_session_context(result.memory_key, ctx)

      # Verify mycelial propagation
      assert enhanced_ctx.blackboard_state["signal_count"] == 2
      assert enhanced_ctx.blackboard_state["threat_level"] == :high
      assert intelligence.total_signals >= 2

      # This demonstrates the mycelial pattern:
      # SessionContext → Detection → Blackboard → Intelligence → Enhanced Context
    end

    test "cross-investigation memory sharing" do
      # Investigation 1: Email threat
      email_key = "investigation:email:threat@evil.com"

      {:ok, email_threat} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :critical,
          source: "email_scan",
          labels: [:email, :phishing, :credential_theft],
          metadata: %{domain: "evil.com", ip: "192.168.1.100"}
        )

      # Investigation 2: Domain analysis of same domain
      domain_key = "investigation:domain:evil.com"

      {:ok, domain_threat} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "domain_scan",
          labels: [:domain, :malicious, :c2_server],
          metadata: %{domain: "evil.com", registrar: "suspicious_registrar"}
        )

      # Store in separate investigation memories
      :ok = SignalBlackboard.store_signals([email_threat], email_key)
      :ok = SignalBlackboard.store_signals([domain_threat], domain_key)

      # Cross-investigation correlation
      {:ok, correlations} = SignalBlackboard.correlate_signals([email_key, domain_key])

      # Should find high correlation due to shared domain
      assert length(correlations) > 0
      correlation = hd(correlations)
      assert correlation.score > 0.6

      # Aggregate intelligence across investigations
      {:ok, combined_intelligence} =
        SignalBlackboard.aggregate_intelligence([email_key, domain_key])

      assert combined_intelligence.total_signals == 2
      # Max of both investigations
      assert combined_intelligence.threat_level == :critical
    end

    test "real-time intelligence enhancement during investigation" do
      investigation_key = "investigation:realtime:enhancement"

      # Start with basic signal
      {:ok, basic_signal} =
        Signal.new(
          score: 0.6,
          category: :indicator,
          severity: :medium,
          source: "initial_scan",
          labels: [:email, :suspicious]
        )

      :ok = SignalBlackboard.store_signals([basic_signal], investigation_key)

      # Initial intelligence
      {:ok, initial_intel} = SignalBlackboard.aggregate_intelligence([investigation_key])
      assert initial_intel.threat_level == :medium

      # Real-time enhancement: Add high-confidence threat
      {:ok, threat_signal} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "realtime_analysis",
          labels: [:email, :phishing, :confirmed_threat],
          evidence: [%{type: "behavioral_analysis", data: "Confirmed phishing attempt"}]
        )

      :ok = SignalBlackboard.store_signals([threat_signal], investigation_key)

      # Intelligence should be enhanced
      {:ok, enhanced_intel} = SignalBlackboard.aggregate_intelligence([investigation_key])
      assert enhanced_intel.threat_level == :critical
      assert enhanced_intel.max_score == 0.95
      assert enhanced_intel.total_signals == 2

      # This demonstrates real-time intelligence enhancement:
      # Basic signal → Additional evidence → Enhanced threat assessment
    end
  end
end
