defmodule AppAiDrift.Risk.RiskTest do
  use ExUnit.Case
  use ExUnitProperties

  alias AppAiDrift.Risk.{ImpactAnalyzer, RiskAccumulator, ThresholdManager}

  describe "ImpactAnalyzer.analyze_impact/2" do
    test "returns all four impact dimensions" do
      drift_event = %{
        drift_type: :ensemble,
        confidence: 0.8,
        sample_size: 100
      }

      context = %{
        system_criticality: :high,
        tenant_id: "tenant_123"
      }

      result = ImpactAnalyzer.analyze_impact(drift_event, context)

      assert is_map(result)
      assert Map.has_key?(result, :financial_impact)
      assert Map.has_key?(result, :operational_impact)
      assert Map.has_key?(result, :compliance_impact)
      assert Map.has_key?(result, :reputation_impact)
    end

    test "returns numeric values for all impacts" do
      drift_event = %{drift_type: :ks_test}
      context = %{}

      result = ImpactAnalyzer.analyze_impact(drift_event, context)

      assert is_float(result.financial_impact)
      assert is_float(result.operational_impact)
      assert is_float(result.compliance_impact)
      assert is_float(result.reputation_impact)
    end

    test "impact values are within valid range [0, 1]" do
      drift_event = %{confidence: 0.99}
      context = %{environment: :production}

      result = ImpactAnalyzer.analyze_impact(drift_event, context)

      assert result.financial_impact >= 0 and result.financial_impact <= 1
      assert result.operational_impact >= 0 and result.operational_impact <= 1
      assert result.compliance_impact >= 0 and result.compliance_impact <= 1
      assert result.reputation_impact >= 0 and result.reputation_impact <= 1
    end

    test "handles empty drift event" do
      result = ImpactAnalyzer.analyze_impact(%{}, %{})

      assert is_map(result)
      assert map_size(result) == 4
    end

    test "handles nil context" do
      drift_event = %{drift_type: :psi, confidence: 0.7}

      result = ImpactAnalyzer.analyze_impact(drift_event, nil)

      assert is_map(result)
      assert is_float(result.financial_impact)
    end

    property "always returns valid impact map structure" do
      check all(
              drift_event <- drift_event_generator(),
              context <- context_generator()
            ) do
        result = ImpactAnalyzer.analyze_impact(drift_event, context)

        assert is_map(result)
        assert map_size(result) == 4
        assert is_float(result.financial_impact)
        assert is_float(result.operational_impact)
        assert is_float(result.compliance_impact)
        assert is_float(result.reputation_impact)
      end
    end
  end

  describe "RiskAccumulator.new/0" do
    test "creates accumulator with three time windows" do
      accumulator = RiskAccumulator.new()

      assert is_map(accumulator)
      assert Map.has_key?(accumulator, :window_1h)
      assert Map.has_key?(accumulator, :window_24h)
      assert Map.has_key?(accumulator, :window_7d)
    end

    test "all windows are initially empty" do
      accumulator = RiskAccumulator.new()

      assert accumulator.window_1h == []
      assert accumulator.window_24h == []
      assert accumulator.window_7d == []
    end

    test "returns consistent structure across multiple calls" do
      acc1 = RiskAccumulator.new()
      acc2 = RiskAccumulator.new()

      assert Map.keys(acc1) == Map.keys(acc2)
      assert acc1 == acc2
    end
  end

  describe "RiskAccumulator.add_event/2" do
    test "adds event to all three windows" do
      accumulator = RiskAccumulator.new()
      event = %{drift_type: :ensemble, score: 0.8}

      result = RiskAccumulator.add_event(accumulator, event)

      assert length(result.window_1h) == 1
      assert length(result.window_24h) == 1
      assert length(result.window_7d) == 1
    end

    test "maintains events in chronological order" do
      accumulator = RiskAccumulator.new()
      event1 = %{id: 1, score: 0.5}
      event2 = %{id: 2, score: 0.7}
      event3 = %{id: 3, score: 0.9}

      result =
        accumulator
        |> RiskAccumulator.add_event(event1)
        |> RiskAccumulator.add_event(event2)
        |> RiskAccumulator.add_event(event3)

      # Most recent event should be first
      assert match?([{_timestamp, %{id: 3}}, {_, %{id: 2}}, {_, %{id: 1}}], result.window_1h)
    end

    test "preserves event data with timestamp" do
      accumulator = RiskAccumulator.new()
      event = %{drift_type: :ks_test, confidence: 0.85, metadata: %{source: "model_v1"}}

      result = RiskAccumulator.add_event(accumulator, event)
      [{timestamp, stored_event}] = result.window_1h

      assert is_integer(timestamp)
      assert stored_event == event
      assert stored_event.confidence == 0.85
      assert stored_event.metadata.source == "model_v1"
    end

    test "handles multiple events in succession" do
      accumulator = RiskAccumulator.new()

      result =
        Enum.reduce(1..10, accumulator, fn i, acc ->
          RiskAccumulator.add_event(acc, %{event_id: i})
        end)

      assert length(result.window_1h) == 10
      assert length(result.window_24h) == 10
      assert length(result.window_7d) == 10
    end

    test "handles empty event" do
      accumulator = RiskAccumulator.new()

      result = RiskAccumulator.add_event(accumulator, %{})

      assert length(result.window_1h) == 1
      [{_timestamp, event}] = result.window_1h
      assert event == %{}
    end

    test "maintains separate windows independently" do
      accumulator = RiskAccumulator.new()

      # Add events with different sizes to verify windows are independent
      result =
        Enum.reduce(1..5, accumulator, fn i, acc ->
          RiskAccumulator.add_event(acc, %{id: i})
        end)

      # All windows should have same events initially
      assert length(result.window_1h) == 5
      assert length(result.window_24h) == 5
      assert length(result.window_7d) == 5

      # Verify events are same across windows
      window_1h_events = Enum.map(result.window_1h, fn {_, e} -> e end)
      window_24h_events = Enum.map(result.window_24h, fn {_, e} -> e end)
      window_7d_events = Enum.map(result.window_7d, fn {_, e} -> e end)

      assert window_1h_events == window_24h_events
      assert window_24h_events == window_7d_events
    end

    property "always maintains three windows" do
      check all(events <- list_of(drift_event_generator(), min_length: 1, max_length: 20)) do
        accumulator = RiskAccumulator.new()

        result =
          Enum.reduce(events, accumulator, fn event, acc ->
            RiskAccumulator.add_event(acc, event)
          end)

        assert is_map(result)
        assert Map.has_key?(result, :window_1h)
        assert Map.has_key?(result, :window_24h)
        assert Map.has_key?(result, :window_7d)
        assert is_list(result.window_1h)
        assert is_list(result.window_24h)
        assert is_list(result.window_7d)
      end
    end

    property "event count never exceeds number of additions" do
      check all(events <- list_of(drift_event_generator(), min_length: 0, max_length: 50)) do
        accumulator = RiskAccumulator.new()

        result =
          Enum.reduce(events, accumulator, fn event, acc ->
            RiskAccumulator.add_event(acc, event)
          end)

        event_count = length(events)
        assert length(result.window_1h) <= event_count
        assert length(result.window_24h) <= event_count
        assert length(result.window_7d) <= event_count
      end
    end
  end

  describe "ThresholdManager.adjust_thresholds/2" do
    test "returns thresholds unchanged (current implementation)" do
      current_thresholds = %{
        critical: 0.9,
        high: 0.7,
        medium: 0.5,
        low: 0.3
      }

      historical_data = []

      result = ThresholdManager.adjust_thresholds(current_thresholds, historical_data)

      assert result == current_thresholds
    end

    test "handles empty thresholds" do
      result = ThresholdManager.adjust_thresholds(%{}, [])

      assert result == %{}
    end

    test "preserves all threshold keys" do
      thresholds = %{
        critical: 0.95,
        high: 0.8,
        medium: 0.6,
        low: 0.4,
        custom: 0.25
      }

      historical_data = [%{score: 0.5}, %{score: 0.7}]

      result = ThresholdManager.adjust_thresholds(thresholds, historical_data)

      assert Map.keys(result) == Map.keys(thresholds)
    end

    test "handles nil historical data" do
      thresholds = %{critical: 0.9, high: 0.7}

      result = ThresholdManager.adjust_thresholds(thresholds, nil)

      assert result == thresholds
    end

    test "maintains threshold value types" do
      thresholds = %{
        critical: 0.9,
        high: 0.7,
        medium: 0.5,
        low: 0.3
      }

      result = ThresholdManager.adjust_thresholds(thresholds, [])

      Enum.each(result, fn {_key, value} ->
        assert is_float(value)
      end)
    end

    property "always returns map with same keys as input" do
      check all(
              thresholds <- threshold_map_generator(),
              historical_data <- list_of(historical_event_generator(), max_length: 10)
            ) do
        result = ThresholdManager.adjust_thresholds(thresholds, historical_data)

        assert is_map(result)
        assert MapSet.new(Map.keys(result)) == MapSet.new(Map.keys(thresholds))
      end
    end
  end

  describe "Window filtering behavior" do
    test "simulates window expiration for 1-hour window" do
      _accumulator = RiskAccumulator.new()
      now = System.monotonic_time(:millisecond)

      # Create events with different ages
      recent_event = {now, %{id: "recent"}}
      # > 1 hour old
      old_event = {now - 3_700_000, %{id: "old"}}

      # Manually construct accumulator with old and recent events
      test_accumulator = %{
        window_1h: [recent_event, old_event],
        window_24h: [recent_event, old_event],
        window_7d: [recent_event, old_event]
      }

      # Add a new event which should trigger filtering
      result = RiskAccumulator.add_event(test_accumulator, %{id: "new"})

      # The 1-hour window should filter out the old event
      window_1h_ids = Enum.map(result.window_1h, fn {_, event} -> event[:id] end)

      # We expect to see "new" and "recent", but not "old" in 1h window
      assert "new" in window_1h_ids
      # new + recent (old should be filtered)
      assert length(result.window_1h) <= 2
    end
  end

  describe "Integration scenarios" do
    test "complete risk analysis workflow" do
      # Step 1: Initialize accumulator
      accumulator = RiskAccumulator.new()

      # Step 2: Create drift event
      drift_event = %{
        drift_type: :ensemble,
        confidence: 0.85,
        confidence_delta: -0.15,
        temporal_pattern: :sudden,
        business_impact: 0.7,
        sample_size: 500
      }

      # Step 3: Analyze impact
      context = %{
        system_criticality: :high,
        tenant_id: "tenant_123",
        environment: :production
      }

      impact = ImpactAnalyzer.analyze_impact(drift_event, context)

      # Step 4: Add to accumulator
      updated_accumulator = RiskAccumulator.add_event(accumulator, Map.merge(drift_event, impact))

      # Step 5: Check thresholds
      thresholds = %{
        critical: 0.9,
        high: 0.7,
        medium: 0.5,
        low: 0.3
      }

      adjusted_thresholds = ThresholdManager.adjust_thresholds(thresholds, [drift_event])

      # Verify workflow completion
      assert is_map(impact)
      assert length(updated_accumulator.window_1h) == 1
      assert adjusted_thresholds == thresholds
    end

    test "handles high-frequency event stream" do
      accumulator = RiskAccumulator.new()

      # Simulate rapid event generation
      events =
        Enum.map(1..100, fn i ->
          %{
            event_id: i,
            timestamp: System.monotonic_time(:millisecond),
            score: :rand.uniform()
          }
        end)

      # Process all events
      final_accumulator =
        Enum.reduce(events, accumulator, fn event, acc ->
          RiskAccumulator.add_event(acc, event)
        end)

      # Verify all events are captured
      assert length(final_accumulator.window_1h) == 100
      assert length(final_accumulator.window_24h) == 100
      assert length(final_accumulator.window_7d) == 100
    end

    test "multi-tenant risk tracking" do
      accumulator = RiskAccumulator.new()

      # Create events for different tenants
      tenant_events = [
        %{tenant_id: "tenant_1", score: 0.5},
        %{tenant_id: "tenant_2", score: 0.7},
        %{tenant_id: "tenant_1", score: 0.6},
        %{tenant_id: "tenant_3", score: 0.8},
        %{tenant_id: "tenant_2", score: 0.9}
      ]

      # Add all events
      final_accumulator =
        Enum.reduce(tenant_events, accumulator, fn event, acc ->
          RiskAccumulator.add_event(acc, event)
        end)

      # Verify all tenant events are present
      all_events = Enum.map(final_accumulator.window_1h, fn {_, event} -> event end)
      tenant_ids = Enum.map(all_events, & &1.tenant_id)

      assert "tenant_1" in tenant_ids
      assert "tenant_2" in tenant_ids
      assert "tenant_3" in tenant_ids
      assert length(all_events) == 5
    end
  end

  # Property-based testing generators
  defp drift_event_generator do
    gen all(
          drift_type <- member_of([:ensemble, :ks_test, :psi, :js_divergence, :unknown]),
          confidence <- float(min: 0.0, max: 1.0),
          confidence_delta <- float(min: -1.0, max: 1.0),
          sample_size <- positive_integer(),
          business_impact <- float(min: 0.0, max: 1.0)
        ) do
      %{
        drift_type: drift_type,
        confidence: confidence,
        confidence_delta: confidence_delta,
        sample_size: sample_size,
        business_impact: business_impact
      }
    end
  end

  defp context_generator do
    gen all(
          system_criticality <- member_of([:critical, :high, :medium, :low]),
          environment <- member_of([:production, :staging, :development]),
          tenant_id <- string(:alphanumeric)
        ) do
      %{
        system_criticality: system_criticality,
        environment: environment,
        tenant_id: tenant_id
      }
    end
  end

  defp threshold_map_generator do
    gen all(
          critical <- float(min: 0.8, max: 1.0),
          high <- float(min: 0.6, max: 0.79),
          medium <- float(min: 0.4, max: 0.59),
          low <- float(min: 0.0, max: 0.39)
        ) do
      %{
        critical: critical,
        high: high,
        medium: medium,
        low: low
      }
    end
  end

  defp historical_event_generator do
    gen all(
          score <- float(min: 0.0, max: 1.0),
          timestamp <- positive_integer()
        ) do
      %{
        score: score,
        timestamp: timestamp
      }
    end
  end
end
