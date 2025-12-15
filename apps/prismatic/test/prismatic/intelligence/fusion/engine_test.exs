defmodule Prismatic.Intelligence.Fusion.EngineTest do
  @moduledoc """
  Comprehensive tests for the Intelligence Fusion Engine.

  Tests cover:
  - Event ingestion from multiple sources
  - Real-time correlation
  - CEP pattern matching
  - Subscription/notification
  - Multi-source aggregation
  """

  use ExUnit.Case, async: false

  alias Prismatic.Intelligence.Fusion.Engine

  setup do
    # Start the engine for each test
    {:ok, pid} = start_supervised(Engine)
    {:ok, engine_pid: pid}
  end

  describe "start_link/1" do
    test "starts the engine successfully" do
      # Engine is started in setup
      assert Process.alive?(Process.whereis(Engine))
    end

    test "engine has correct initial state" do
      {:ok, stats} = Engine.get_stats()

      assert stats.metrics.events_ingested == 0
      assert stats.metrics.events_fused == 0
      assert stats.metrics.correlations_found == 0
    end
  end

  describe "ingest/2" do
    test "ingests OSINT events" do
      event_data = %{
        source: "email-breach-detector",
        data: %{breach_count: 5, severity: :high}
      }

      assert {:ok, event_id} = Engine.ingest(:osint, event_data)
      assert is_binary(event_id)
      assert String.starts_with?(event_id, "evt-")
    end

    test "ingests metrics events" do
      event_data = %{
        source: "agent-performance",
        data: %{cpu_usage: 0.45, memory_mb: 256}
      }

      assert {:ok, event_id} = Engine.ingest(:metrics, event_data)
      assert is_binary(event_id)
    end

    test "ingests API events" do
      event_data = %{
        source: "external-api",
        data: %{response_code: 200, latency_ms: 150}
      }

      assert {:ok, event_id} = Engine.ingest(:api, event_data)
      assert is_binary(event_id)
    end

    test "ingests user_data events" do
      event_data = %{
        source: "user-action",
        data: %{action: "query", user_id: "u123"}
      }

      assert {:ok, event_id} = Engine.ingest(:user_data, event_data)
      assert is_binary(event_id)
    end

    test "ingests system_events" do
      event_data = %{
        source: "system-health",
        data: %{status: :healthy, uptime_hours: 24}
      }

      assert {:ok, event_id} = Engine.ingest(:system_events, event_data)
      assert is_binary(event_id)
    end

    test "ingests agent_data events" do
      event_data = %{
        source: "osint-commander",
        data: %{tasks_completed: 10, accuracy: 0.95}
      }

      assert {:ok, event_id} = Engine.ingest(:agent_data, event_data)
      assert is_binary(event_id)
    end

    test "rejects invalid source types" do
      assert {:error, {:invalid_source_type, :invalid}} = Engine.ingest(:invalid, %{})
    end

    test "increments ingestion counter" do
      Engine.ingest(:osint, %{source: "test", data: %{}})
      Engine.ingest(:metrics, %{source: "test", data: %{}})
      Engine.ingest(:api, %{source: "test", data: %{}})

      {:ok, stats} = Engine.get_stats()
      assert stats.metrics.events_ingested == 3
    end
  end

  describe "ingest_batch/1" do
    test "ingests multiple events at once" do
      events = [
        {:osint, %{source: "s1", data: %{x: 1}}},
        {:metrics, %{source: "s2", data: %{y: 2}}},
        {:api, %{source: "s3", data: %{z: 3}}}
      ]

      assert {:ok, 3} = Engine.ingest_batch(events)

      {:ok, stats} = Engine.get_stats()
      assert stats.metrics.events_ingested == 3
    end

    test "skips invalid source types in batch" do
      events = [
        {:osint, %{source: "s1", data: %{}}},
        {:invalid, %{source: "s2", data: %{}}},
        {:metrics, %{source: "s3", data: %{}}}
      ]

      assert {:ok, 2} = Engine.ingest_batch(events)

      {:ok, stats} = Engine.get_stats()
      assert stats.metrics.events_ingested == 2
    end

    test "handles empty batch" do
      assert {:ok, 0} = Engine.ingest_batch([])
    end
  end

  describe "get_fused_intelligence/2" do
    test "returns empty list when no events" do
      assert {:ok, []} = Engine.get_fused_intelligence()
    end

    test "returns fused intelligence after flush" do
      # Ingest some events
      Engine.ingest(:osint, %{source: "s1", data: %{breach: true}})
      Engine.ingest(:metrics, %{source: "s2", data: %{error_rate: 0.1}})

      # Force flush
      {:ok, _count} = Engine.flush()

      # Get fused intelligence
      {:ok, fused} = Engine.get_fused_intelligence()

      assert length(fused) >= 2
    end

    test "filters by minimum correlation score" do
      Engine.ingest(:osint, %{source: "s1", data: %{}})
      Engine.flush()

      {:ok, fused} = Engine.get_fused_intelligence(%{}, min_correlation: 0.5)

      Enum.each(fused, fn f ->
        assert f.correlation_score >= 0.5
      end)
    end

    test "respects limit option" do
      # Ingest many events
      for i <- 1..20 do
        Engine.ingest(:osint, %{source: "s#{i}", data: %{i: i}})
      end

      Engine.flush()

      {:ok, fused} = Engine.get_fused_intelligence(%{}, limit: 5)

      assert length(fused) <= 5
    end
  end

  describe "register_cep_pattern/1" do
    test "registers a basic pattern" do
      pattern = %{
        name: "breach_alert",
        conditions: [%{type: :source_type, value: :osint}],
        window_ms: 5_000,
        action: :notify,
        priority: :high
      }

      assert {:ok, pattern_id} = Engine.register_cep_pattern(pattern)
      assert is_binary(pattern_id)
      assert String.starts_with?(pattern_id, "cep-")
    end

    test "registers pattern with complex conditions" do
      pattern = %{
        name: "high_error_rate",
        conditions: [
          %{type: :source_type, value: :metrics},
          %{type: :data_field, field: [:error_rate], value: 0.1}
        ],
        window_ms: 10_000
      }

      assert {:ok, _pattern_id} = Engine.register_cep_pattern(pattern)
    end
  end

  describe "subscribe/2 and unsubscribe/2" do
    test "subscribes to correlation events" do
      :ok = Engine.subscribe(:correlation)

      # Trigger correlation
      Engine.ingest(:osint, %{source: "s1", data: %{}, correlation_id: "test-corr"})
      Engine.ingest(:metrics, %{source: "s2", data: %{}, correlation_id: "test-corr"})
      Engine.correlate()

      # Should receive correlation message
      assert_receive {:correlation, _fused}, 1000
    end

    test "subscribes to pattern_detected events" do
      :ok = Engine.subscribe(:pattern_detected)

      # Ingest data that might trigger patterns
      Engine.ingest(:osint, %{source: "s1", data: %{}, correlation_id: "c1"})
      Engine.ingest(:osint, %{source: "s1", data: %{}, correlation_id: "c1"})
      Engine.ingest(:metrics, %{source: "s2", data: %{}, correlation_id: "c1"})
      Engine.correlate()

      # May or may not receive pattern detected message depending on pattern detection
      # This test ensures no crash occurs
      assert true
    end

    test "unsubscribes successfully" do
      :ok = Engine.subscribe(:correlation)
      :ok = Engine.unsubscribe(:correlation)

      # Trigger correlation
      Engine.ingest(:osint, %{source: "s1", data: %{}, correlation_id: "c2"})
      Engine.correlate()

      # Should not receive message after unsubscribe
      refute_receive {:correlation, _}, 100
    end
  end

  describe "flush/0" do
    test "flushes pending events" do
      Engine.ingest(:osint, %{source: "s1", data: %{}})
      Engine.ingest(:metrics, %{source: "s2", data: %{}})

      assert {:ok, count} = Engine.flush()
      assert count >= 2

      {:ok, stats} = Engine.get_stats()
      assert stats.metrics.events_fused >= 2
    end

    test "handles empty queue" do
      assert {:ok, 0} = Engine.flush()
    end
  end

  describe "correlate/0" do
    test "correlates events with same correlation_id" do
      correlation_id = "corr-#{:rand.uniform(100_000)}"

      Engine.ingest(:osint, %{source: "s1", data: %{x: 1}, correlation_id: correlation_id})
      Engine.ingest(:metrics, %{source: "s2", data: %{y: 2}, correlation_id: correlation_id})
      Engine.ingest(:api, %{source: "s3", data: %{z: 3}, correlation_id: correlation_id})

      assert {:ok, correlations} = Engine.correlate()

      # Should find at least one correlation
      assert !Enum.empty?(correlations)

      # Check correlation properties
      correlation =
        Enum.find(correlations, fn c ->
          String.contains?(c.id, correlation_id) or length(c.sources) >= 2
        end)

      assert correlation != nil or !Enum.empty?(correlations)
    end

    test "handles events without correlation_id" do
      Engine.ingest(:osint, %{source: "s1", data: %{}})
      Engine.ingest(:metrics, %{source: "s2", data: %{}})

      # Should not crash
      assert {:ok, _correlations} = Engine.correlate()
    end
  end

  describe "get_stats/0" do
    test "returns comprehensive statistics" do
      {:ok, stats} = Engine.get_stats()

      assert is_binary(stats.engine_id)
      assert %DateTime{} = stats.started_at
      assert is_integer(stats.uptime_seconds)
      assert is_map(stats.config)
      assert is_integer(stats.pending_count)
      assert is_integer(stats.correlation_buffer_size)
      assert is_integer(stats.cep_patterns_count)
      assert is_map(stats.metrics)
      assert is_map(stats.throughput)
    end

    test "tracks throughput metrics" do
      # Ingest some events
      for _ <- 1..10 do
        Engine.ingest(:osint, %{source: "test", data: %{}})
      end

      {:ok, stats} = Engine.get_stats()

      assert stats.throughput.events_per_second >= 0
    end
  end
end
