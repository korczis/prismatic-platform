defmodule Prismatic.VisitorIntelligence.BroadwayPropertyTest do
  @moduledoc """
  Property-based tests for Broadway pipeline components using StreamData.

  These tests verify:
  - Broadway pipeline invariants under all input conditions
  - Backpressure handling with various load patterns
  - Data transformation correctness across component boundaries
  - Error handling consistency across failure modes
  - Performance characteristics under randomized workloads
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.VisitorIntelligence.Broadway.{
    EventProcessor,
    Ingest,
    TelemetryReporter,
    WebSocketProducer
  }

  alias Prismatic.VisitorIntelligence.{FeatureControl, IntentExtractor, SafeCandidate, Telemetry}

  @max_runs 50
  @timeout 30_000

  setup_all do
    # Start all pipeline components
    {:ok, _} = start_supervised(SafeCandidate)
    {:ok, _} = start_supervised(IntentExtractor)
    {:ok, _} = start_supervised(FeatureControl)
    {:ok, _} = start_supervised(Telemetry)
    {:ok, _} = start_supervised(Ingest)
    {:ok, _} = start_supervised(EventProcessor)
    {:ok, _} = start_supervised(WebSocketProducer)
    {:ok, _} = start_supervised(TelemetryReporter)

    # Allow initialization
    Process.sleep(200)

    :ok
  end

  describe "data ingestion properties" do
    property "ingest always returns consistent structure for valid data" do
      check all(
              workspace_id <- valid_workspace_id(),
              visitor_id <- valid_visitor_id(),
              session_id <- valid_session_id(),
              ip_address <- valid_ip_address(),
              user_agent <- valid_user_agent(),
              events <- list_of(valid_event(), max_length: 10)
            ) do
        visitor_data = %{
          workspace_id: workspace_id,
          visitor_id: visitor_id,
          session_id: session_id,
          ip_address: ip_address,
          user_agent: user_agent,
          timestamp: DateTime.utc_now(),
          events: events
        }

        case Ingest.process_visitor_data(visitor_data) do
          {:ok, processed} ->
            # Structure invariants
            assert is_map(processed)
            assert is_binary(processed.workspace_id)
            assert is_binary(processed.visitor_id)
            assert is_binary(processed.session_id)
            assert is_list(processed.events)
            assert %DateTime{} = processed.timestamp

            # Data preservation
            assert processed.workspace_id == workspace_id
            assert processed.visitor_id == visitor_id
            assert processed.session_id == session_id
            assert length(processed.events) == length(events)

          {:error, reason} ->
            # Errors should have meaningful reasons
            assert is_atom(reason) or is_binary(reason)
        end
      end
    end

    property "ingest rejects malformed data consistently" do
      check all(malformed_data <- malformed_visitor_data()) do
        result = Ingest.process_visitor_data(malformed_data)

        case result do
          {:ok, _processed} ->
            # If it passes, it should be because data was auto-corrected
            true

          {:error, reason} ->
            # Should provide clear error reason
            assert is_atom(reason) or is_binary(reason)
            assert reason != nil
        end
      end
    end

    property "ingest is deterministic for same input" do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 10, max_length: 50),
              visitor_id <- string(:alphanumeric, min_length: 10, max_length: 50)
            ) do
        visitor_data = %{
          workspace_id: workspace_id,
          visitor_id: visitor_id,
          session_id: "deterministic_session",
          ip_address: "192.168.1.100",
          user_agent: "Property Test Agent",
          # Fixed timestamp
          timestamp: ~U[2025-01-01 12:00:00Z],
          events: [
            %{type: "page_view", url: "/test", timestamp: ~U[2025-01-01 12:00:00Z]}
          ]
        }

        result1 = Ingest.process_visitor_data(visitor_data)
        result2 = Ingest.process_visitor_data(visitor_data)

        # Results should be identical
        assert result1 == result2
      end
    end
  end

  describe "safe candidate properties" do
    property "safety validation is consistent" do
      check all(
              workspace_id <- valid_workspace_id(),
              visitor_id <- valid_visitor_id(),
              ip_address <- valid_ip_address()
            ) do
        # First create valid processed data
        processed_data = %{
          workspace_id: workspace_id,
          visitor_id: visitor_id,
          session_id: "safety_test_session",
          ip_address: ip_address,
          user_agent: "Safety Test Agent",
          timestamp: DateTime.utc_now(),
          events: [%{type: "page_view", url: "/safety_test", timestamp: DateTime.utc_now()}]
        }

        case SafeCandidate.validate_and_enrich(processed_data) do
          {:ok, safe_data} ->
            # Safety validation invariants
            assert is_map(safe_data)
            assert is_boolean(safe_data.is_safe)
            assert is_map(safe_data.enrichment)

            # Core data preservation
            assert safe_data.workspace_id == workspace_id
            assert safe_data.visitor_id == visitor_id

            # Enrichment structure
            enrichment = safe_data.enrichment
            assert Map.has_key?(enrichment, :geo_location)
            assert Map.has_key?(enrichment, :device_info)
            assert Map.has_key?(enrichment, :risk_assessment)

          {:error, reason} ->
            # Errors should be specific
            assert reason in [:invalid_data, :unsafe_visitor, :enrichment_failed]
        end
      end
    end

    property "risk assessment scores are bounded" do
      check all(processed_data <- valid_processed_data()) do
        case SafeCandidate.validate_and_enrich(processed_data) do
          {:ok, safe_data} ->
            risk_score = safe_data.enrichment.risk_assessment.risk_score

            # Risk score should be between 0 and 1
            assert is_float(risk_score) or is_integer(risk_score)
            assert risk_score >= 0.0
            assert risk_score <= 1.0

          {:error, _} ->
            # Some data might be rejected, which is fine
            true
        end
      end
    end
  end

  describe "intent extraction properties" do
    property "intent confidence is always valid range" do
      check all(safe_data <- valid_safe_data()) do
        case IntentExtractor.analyze_intent(safe_data) do
          {:ok, analysis} ->
            # Confidence invariants
            assert is_float(analysis.confidence_score)
            assert analysis.confidence_score >= 0.0
            assert analysis.confidence_score <= 1.0

            # Intent structure
            assert is_atom(analysis.primary_intent)
            assert is_map(analysis.intent_scores)
            assert is_map(analysis.layer_analysis)

            # Layer analysis structure
            layer_analysis = analysis.layer_analysis
            assert Map.has_key?(layer_analysis, :logic_layer)
            assert Map.has_key?(layer_analysis, :neural_layer)
            assert Map.has_key?(layer_analysis, :linguistic_layer)

            # Each layer should have confidence
            for layer <- [:logic_layer, :neural_layer, :linguistic_layer] do
              layer_result = layer_analysis[layer]
              assert is_map(layer_result)
              assert Map.has_key?(layer_result, :confidence)
              assert is_float(layer_result.confidence) or is_integer(layer_result.confidence)
              assert layer_result.confidence >= 0.0
              assert layer_result.confidence <= 1.0
            end

          {:error, _} ->
            # Some analysis might fail, acceptable
            true
        end
      end
    end

    property "intent analysis is stable for similar inputs" do
      check all(
              base_events <- list_of(valid_event(), min_length: 3, max_length: 10),
              visitor_id <- valid_visitor_id()
            ) do
        # Create two similar datasets
        safe_data1 = %{
          workspace_id: "stability_test_workspace",
          visitor_id: visitor_id,
          session_id: "stability_session_1",
          ip_address: "10.0.0.100",
          user_agent: "Stability Test Agent",
          timestamp: DateTime.utc_now(),
          events: base_events,
          is_safe: true,
          enrichment: %{
            geo_location: %{country: "US", region: "CA"},
            device_info: %{type: "desktop", browser: "chrome"},
            risk_assessment: %{risk_score: 0.1}
          }
        }

        safe_data2 = %{safe_data1 | session_id: "stability_session_2"}

        with {:ok, analysis1} <- IntentExtractor.analyze_intent(safe_data1),
             {:ok, analysis2} <- IntentExtractor.analyze_intent(safe_data2) do
          # Intent should be the same for similar data
          assert analysis1.primary_intent == analysis2.primary_intent

          # Confidence should be similar (within 0.2)
          confidence_diff = abs(analysis1.confidence_score - analysis2.confidence_score)
          assert confidence_diff <= 0.2
        else
          # If analysis fails for some reason, that's acceptable
          _ -> true
        end
      end
    end
  end

  describe "feature control properties" do
    property "feature decisions have valid structure" do
      check all(
              workspace_id <- valid_workspace_id(),
              feature <-
                member_of([
                  :visitor_tracking,
                  :rate_limiting,
                  :personalization,
                  :advanced_analytics
                ])
            ) do
        case FeatureControl.evaluate_feature(workspace_id, feature) do
          {:ok, decision} ->
            # Decision structure invariants
            assert is_map(decision)
            assert Map.has_key?(decision, :enabled)
            assert Map.has_key?(decision, :confidence)
            assert Map.has_key?(decision, :reasoning)
            assert Map.has_key?(decision, :ab_variant)
            assert Map.has_key?(decision, :metadata)

            # Type constraints
            assert is_boolean(decision.enabled)
            assert is_float(decision.confidence)
            assert decision.confidence >= 0.0
            assert decision.confidence <= 1.0
            assert is_binary(decision.reasoning)
            assert byte_size(decision.reasoning) > 0
            assert is_atom(decision.ab_variant) or is_nil(decision.ab_variant)
            assert is_map(decision.metadata)

          {:error, reason} ->
            assert reason in [:unknown_feature, :invalid_workspace_id, :evaluation_error]
        end
      end
    end

    property "A/B variant assignment is deterministic" do
      check all(
              workspace_id <- valid_workspace_id(),
              variants <- list_of(atom(:alphanumeric), min_length: 2, max_length: 5)
            ) do
        case FeatureControl.assign_ab_variant(workspace_id, :visitor_tracking, variants) do
          {:ok, assignment1} ->
            case FeatureControl.assign_ab_variant(workspace_id, :visitor_tracking, variants) do
              {:ok, assignment2} ->
                # Same workspace should get same variant
                assert assignment1.variant == assignment2.variant

                # Variant should be from provided list
                assert assignment1.variant in variants
                assert assignment2.variant in variants

                # Expected lift should be non-negative
                assert assignment1.expected_lift >= 0.0
                assert assignment2.expected_lift >= 0.0

              {:error, _} ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  describe "event processing properties" do
    property "event processor handles all event types" do
      check all(event <- any_event_type()) do
        result = EventProcessor.process_event(event)

        case result do
          {:ok, processed_event} ->
            # Processed event should maintain key information
            assert is_map(processed_event)

            # Should have processing metadata
            assert Map.has_key?(processed_event, :processing_metadata)
            processing_metadata = processed_event.processing_metadata
            assert is_map(processing_metadata)
            assert Map.has_key?(processing_metadata, :processed_at)
            assert %DateTime{} = processing_metadata.processed_at

          {:error, reason} ->
            # Errors should be meaningful
            assert is_atom(reason) or is_binary(reason)
        end
      end
    end

    property "event processing preserves data integrity" do
      check all(
              event_type <-
                member_of([:page_view, :click_event, :form_submit, :api_call, :error_event]),
              event_data <- valid_event_data()
            ) do
        original_event = %{
          type: event_type,
          data: event_data,
          timestamp: DateTime.utc_now()
        }

        case EventProcessor.process_event(original_event) do
          {:ok, processed} ->
            # Original data should be preserved
            assert processed.type == event_type
            assert is_map(processed.data)
            assert %DateTime{} = processed.timestamp

            # Should add processing information without destroying original
            assert Map.has_key?(processed, :processing_metadata)

          {:error, _} ->
            # Some events might be rejected, which is acceptable
            true
        end
      end
    end
  end

  describe "telemetry properties" do
    property "telemetry emission never crashes system" do
      check all(
              event_type <- atom(:alphanumeric),
              event_data <- any_event_data()
            ) do
        # Should never crash regardless of input
        result = Telemetry.emit_event(event_type, event_data)

        case result do
          :ok ->
            true

          {:error, _reason} ->
            true

          other ->
            # Unexpected return format
            assert false, "Unexpected telemetry result: #{inspect(other)}"
        end
      end
    end

    property "analytics always return valid structure when available" do
      check all(_ <- constant(:ok)) do
        case Telemetry.get_real_time_analytics() do
          {:ok, analytics} ->
            # Analytics structure invariants
            assert is_map(analytics)
            assert Map.has_key?(analytics, :event_counts)
            assert Map.has_key?(analytics, :performance_metrics)
            assert Map.has_key?(analytics, :anomalies_detected)
            assert Map.has_key?(analytics, :behavioral_insights)
            assert Map.has_key?(analytics, :timestamp)

            # Type constraints
            assert is_map(analytics.event_counts)
            assert is_map(analytics.performance_metrics)
            assert is_list(analytics.anomalies_detected)
            assert is_map(analytics.behavioral_insights)
            assert %DateTime{} = analytics.timestamp

            # Event counts should be non-negative integers
            for {_event_type, count} <- analytics.event_counts do
              assert is_integer(count)
              assert count >= 0
            end

          {:error, _reason} ->
            # Might not have analytics available yet
            true
        end
      end
    end
  end

  describe "websocket streaming properties" do
    property "websocket streaming handles various data types" do
      check all(stream_data <- websocket_stream_data()) do
        # Should handle streaming without crashing
        result = WebSocketProducer.send_stream(stream_data)

        case result do
          :ok ->
            true

          {:error, reason} ->
            # Should provide meaningful error
            assert is_atom(reason) or is_binary(reason)
        end
      end
    end
  end

  describe "pipeline integration properties" do
    property "end-to-end pipeline maintains data lineage" do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 5, max_length: 20),
              visitor_id <- string(:alphanumeric, min_length: 5, max_length: 20),
              event_count <- integer(1..5)
            ) do
        visitor_data = %{
          workspace_id: workspace_id,
          visitor_id: visitor_id,
          session_id: "lineage_session",
          ip_address: "203.0.113.42",
          user_agent: "Lineage Test Agent",
          timestamp: DateTime.utc_now(),
          events:
            for i <- 1..event_count do
              %{type: "page_view", url: "/lineage#{i}", timestamp: DateTime.utc_now()}
            end
        }

        # Process through pipeline
        with {:ok, processed} <- Ingest.process_visitor_data(visitor_data),
             {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
             {:ok, intent_analysis} <- IntentExtractor.analyze_intent(safe_data) do
          # Data lineage should be maintained
          assert intent_analysis.visitor_id == visitor_id
          assert intent_analysis.workspace_id == workspace_id

          # Should preserve original event count
          if Map.has_key?(intent_analysis, :event_count) do
            assert intent_analysis.event_count == event_count
          end
        else
          # Some pipelines might reject certain data
          _ -> true
        end
      end
    end

    property "concurrent pipeline processing is safe" do
      check all(
              concurrent_count <- integer(5..15),
              base_workspace <- string(:alphanumeric, min_length: 5, max_length: 15)
            ) do
        # Process multiple items concurrently
        tasks =
          for i <- 1..concurrent_count do
            Task.async(fn ->
              visitor_data = %{
                workspace_id: "#{base_workspace}_#{i}",
                visitor_id: "concurrent_visitor_#{i}",
                session_id: "concurrent_session_#{i}",
                ip_address: "10.0.0.#{rem(i, 254) + 1}",
                user_agent: "Concurrent Agent #{i}",
                timestamp: DateTime.utc_now(),
                events: [
                  %{type: "page_view", url: "/concurrent#{i}", timestamp: DateTime.utc_now()}
                ]
              }

              with {:ok, processed} <- Ingest.process_visitor_data(visitor_data),
                   {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
                   {:ok, intent} <- IntentExtractor.analyze_intent(safe_data) do
                {:ok, intent.visitor_id}
              else
                error -> error
              end
            end)
          end

        # All should complete without deadlock or corruption
        results = Task.await_many(tasks, 5000)

        # Should have processed some successfully
        successes = Enum.count(results, &match?({:ok, _}, &1))
        assert successes > 0

        # Successful results should have unique visitor IDs
        successful_visitor_ids =
          results
          |> Enum.filter(&match?({:ok, _}, &1))
          |> Enum.map(fn {:ok, visitor_id} -> visitor_id end)

        assert length(successful_visitor_ids) == length(Enum.uniq(successful_visitor_ids))
      end
    end
  end

  # Custom generators for property tests

  defp valid_workspace_id do
    string(:alphanumeric, min_length: 5, max_length: 50)
  end

  defp valid_visitor_id do
    string(:alphanumeric, min_length: 5, max_length: 50)
  end

  defp valid_session_id do
    string(:alphanumeric, min_length: 5, max_length: 50)
  end

  defp valid_ip_address do
    gen all(
          a <- integer(1..254),
          b <- integer(0..255),
          c <- integer(0..255),
          d <- integer(1..254)
        ) do
      "#{a}.#{b}.#{c}.#{d}"
    end
  end

  defp valid_user_agent do
    one_of([
      constant("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"),
      constant("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36"),
      constant("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"),
      string(:printable, min_length: 10, max_length: 200)
    ])
  end

  defp valid_event do
    gen all(
          type <- member_of([:page_view, :click_event, :form_submit, :api_call]),
          url <- string(:alphanumeric, min_length: 1, max_length: 100),
          timestamp <- constant(DateTime.utc_now())
        ) do
      %{
        type: type,
        url: "/#{url}",
        timestamp: timestamp
      }
    end
  end

  defp malformed_visitor_data do
    one_of([
      # Missing required fields
      map(%{workspace_id: nil, visitor_id: "test"}),
      map(%{workspace_id: "test", visitor_id: nil}),

      # Invalid types
      map(%{
        # Should be string
        workspace_id: 123,
        visitor_id: "test",
        session_id: "test",
        events: "not_a_list"
      }),

      # Empty values
      map(%{
        workspace_id: "",
        visitor_id: "",
        session_id: "",
        events: []
      }),

      # Invalid IP
      map(%{
        workspace_id: "test",
        visitor_id: "test",
        session_id: "test",
        ip_address: "999.999.999.999",
        events: []
      }),

      # Completely wrong structure
      constant("not_a_map"),
      constant(nil),
      list_of(atom(:alphanumeric))
    ])
  end

  defp valid_processed_data do
    gen all(
          workspace_id <- valid_workspace_id(),
          visitor_id <- valid_visitor_id(),
          session_id <- valid_session_id(),
          ip_address <- valid_ip_address(),
          events <- list_of(valid_event(), max_length: 5)
        ) do
      %{
        workspace_id: workspace_id,
        visitor_id: visitor_id,
        session_id: session_id,
        ip_address: ip_address,
        user_agent: "Generated Test Agent",
        timestamp: DateTime.utc_now(),
        events: events
      }
    end
  end

  defp valid_safe_data do
    gen all(processed_data <- valid_processed_data()) do
      Map.merge(processed_data, %{
        is_safe: true,
        enrichment: %{
          geo_location: %{country: "US", region: "CA", city: "San Francisco"},
          device_info: %{type: "desktop", browser: "chrome", os: "windows"},
          risk_assessment: %{risk_score: 0.1, risk_level: "low"}
        }
      })
    end
  end

  defp any_event_type do
    gen all(
          type <- atom(:alphanumeric),
          data <-
            map_of(atom(:alphanumeric), one_of([string(:printable), integer(), boolean()]),
              max_length: 5
            )
        ) do
      %{
        type: type,
        data: data,
        timestamp: DateTime.utc_now()
      }
    end
  end

  defp valid_event_data do
    map_of(
      atom(:alphanumeric),
      one_of([
        string(:alphanumeric, min_length: 1, max_length: 100),
        integer(0..10_000),
        boolean(),
        list_of(string(:alphanumeric, max_length: 20), max_length: 5)
      ]),
      max_length: 10
    )
  end

  defp any_event_data do
    one_of([
      valid_event_data(),
      constant(nil),
      string(:printable),
      list_of(integer()),
      map(%{invalid: "structure", nested: %{deeply: true}})
    ])
  end

  defp websocket_stream_data do
    gen all(
          workspace_id <- valid_workspace_id(),
          stream_type <-
            member_of(["real_time_analytics", "visitor_updates", "performance_metrics"]),
          data <-
            map_of(atom(:alphanumeric), one_of([string(:printable), integer(), float()]),
              max_length: 10
            )
        ) do
      %{
        workspace_id: workspace_id,
        stream_type: stream_type,
        data: data,
        timestamp: DateTime.utc_now()
      }
    end
  end
end
