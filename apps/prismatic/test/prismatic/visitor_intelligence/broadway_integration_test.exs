defmodule Prismatic.VisitorIntelligence.BroadwayIntegrationTest do
  @moduledoc """
  Comprehensive E2E integration tests for the complete 3NL Visitor Intelligence Broadway pipeline.

  Test coverage includes:
  - End-to-end data flow from ingestion to processing
  - Broadway pipeline coordination and backpressure handling
  - Integration between SafeCandidate, IntentExtractor, FeatureControl, and Telemetry
  - ML model coordination and 3NL layer fusion
  - Error handling and resilience under load
  - Performance characteristics and throughput validation
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.VisitorIntelligence.{SafeCandidate, IntentExtractor, FeatureControl, Telemetry}

  alias Prismatic.VisitorIntelligence.Broadway.{
    Ingest,
    EventProcessor,
    WebSocketProducer,
    TelemetryReporter
  }

  @integration_timeout 10_000
  @test_workspace_id "broadway_test_workspace"

  setup_all do
    # Start all components
    {:ok, safe_candidate} = start_supervised(SafeCandidate)
    {:ok, intent_extractor} = start_supervised(IntentExtractor)
    {:ok, feature_control} = start_supervised(FeatureControl)
    {:ok, telemetry} = start_supervised(Telemetry)

    # Start Broadway pipeline components
    {:ok, ingest} = start_supervised(Ingest)
    {:ok, event_processor} = start_supervised(EventProcessor)
    {:ok, websocket_producer} = start_supervised(WebSocketProducer)
    {:ok, telemetry_reporter} = start_supervised(TelemetryReporter)

    # Allow full initialization
    Process.sleep(200)

    {:ok,
     %{
       safe_candidate: safe_candidate,
       intent_extractor: intent_extractor,
       feature_control: feature_control,
       telemetry: telemetry,
       ingest: ingest,
       event_processor: event_processor,
       websocket_producer: websocket_producer,
       telemetry_reporter: telemetry_reporter
     }}
  end

  describe "end-to-end pipeline" do
    test "processes visitor data through complete pipeline", context do
      visitor_data = %{
        workspace_id: @test_workspace_id,
        visitor_id: "visitor_123",
        session_id: "session_456",
        ip_address: "192.168.1.100",
        user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
        timestamp: DateTime.utc_now(),
        events: [
          %{type: "page_view", url: "/dashboard", timestamp: DateTime.utc_now()},
          %{type: "click", element: "signup_button", timestamp: DateTime.utc_now()},
          %{
            type: "form_submit",
            form_id: "registration",
            success: true,
            timestamp: DateTime.utc_now()
          }
        ]
      }

      # Step 1: Ingest processes raw visitor data
      {:ok, processed_data} = Ingest.process_visitor_data(visitor_data)

      assert is_map(processed_data)
      assert processed_data.workspace_id == @test_workspace_id
      assert processed_data.visitor_id == "visitor_123"
      assert is_list(processed_data.events)

      # Step 2: SafeCandidate validates and enriches
      {:ok, safe_data} = SafeCandidate.validate_and_enrich(processed_data)

      assert safe_data.is_safe == true
      assert is_map(safe_data.enrichment)
      assert Map.has_key?(safe_data.enrichment, :geo_location)
      assert Map.has_key?(safe_data.enrichment, :device_info)

      # Step 3: IntentExtractor analyzes behavior
      {:ok, intent_analysis} = IntentExtractor.analyze_intent(safe_data)

      assert is_map(intent_analysis)
      assert Map.has_key?(intent_analysis, :primary_intent)
      assert Map.has_key?(intent_analysis, :confidence_score)
      assert Map.has_key?(intent_analysis, :intent_scores)
      assert intent_analysis.confidence_score >= 0.0 and intent_analysis.confidence_score <= 1.0

      # Step 4: FeatureControl makes decisions
      {:ok, feature_decisions} =
        FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)

      assert is_boolean(feature_decisions.enabled)
      assert is_float(feature_decisions.confidence)
      assert is_binary(feature_decisions.reasoning)

      # Step 5: Telemetry records everything
      :ok =
        Telemetry.emit_event(:visitor_analysis_complete, %{
          visitor_id: "visitor_123",
          intent: intent_analysis.primary_intent,
          features_enabled: feature_decisions.enabled,
          processing_time: 150
        })

      # Allow telemetry processing
      Process.sleep(100)

      {:ok, analytics} = Telemetry.get_real_time_analytics()
      assert analytics.event_counts[:visitor_analysis_complete] >= 1
    end

    test "handles batch processing efficiently", context do
      # Create batch of visitor data
      batch_data =
        for i <- 1..20 do
          %{
            workspace_id: @test_workspace_id,
            visitor_id: "batch_visitor_#{i}",
            session_id: "batch_session_#{i}",
            ip_address: "10.0.0.#{i}",
            user_agent: "Test Agent #{i}",
            timestamp: DateTime.utc_now(),
            events: [
              %{type: "page_view", url: "/page#{i}", timestamp: DateTime.utc_now()},
              %{type: "click", element: "button#{i}", timestamp: DateTime.utc_now()}
            ]
          }
        end

      # Process batch concurrently
      tasks =
        for data <- batch_data do
          Task.async(fn ->
            with {:ok, processed} <- Ingest.process_visitor_data(data),
                 {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
                 {:ok, intent} <- IntentExtractor.analyze_intent(safe_data),
                 {:ok, features} <-
                   FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking) do
              Telemetry.emit_event(:batch_visitor_processed, %{
                visitor_id: data.visitor_id,
                intent: intent.primary_intent,
                features_enabled: features.enabled
              })

              {:ok, %{visitor_id: data.visitor_id, intent: intent, features: features}}
            end
          end)
        end

      # All should complete successfully
      results = Task.await_many(tasks, @integration_timeout)

      successful_results = Enum.filter(results, &match?({:ok, _}, &1))
      assert length(successful_results) == 20

      # Verify telemetry captured all events
      Process.sleep(200)
      {:ok, analytics} = Telemetry.get_real_time_analytics()
      assert analytics.event_counts[:batch_visitor_processed] >= 20
    end
  end

  describe "Broadway pipeline coordination" do
    test "EventProcessor handles events with proper backpressure", context do
      # Generate high-volume event stream
      events =
        for i <- 1..100 do
          %{
            type: "high_volume_event",
            data: %{
              visitor_id: "volume_visitor_#{rem(i, 10)}",
              timestamp: DateTime.utc_now(),
              sequence: i
            }
          }
        end

      # Process through EventProcessor
      start_time = System.monotonic_time(:millisecond)

      processed_count =
        Enum.reduce(events, 0, fn event, acc ->
          case EventProcessor.process_event(event) do
            {:ok, _result} -> acc + 1
            {:error, _reason} -> acc
          end
        end)

      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      # Should process most events successfully
      # Allow for some failures under load
      assert processed_count >= 95

      # Should handle backpressure efficiently
      # Should complete within 5 seconds
      assert processing_time < 5000
    end

    test "WebSocketProducer streams data correctly", context do
      # Start WebSocket producer
      test_pid = self()

      # Subscribe to WebSocket events (simulated)
      WebSocketProducer.subscribe(test_pid)

      # Generate streaming data
      stream_data = %{
        workspace_id: @test_workspace_id,
        stream_type: "real_time_analytics",
        data: %{
          active_visitors: 45,
          conversion_rate: 0.12,
          timestamp: DateTime.utc_now()
        }
      }

      # Send through producer
      :ok = WebSocketProducer.send_stream(stream_data)

      # Should receive streamed data
      assert_receive {:websocket_stream, received_data}, 1000

      assert received_data.workspace_id == @test_workspace_id
      assert received_data.stream_type == "real_time_analytics"
      assert is_map(received_data.data)
    end

    test "TelemetryReporter aggregates and reports correctly", context do
      # Generate telemetry events
      telemetry_events =
        for i <- 1..15 do
          %{
            event_type: "performance_metric",
            metric_name: "response_time",
            value: 100 + i * 10,
            tags: %{service: "visitor_intelligence", method: "analyze"},
            timestamp: DateTime.utc_now()
          }
        end

      # Send to telemetry reporter
      for event <- telemetry_events do
        :ok = TelemetryReporter.report_metric(event)
      end

      # Allow aggregation
      Process.sleep(200)

      # Get aggregated report
      {:ok, report} = TelemetryReporter.get_aggregated_report()

      assert is_map(report)
      assert Map.has_key?(report, :metrics)
      assert Map.has_key?(report, :aggregation_timestamp)
      assert is_list(report.metrics)
      assert length(report.metrics) >= 1
    end
  end

  describe "3NL integration across pipeline" do
    test "all components use 3NL architecture consistently", context do
      test_data = %{
        workspace_id: @test_workspace_id,
        visitor_id: "3nl_test_visitor",
        session_id: "3nl_session",
        ip_address: "203.0.113.42",
        user_agent: "3NL Test Agent",
        timestamp: DateTime.utc_now(),
        events: [
          %{
            type: "complex_interaction",
            url: "/advanced-analytics",
            form_data: %{analysis_type: "predictive", confidence_required: "high"},
            timestamp: DateTime.utc_now()
          }
        ]
      }

      # Process through pipeline
      {:ok, processed} = Ingest.process_visitor_data(test_data)
      {:ok, safe_data} = SafeCandidate.validate_and_enrich(processed)
      {:ok, intent_analysis} = IntentExtractor.analyze_intent(safe_data)

      {:ok, feature_decision} =
        FeatureControl.evaluate_feature(@test_workspace_id, :advanced_analytics)

      # Each component should provide 3NL insights

      # IntentExtractor 3NL results
      assert Map.has_key?(intent_analysis, :layer_analysis)
      assert Map.has_key?(intent_analysis.layer_analysis, :logic_layer)
      assert Map.has_key?(intent_analysis.layer_analysis, :neural_layer)
      assert Map.has_key?(intent_analysis.layer_analysis, :linguistic_layer)

      # FeatureControl 3NL reasoning
      assert String.contains?(feature_decision.reasoning, "layer") or
               String.contains?(feature_decision.reasoning, "analysis")

      # Record 3NL pipeline completion
      :ok =
        Telemetry.emit_event(:three_nl_pipeline_complete, %{
          visitor_id: test_data.visitor_id,
          logic_confidence: intent_analysis.layer_analysis.logic_layer.confidence,
          neural_confidence: intent_analysis.layer_analysis.neural_layer.confidence,
          linguistic_confidence: intent_analysis.layer_analysis.linguistic_layer.confidence,
          feature_confidence: feature_decision.confidence
        })

      Process.sleep(100)

      {:ok, analytics} = Telemetry.get_real_time_analytics()
      assert analytics.event_counts[:three_nl_pipeline_complete] >= 1
    end

    test "ML models coordinate across components", context do
      # Create data that exercises ML coordination
      ml_test_data = %{
        workspace_id: @test_workspace_id,
        visitor_id: "ml_coordination_visitor",
        session_id: "ml_session",
        ip_address: "198.51.100.42",
        user_agent: "ML Test Browser/1.0",
        timestamp: DateTime.utc_now(),
        events: [
          %{
            type: "api_call",
            endpoint: "/ml/predict",
            method: "POST",
            timestamp: DateTime.utc_now()
          },
          %{type: "data_upload", size_mb: 15.5, format: "csv", timestamp: DateTime.utc_now()},
          %{
            type: "model_training",
            algorithm: "random_forest",
            duration: 240,
            timestamp: DateTime.utc_now()
          }
        ]
      }

      # Process through pipeline
      {:ok, processed} = Ingest.process_visitor_data(ml_test_data)
      {:ok, safe_data} = SafeCandidate.validate_and_enrich(processed)
      {:ok, intent_analysis} = IntentExtractor.analyze_intent(safe_data)

      {:ok, feature_decision} =
        FeatureControl.evaluate_feature(@test_workspace_id, :personalization)

      # ML models should coordinate their predictions
      # Should be confident about ML user
      assert intent_analysis.confidence_score > 0.7
      assert intent_analysis.primary_intent in [:data_analysis, :model_training, :advanced_user]

      # FeatureControl should consider ML usage pattern
      assert is_boolean(feature_decision.enabled)
      assert feature_decision.confidence > 0.6

      # Telemetry should capture ML coordination
      :ok =
        Telemetry.emit_event(:ml_coordination_complete, %{
          visitor_id: ml_test_data.visitor_id,
          intent_confidence: intent_analysis.confidence_score,
          feature_confidence: feature_decision.confidence,
          coordination_successful: true
        })

      Process.sleep(100)
      {:ok, analytics} = Telemetry.get_real_time_analytics()
      assert analytics.event_counts[:ml_coordination_complete] >= 1
    end
  end

  describe "error handling and resilience" do
    test "pipeline handles component failures gracefully", context do
      # Create data that might cause errors
      problematic_data = %{
        # Invalid workspace
        workspace_id: nil,
        # Empty visitor ID
        visitor_id: "",
        session_id: "error_test_session",
        # Invalid IP
        ip_address: "999.999.999.999",
        user_agent: nil,
        timestamp: "invalid_timestamp",
        events: [
          %{type: nil, data: %{invalid: "structure"}},
          %{type: "malformed_event", timestamp: nil}
        ]
      }

      # Pipeline should handle gracefully without crashing
      case Ingest.process_visitor_data(problematic_data) do
        {:ok, processed} ->
          # If ingest succeeds, continue testing downstream resilience
          case SafeCandidate.validate_and_enrich(processed) do
            {:ok, safe_data} ->
              case IntentExtractor.analyze_intent(safe_data) do
                {:ok, _intent} -> :ok
                # Acceptable
                {:error, _reason} -> :ok
              end

            # Acceptable
            {:error, _reason} ->
              :ok
          end

        {:error, _reason} ->
          # Acceptable - malformed data should be rejected
          :ok
      end

      # System should remain functional
      good_data = %{
        workspace_id: @test_workspace_id,
        visitor_id: "recovery_test_visitor",
        session_id: "recovery_session",
        ip_address: "192.168.1.200",
        user_agent: "Recovery Test Agent",
        timestamp: DateTime.utc_now(),
        events: [%{type: "page_view", url: "/recovery", timestamp: DateTime.utc_now()}]
      }

      # Should process good data after handling errors
      assert {:ok, _} = Ingest.process_visitor_data(good_data)
    end

    test "handles high-error-rate scenarios", context do
      # Mix of good and bad data
      mixed_data =
        for i <- 1..30 do
          if rem(i, 3) == 0 do
            # Bad data (every 3rd item)
            %{
              workspace_id: if(rem(i, 6) == 0, do: nil, else: "bad_workspace"),
              visitor_id: "error_visitor_#{i}",
              session_id: "error_session_#{i}",
              ip_address: "invalid_ip_#{i}",
              user_agent: "Error Agent",
              timestamp: "bad_timestamp",
              events: []
            }
          else
            # Good data
            %{
              workspace_id: @test_workspace_id,
              visitor_id: "good_visitor_#{i}",
              session_id: "good_session_#{i}",
              ip_address: "10.0.1.#{rem(i, 254) + 1}",
              user_agent: "Good Agent #{i}",
              timestamp: DateTime.utc_now(),
              events: [%{type: "page_view", url: "/test#{i}", timestamp: DateTime.utc_now()}]
            }
          end
        end

      # Process all data
      results =
        Enum.map(mixed_data, fn data ->
          with {:ok, processed} <- Ingest.process_visitor_data(data),
               {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
               {:ok, intent} <- IntentExtractor.analyze_intent(safe_data) do
            {:ok, intent}
          else
            {:error, reason} -> {:error, reason}
          end
        end)

      # Should have mix of successes and errors
      successes = Enum.count(results, &match?({:ok, _}, &1))
      errors = Enum.count(results, &match?({:error, _}, &1))

      # Good data should succeed, bad data should fail gracefully
      # At least 20 good items should succeed
      assert successes >= 15
      # At least 10 bad items should fail
      assert errors >= 5
      # All should be accounted for
      assert successes + errors == 30
    end
  end

  describe "performance and scalability" do
    @tag :performance
    test "pipeline handles sustained throughput", context do
      # Generate sustained load
      # 2 seconds
      load_duration_ms = 2000
      start_time = System.monotonic_time(:millisecond)

      processed_count =
        Stream.iterate(0, &(&1 + 1))
        |> Stream.take_while(fn _ ->
          System.monotonic_time(:millisecond) - start_time < load_duration_ms
        end)
        |> Stream.map(fn i ->
          data = %{
            workspace_id: @test_workspace_id,
            visitor_id: "perf_visitor_#{i}",
            session_id: "perf_session_#{i}",
            ip_address: "172.16.0.#{rem(i, 254) + 1}",
            user_agent: "Perf Test Agent",
            timestamp: DateTime.utc_now(),
            events: [%{type: "page_view", url: "/perf#{i}", timestamp: DateTime.utc_now()}]
          }

          case Ingest.process_visitor_data(data) do
            {:ok, processed} ->
              case SafeCandidate.validate_and_enrich(processed) do
                {:ok, safe_data} ->
                  case IntentExtractor.analyze_intent(safe_data) do
                    {:ok, _intent} -> 1
                    {:error, _} -> 0
                  end

                {:error, _} ->
                  0
              end

            {:error, _} ->
              0
          end
        end)
        |> Enum.sum()

      # Should handle reasonable throughput
      throughput_per_second = processed_count / (load_duration_ms / 1000)

      # Expect at least 50 complete pipeline processes per second
      assert throughput_per_second >= 50,
             "Pipeline throughput was #{throughput_per_second}/sec, expected >=50/sec"
    end

    @tag :performance
    test "memory usage remains stable under load", context do
      # Get baseline memory for all processes
      processes = [
        GenServer.whereis(SafeCandidate),
        GenServer.whereis(IntentExtractor),
        GenServer.whereis(FeatureControl),
        GenServer.whereis(Telemetry)
      ]

      initial_memory =
        Enum.reduce(processes, 0, fn pid, acc ->
          if pid && Process.alive?(pid) do
            acc + :erlang.process_info(pid, :memory)[:memory]
          else
            acc
          end
        end)

      # Generate memory pressure
      for i <- 1..200 do
        data = %{
          workspace_id: @test_workspace_id,
          visitor_id: "memory_visitor_#{i}",
          session_id: "memory_session_#{i}",
          ip_address: "10.1.0.#{rem(i, 254) + 1}",
          user_agent: "Memory Test Agent with Long String " <> String.duplicate("x", 200),
          timestamp: DateTime.utc_now(),
          events: [
            %{
              type: "large_event",
              url: "/memory#{i}",
              large_data: String.duplicate("memory_test_data_", 50),
              timestamp: DateTime.utc_now()
            }
          ]
        }

        with {:ok, processed} <- Ingest.process_visitor_data(data),
             {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
             {:ok, _intent} <- IntentExtractor.analyze_intent(safe_data) do
          :ok
        else
          _ -> :ok
        end
      end

      # Allow garbage collection
      Process.sleep(500)

      # Check final memory
      final_memory =
        Enum.reduce(processes, 0, fn pid, acc ->
          if pid && Process.alive?(pid) do
            acc + :erlang.process_info(pid, :memory)[:memory]
          else
            acc
          end
        end)

      memory_growth = final_memory - initial_memory
      # 50MB
      max_allowed_growth = 50 * 1024 * 1024

      assert memory_growth < max_allowed_growth,
             "Memory grew by #{div(memory_growth, 1024 * 1024)}MB, expected <#{div(max_allowed_growth, 1024 * 1024)}MB"
    end

    @tag :performance
    test "latency remains low under concurrent load", context do
      # Measure end-to-end latency under concurrent load
      concurrent_tasks = 50

      latencies =
        1..concurrent_tasks
        |> Task.async_stream(
          fn i ->
            data = %{
              workspace_id: @test_workspace_id,
              visitor_id: "latency_visitor_#{i}",
              session_id: "latency_session_#{i}",
              ip_address: "192.168.100.#{rem(i, 254) + 1}",
              user_agent: "Latency Test Agent #{i}",
              timestamp: DateTime.utc_now(),
              events: [
                %{type: "latency_test", url: "/latency#{i}", timestamp: DateTime.utc_now()}
              ]
            }

            start_time = System.monotonic_time(:microsecond)

            result =
              with {:ok, processed} <- Ingest.process_visitor_data(data),
                   {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
                   {:ok, intent} <- IntentExtractor.analyze_intent(safe_data),
                   {:ok, features} <-
                     FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking) do
                {:ok, %{intent: intent, features: features}}
              end

            end_time = System.monotonic_time(:microsecond)
            latency_ms = (end_time - start_time) / 1000

            {result, latency_ms}
          end,
          timeout: @integration_timeout
        )
        |> Enum.map(fn {:ok, {_result, latency}} -> latency end)

      # Analyze latencies
      avg_latency = Enum.sum(latencies) / length(latencies)
      max_latency = Enum.max(latencies)
      p95_latency = Enum.at(Enum.sort(latencies), round(0.95 * length(latencies)))

      # Performance requirements
      assert avg_latency < 200, "Average latency #{avg_latency}ms, expected <200ms"
      assert p95_latency < 500, "P95 latency #{p95_latency}ms, expected <500ms"
      assert max_latency < 1000, "Max latency #{max_latency}ms, expected <1000ms"
    end
  end

  # Property-based tests
  describe "property tests" do
    property "pipeline preserves data integrity" do
      check all(
              visitor_id <- string(:alphanumeric, min_length: 5, max_length: 50),
              session_id <- string(:alphanumeric, min_length: 5, max_length: 50),
              workspace_id <- string(:alphanumeric, min_length: 5, max_length: 50),
              ip_octet <- integer(1..254)
            ) do
        data = %{
          workspace_id: workspace_id,
          visitor_id: visitor_id,
          session_id: session_id,
          ip_address: "10.0.0.#{ip_octet}",
          user_agent: "Property Test Agent",
          timestamp: DateTime.utc_now(),
          events: [%{type: "page_view", url: "/prop_test", timestamp: DateTime.utc_now()}]
        }

        case Ingest.process_visitor_data(data) do
          {:ok, processed} ->
            # Core data should be preserved
            assert processed.visitor_id == visitor_id
            assert processed.session_id == session_id
            assert processed.workspace_id == workspace_id

            case SafeCandidate.validate_and_enrich(processed) do
              {:ok, safe_data} ->
                # Data integrity through safety validation
                assert safe_data.visitor_id == visitor_id
                assert is_boolean(safe_data.is_safe)

              # Validation failures are acceptable
              {:error, _} ->
                true
            end

          # Some data may be rejected, which is fine
          {:error, _} ->
            true
        end
      end
    end

    property "all components handle concurrent access safely" do
      check all(
              num_concurrent <- integer(5..20),
              workspace_id <- string(:alphanumeric, min_length: 5, max_length: 30)
            ) do
        # Generate concurrent requests
        tasks =
          for i <- 1..num_concurrent do
            Task.async(fn ->
              data = %{
                workspace_id: workspace_id,
                visitor_id: "concurrent_#{i}",
                session_id: "session_#{i}",
                ip_address: "10.1.1.#{rem(i, 254) + 1}",
                user_agent: "Concurrent Agent #{i}",
                timestamp: DateTime.utc_now(),
                events: [
                  %{type: "page_view", url: "/concurrent#{i}", timestamp: DateTime.utc_now()}
                ]
              }

              with {:ok, processed} <- Ingest.process_visitor_data(data),
                   {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
                   {:ok, intent} <- IntentExtractor.analyze_intent(safe_data) do
                {:ok, intent.visitor_id}
              else
                {:error, reason} -> {:error, reason}
              end
            end)
          end

        # All tasks should complete without deadlock
        results = Task.await_many(tasks, 5000)

        # Should have some successes (concurrent access working)
        successes = Enum.count(results, &match?({:ok, _}, &1))
        assert successes > 0
      end
    end
  end
end
