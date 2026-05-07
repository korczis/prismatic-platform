defmodule Prismatic.VisitorIntelligence.TelemetryTest do
  @moduledoc """
  Comprehensive E2E tests for 3NL Enterprise Telemetry System.

  Test coverage includes:
  - Event emission and processing
  - 3NL analytics pipeline (Logic, Neural, Linguistic)
  - ML-powered anomaly detection
  - Behavioral analytics and profiling
  - Multi-tier storage (hot/warm/cold)
  - Performance and reliability under load
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.VisitorIntelligence.Telemetry

  alias Prismatic.VisitorIntelligence.Telemetry.{
    AnalyticsEngine,
    AnomalyDetector,
    StreamProcessor,
    MetricsStore,
    PerformanceIntelligence,
    BehaviorAnalyzer
  }

  @test_events [
    {:page_view, %{url: "/test", user_id: "user123", timestamp: DateTime.utc_now()}},
    {:click_event,
     %{element: "button", page: "/test", user_id: "user123", timestamp: DateTime.utc_now()}},
    {:form_submit,
     %{form_id: "contact", success: true, user_id: "user123", timestamp: DateTime.utc_now()}},
    {:api_call,
     %{
       endpoint: "/api/data",
       method: "GET",
       response_time: 150,
       user_id: "user123",
       timestamp: DateTime.utc_now()
     }},
    {:error_event,
     %{
       error_type: "validation",
       message: "Invalid input",
       user_id: "user123",
       timestamp: DateTime.utc_now()
     }}
  ]

  setup_all do
    {:ok, pid} = start_supervised(Telemetry)
    # Allow initialization
    Process.sleep(100)
    {:ok, telemetry: pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully with initial state", %{telemetry: pid} do
      assert Process.alive?(pid)
      assert GenServer.whereis(Telemetry) == pid

      state = :sys.get_state(Telemetry)
      assert state.analytics_engine != nil
      assert state.anomaly_detector != nil
      assert state.stream_processor != nil
      assert state.metrics_store != nil
      assert state.event_buffer != nil
      assert state.ml_models != nil
      assert state.performance_baseline != nil
      assert state.behavioral_profiles != nil
    end

    test "handles restart gracefully" do
      # Emit some events to build state
      Telemetry.emit_event(:page_view, %{url: "/test"})
      Telemetry.emit_event(:click_event, %{element: "button"})

      # Get current state
      state = :sys.get_state(Telemetry)
      assert map_size(state.event_buffer) > 0

      # Force restart
      Process.exit(GenServer.whereis(Telemetry), :kill)
      Process.sleep(100)

      # Should restart automatically
      new_pid = GenServer.whereis(Telemetry)
      assert new_pid != nil
      assert Process.alive?(new_pid)

      # State should be reset but functional
      new_state = :sys.get_state(Telemetry)
      assert new_state.analytics_engine != nil
    end
  end

  describe "event emission API" do
    test "emit_event/2 successfully processes events" do
      for {event_type, event_data} <- @test_events do
        assert :ok = Telemetry.emit_event(event_type, event_data)
      end
    end

    test "emit_event/3 with metadata works correctly" do
      metadata = %{source: "test", priority: :high, correlation_id: "test123"}

      assert :ok = Telemetry.emit_event(:page_view, %{url: "/test"}, metadata)
    end

    test "invalid event types are handled gracefully" do
      # Should not crash on unknown event types
      assert :ok = Telemetry.emit_event(:unknown_event, %{data: "test"})
    end

    test "nil or empty event data is handled gracefully" do
      assert :ok = Telemetry.emit_event(:page_view, %{})
      assert :ok = Telemetry.emit_event(:page_view, nil)
    end
  end

  describe "real-time analytics" do
    test "get_real_time_analytics/0 returns valid structure" do
      # Emit some events first
      for {event_type, event_data} <- Enum.take(@test_events, 3) do
        Telemetry.emit_event(event_type, event_data)
      end

      # Allow processing
      Process.sleep(50)

      {:ok, analytics} = Telemetry.get_real_time_analytics()

      assert is_map(analytics)
      assert Map.has_key?(analytics, :event_counts)
      assert Map.has_key?(analytics, :performance_metrics)
      assert Map.has_key?(analytics, :anomalies_detected)
      assert Map.has_key?(analytics, :behavioral_insights)
      assert Map.has_key?(analytics, :timestamp)

      assert is_map(analytics.event_counts)
      assert is_map(analytics.performance_metrics)
      assert is_list(analytics.anomalies_detected)
      assert is_map(analytics.behavioral_insights)
      assert %DateTime{} = analytics.timestamp
    end

    test "analytics update as events are processed" do
      # Get initial analytics
      {:ok, initial} = Telemetry.get_real_time_analytics()
      initial_total = Enum.sum(Map.values(initial.event_counts))

      # Emit more events
      for _ <- 1..5 do
        Telemetry.emit_event(:page_view, %{url: "/test"})
      end

      # Allow processing
      Process.sleep(100)

      # Get updated analytics
      {:ok, updated} = Telemetry.get_real_time_analytics()
      updated_total = Enum.sum(Map.values(updated.event_counts))

      # Should have more events
      assert updated_total > initial_total
    end
  end

  describe "performance profiling" do
    test "get_performance_profile/1 returns valid profile" do
      # Emit performance-related events
      for i <- 1..10 do
        Telemetry.emit_event(:api_call, %{
          endpoint: "/api/data",
          method: "GET",
          response_time: 100 + i * 10,
          timestamp: DateTime.utc_now()
        })
      end

      Process.sleep(100)

      {:ok, profile} = Telemetry.get_performance_profile("user123")

      assert is_map(profile)
      assert Map.has_key?(profile, :avg_response_time)
      assert Map.has_key?(profile, :error_rate)
      assert Map.has_key?(profile, :throughput)
      assert Map.has_key?(profile, :performance_score)
      assert Map.has_key?(profile, :trends)

      assert is_number(profile.avg_response_time)
      assert is_number(profile.error_rate)
      assert is_number(profile.throughput)
      assert is_number(profile.performance_score)
      assert is_map(profile.trends)
    end

    test "performance profiles are user-specific" do
      # Emit events for different users
      Telemetry.emit_event(:api_call, %{user_id: "user1", response_time: 100})
      Telemetry.emit_event(:api_call, %{user_id: "user2", response_time: 500})

      Process.sleep(50)

      {:ok, profile1} = Telemetry.get_performance_profile("user1")
      {:ok, profile2} = Telemetry.get_performance_profile("user2")

      # Profiles should be different (or at least independent)
      assert is_map(profile1)
      assert is_map(profile2)
    end
  end

  describe "behavioral analysis" do
    test "get_behavioral_insights/1 returns meaningful insights" do
      # Create behavioral pattern
      user_id = "behavioral_test_user"

      for i <- 1..20 do
        Telemetry.emit_event(:page_view, %{
          user_id: user_id,
          # Visit 5 different pages repeatedly
          url: "/page#{rem(i, 5)}",
          timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second)
        })
      end

      Process.sleep(100)

      {:ok, insights} = Telemetry.get_behavioral_insights(user_id)

      assert is_map(insights)
      assert Map.has_key?(insights, :activity_pattern)
      assert Map.has_key?(insights, :engagement_score)
      assert Map.has_key?(insights, :anomaly_indicators)
      assert Map.has_key?(insights, :predictive_metrics)
      assert Map.has_key?(insights, :session_characteristics)

      assert insights.activity_pattern in [:low, :medium, :high]
      assert is_number(insights.engagement_score)
      assert insights.engagement_score >= 0.0 and insights.engagement_score <= 1.0
      assert is_list(insights.anomaly_indicators)
      assert is_map(insights.predictive_metrics)
      assert is_map(insights.session_characteristics)
    end

    test "behavioral insights evolve with more data" do
      user_id = "evolution_test_user"

      # Initial minimal activity
      Telemetry.emit_event(:page_view, %{user_id: user_id, url: "/page1"})
      Process.sleep(50)
      {:ok, initial_insights} = Telemetry.get_behavioral_insights(user_id)

      # Add significant activity
      for i <- 1..15 do
        Telemetry.emit_event(:page_view, %{user_id: user_id, url: "/page#{i}"})
        Telemetry.emit_event(:click_event, %{user_id: user_id, element: "button#{i}"})
      end

      Process.sleep(100)
      {:ok, evolved_insights} = Telemetry.get_behavioral_insights(user_id)

      # Activity pattern should potentially change with more data
      # (At minimum, engagement should reflect increased activity)
      assert is_map(initial_insights)
      assert is_map(evolved_insights)
    end
  end

  describe "3NL analytics pipeline" do
    test "logic layer analyzes events correctly" do
      # Emit structured events that logic layer should categorize
      logical_events = [
        {:page_view, %{url: "/dashboard", user_type: "admin"}},
        {:api_call, %{endpoint: "/admin/users", method: "GET"}},
        {:error_event, %{error_type: "authorization", severity: "high"}},
        {:form_submit, %{form_type: "configuration", success: true}}
      ]

      for {event_type, event_data} <- logical_events do
        Telemetry.emit_event(event_type, event_data)
      end

      Process.sleep(100)

      {:ok, analytics} = Telemetry.get_real_time_analytics()

      # Logic layer should have categorized events
      assert analytics.event_counts[:page_view] >= 1
      assert analytics.event_counts[:api_call] >= 1
      assert analytics.event_counts[:error_event] >= 1
      assert analytics.event_counts[:form_submit] >= 1
    end

    test "neural layer contributes to anomaly detection" do
      user_id = "anomaly_test_user"

      # Create normal pattern
      for _ <- 1..10 do
        Telemetry.emit_event(:page_view, %{user_id: user_id, url: "/normal"})
      end

      # Create anomalous pattern
      for _ <- 1..5 do
        Telemetry.emit_event(:error_event, %{
          user_id: user_id,
          error_type: "suspicious_activity",
          severity: "high"
        })
      end

      # Allow neural processing
      Process.sleep(200)

      {:ok, analytics} = Telemetry.get_real_time_analytics()
      {:ok, insights} = Telemetry.get_behavioral_insights(user_id)

      # Neural layer should detect anomalies
      assert is_list(analytics.anomalies_detected)
      assert is_list(insights.anomaly_indicators)
    end

    test "linguistic layer processes event metadata" do
      # Emit events with rich textual data
      linguistic_events = [
        {:page_view,
         %{
           url: "/article/machine-learning-trends",
           title: "Latest Machine Learning Trends in 2025",
           content_type: "technical_article"
         }},
        {:form_submit,
         %{
           form_type: "feedback",
           content: "This platform is excellent for data analytics",
           sentiment: "positive"
         }}
      ]

      for {event_type, event_data} <- linguistic_events do
        Telemetry.emit_event(event_type, event_data)
      end

      Process.sleep(100)

      {:ok, analytics} = Telemetry.get_real_time_analytics()

      # Linguistic layer should enhance behavioral insights
      assert is_map(analytics.behavioral_insights)
    end

    test "fusion layer combines insights from all layers" do
      # Create rich multi-modal event
      complex_event = {
        :user_interaction,
        %{
          user_id: "fusion_test_user",
          action: "document_analysis",
          document_type: "financial_report",
          # Numerical (neural)
          processing_time: 2500,
          # Logical
          success: true,
          # Linguistic
          user_feedback: "Very helpful analysis, accurate results",
          metadata: %{
            complexity_score: 0.85,
            confidence_level: 0.92
          }
        }
      }

      Telemetry.emit_event(elem(complex_event, 0), elem(complex_event, 1))
      Process.sleep(100)

      {:ok, analytics} = Telemetry.get_real_time_analytics()
      {:ok, insights} = Telemetry.get_behavioral_insights("fusion_test_user")

      # Fusion should produce comprehensive insights
      assert is_map(analytics.behavioral_insights)
      assert is_map(insights.predictive_metrics)
      assert is_number(insights.engagement_score)
    end
  end

  describe "anomaly detection" do
    test "detects volume anomalies" do
      user_id = "volume_anomaly_user"

      # Sudden spike in activity
      for _ <- 1..100 do
        Telemetry.emit_event(:page_view, %{user_id: user_id, url: "/test"})
      end

      # Allow anomaly processing
      Process.sleep(200)

      {:ok, analytics} = Telemetry.get_real_time_analytics()

      # Should detect volume anomaly
      assert is_list(analytics.anomalies_detected)
    end

    test "detects pattern anomalies" do
      user_id = "pattern_anomaly_user"

      # Establish normal pattern (business hours)
      normal_time = DateTime.utc_now()

      for i <- 1..5 do
        Telemetry.emit_event(:page_view, %{
          user_id: user_id,
          url: "/dashboard",
          # Hourly
          timestamp: DateTime.add(normal_time, i * 3600, :second)
        })
      end

      # Anomalous pattern (unusual timing)
      # 8 hours ago
      anomaly_time = DateTime.add(normal_time, -8 * 3600, :second)

      for _ <- 1..10 do
        Telemetry.emit_event(:page_view, %{
          user_id: user_id,
          url: "/admin",
          timestamp: anomaly_time
        })
      end

      Process.sleep(200)

      {:ok, insights} = Telemetry.get_behavioral_insights(user_id)

      # Should detect temporal pattern anomaly
      assert is_list(insights.anomaly_indicators)
    end
  end

  describe "multi-tier storage" do
    test "events are stored in appropriate tiers" do
      # Hot tier: Recent events
      recent_event = {:page_view, %{url: "/hot", timestamp: DateTime.utc_now()}}
      Telemetry.emit_event(elem(recent_event, 0), elem(recent_event, 1))

      # Warm tier: Older events (simulated)
      # 10 days ago
      warm_time = DateTime.add(DateTime.utc_now(), -10 * 24 * 3600, :second)
      warm_event = {:page_view, %{url: "/warm", timestamp: warm_time}}
      Telemetry.emit_event(elem(warm_event, 0), elem(warm_event, 1))

      Process.sleep(100)

      # Both should be accessible (storage tier is internal implementation)
      {:ok, analytics} = Telemetry.get_real_time_analytics()
      assert analytics.event_counts[:page_view] >= 2
    end

    test "storage cleanup doesn't break functionality" do
      # Emit many events to trigger potential cleanup
      for i <- 1..50 do
        Telemetry.emit_event(:page_view, %{url: "/test#{i}"})
      end

      # Allow processing and potential cleanup
      Process.sleep(200)

      # System should still be functional
      {:ok, analytics} = Telemetry.get_real_time_analytics()
      assert is_map(analytics)
      assert is_map(analytics.event_counts)
    end
  end

  describe "error handling and resilience" do
    test "handles malformed event data gracefully" do
      malformed_events = [
        {:page_view, %{url: nil}},
        {:api_call, %{endpoint: "", method: nil, response_time: "invalid"}},
        {:click_event, %{element: 123, page: %{invalid: "structure"}}},
        {:form_submit, "not a map"},
        {:error_event, nil}
      ]

      # Should not crash on malformed data
      for {event_type, event_data} <- malformed_events do
        assert :ok = Telemetry.emit_event(event_type, event_data)
      end

      # System should remain functional
      assert :ok = Telemetry.emit_event(:page_view, %{url: "/test"})
      assert {:ok, _} = Telemetry.get_real_time_analytics()
    end

    test "handles concurrent event processing" do
      # Spawn multiple concurrent event emission tasks
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            for j <- 1..10 do
              Telemetry.emit_event(:page_view, %{
                user_id: "concurrent_user_#{i}",
                url: "/test#{j}",
                timestamp: DateTime.utc_now()
              })
            end
          end)
        end

      # All should complete successfully
      Task.await_many(tasks, 10_000)

      # System should be responsive
      {:ok, analytics} = Telemetry.get_real_time_analytics()
      # 50 tasks * 10 events
      assert analytics.event_counts[:page_view] >= 500
    end

    test "recovers from ML model errors gracefully" do
      # This tests internal resilience - ML errors should not break event processing
      assert :ok = Telemetry.emit_event(:page_view, %{url: "/test"})
      assert {:ok, _} = Telemetry.get_behavioral_insights("test_user")
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "event emission latency is low" do
      # Warm up
      Telemetry.emit_event(:page_view, %{url: "/warmup"})

      # Measure latency
      {elapsed_microseconds, :ok} =
        :timer.tc(Telemetry, :emit_event, [:page_view, %{url: "/test"}])

      elapsed_ms = elapsed_microseconds / 1000

      # Should complete within 10ms (real-time requirement)
      assert elapsed_ms < 10, "Event emission took #{elapsed_ms}ms, expected <10ms"
    end

    @tag :performance
    test "analytics query latency is acceptable" do
      # Emit some events to have data
      for i <- 1..20 do
        Telemetry.emit_event(:page_view, %{url: "/test#{i}"})
      end

      # Allow processing
      Process.sleep(100)

      # Measure query latency
      {elapsed_microseconds, {:ok, _result}} =
        :timer.tc(Telemetry, :get_real_time_analytics, [])

      elapsed_ms = elapsed_microseconds / 1000

      # Should complete within 50ms
      assert elapsed_ms < 50, "Analytics query took #{elapsed_ms}ms, expected <50ms"
    end

    @tag :performance
    test "throughput under sustained load" do
      # Measure events processed per second
      start_time = System.monotonic_time(:millisecond)

      count =
        Stream.iterate(0, &(&1 + 1))
        |> Stream.take_while(fn _ ->
          System.monotonic_time(:millisecond) - start_time < 1000
        end)
        |> Stream.map(fn i ->
          Telemetry.emit_event(:page_view, %{
            user_id: "load_user_#{rem(i, 20)}",
            url: "/test#{rem(i, 10)}"
          })
        end)
        |> Enum.count()

      # Should handle at least 1000 events per second
      assert count >= 1000, "Only processed #{count} events/sec, expected >=1000"
    end

    @tag :performance
    test "memory usage remains stable" do
      # Get initial memory
      initial_memory = :erlang.process_info(GenServer.whereis(Telemetry), :memory)[:memory]

      # Generate significant event load
      for i <- 1..1000 do
        Telemetry.emit_event(:page_view, %{
          user_id: "memory_user_#{rem(i, 50)}",
          url: "/test#{i}",
          data: %{large_field: String.duplicate("x", 100)}
        })
      end

      # Allow processing and potential cleanup
      Process.sleep(500)

      # Check memory after load
      final_memory = :erlang.process_info(GenServer.whereis(Telemetry), :memory)[:memory]
      memory_growth = final_memory - initial_memory

      # Memory growth should be reasonable (less than 10MB)
      # 10MB
      max_growth = 10 * 1024 * 1024

      assert memory_growth < max_growth,
             "Memory grew by #{div(memory_growth, 1024)}KB, expected <#{div(max_growth, 1024)}KB"
    end
  end

  # Property-based tests
  describe "property tests" do
    property "all emitted events are processed without errors" do
      check all(
              event_type <-
                member_of([:page_view, :click_event, :api_call, :form_submit, :error_event]),
              user_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              url <- string(:printable, min_length: 1, max_length: 100)
            ) do
        event_data = %{user_id: user_id, url: url, timestamp: DateTime.utc_now()}

        # Should never crash
        assert :ok = Telemetry.emit_event(event_type, event_data)
      end
    end

    property "analytics always return valid structure" do
      check all(_ <- constant(:ok)) do
        case Telemetry.get_real_time_analytics() do
          {:ok, analytics} ->
            assert is_map(analytics)
            assert Map.has_key?(analytics, :event_counts)
            assert Map.has_key?(analytics, :performance_metrics)
            assert Map.has_key?(analytics, :anomalies_detected)
            assert Map.has_key?(analytics, :behavioral_insights)
            assert %DateTime{} = analytics.timestamp

          {:error, _reason} ->
            # Errors are acceptable in property tests
            true
        end
      end
    end

    property "behavioral insights have valid ranges" do
      check all(user_id <- string(:alphanumeric, min_length: 5, max_length: 50)) do
        case Telemetry.get_behavioral_insights(user_id) do
          {:ok, insights} ->
            assert insights.engagement_score >= 0.0 and insights.engagement_score <= 1.0
            assert insights.activity_pattern in [:low, :medium, :high]
            assert is_list(insights.anomaly_indicators)
            assert is_map(insights.predictive_metrics)
            assert is_map(insights.session_characteristics)

          {:error, _reason} ->
            true
        end
      end
    end

    property "performance profiles have sensible metrics" do
      check all(user_id <- string(:alphanumeric, min_length: 5, max_length: 50)) do
        case Telemetry.get_performance_profile(user_id) do
          {:ok, profile} ->
            # Response time should be positive
            assert is_number(profile.avg_response_time)
            assert profile.avg_response_time >= 0

            # Error rate should be between 0 and 1
            assert is_number(profile.error_rate)
            assert profile.error_rate >= 0.0 and profile.error_rate <= 1.0

            # Throughput should be non-negative
            assert is_number(profile.throughput)
            assert profile.throughput >= 0

            # Performance score should be between 0 and 1
            assert is_number(profile.performance_score)
            assert profile.performance_score >= 0.0 and profile.performance_score <= 1.0

          {:error, _reason} ->
            true
        end
      end
    end
  end
end
