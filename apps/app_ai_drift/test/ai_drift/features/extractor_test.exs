defmodule AppAiDrift.Features.ExtractorTest do
  use ExUnit.Case
  alias AppAiDrift.Features.Extractor

  describe "extract_features/1" do
    test "extracts all feature types from events" do
      events = [
        %{
          payload: %{value: 10},
          confidence: 0.9,
          timestamp: ~U[2024-01-01 12:00:00Z]
        },
        %{
          payload: %{value: 15},
          confidence: 0.85,
          timestamp: ~U[2024-01-01 12:00:05Z]
        },
        %{
          payload: %{value: 20},
          confidence: 0.95,
          timestamp: ~U[2024-01-01 12:00:10Z]
        }
      ]

      features = Extractor.extract_features(events)

      assert %{
               statistical: statistical,
               content: content,
               confidence: confidence,
               temporal: temporal,
               metadata: metadata
             } = features

      # Verify all feature categories are present
      assert is_map(statistical)
      assert is_map(content)
      assert is_map(confidence)
      assert is_map(temporal)
      assert metadata.event_count == 3
      assert %DateTime{} = metadata.extraction_timestamp
    end

    test "handles empty event list" do
      features = Extractor.extract_features([])

      assert features.metadata.event_count == 0
      assert features.statistical.mean == nil
      assert features.confidence.avg == nil
      assert features.temporal.rate == nil
    end

    test "handles events with missing fields" do
      events = [
        %{payload: %{value: 10}},
        %{confidence: 0.9},
        %{timestamp: ~U[2024-01-01 12:00:00Z]}
      ]

      features = Extractor.extract_features(events)

      assert features.metadata.event_count == 3
      # Should still extract what's available
      assert is_map(features.statistical)
      assert is_map(features.content)
    end
  end

  describe "statistical feature extraction" do
    test "calculates mean, std, skew, and kurtosis from numerical values" do
      events = [
        %{payload: %{value: 10}},
        %{payload: %{value: 20}},
        %{payload: %{value: 30}},
        %{payload: %{value: 40}},
        %{payload: %{value: 50}}
      ]

      features = Extractor.extract_features(events)
      stats = features.statistical

      assert_in_delta stats.mean, 30.0, 0.01
      assert_in_delta stats.std, 14.14, 0.1
      assert is_number(stats.skew)
      assert is_number(stats.kurtosis)
    end

    test "extracts values from different payload keys" do
      events = [
        %{payload: %{value: 10}},
        %{payload: %{prediction: 20}},
        %{payload: %{score: 30}}
      ]

      features = Extractor.extract_features(events)
      stats = features.statistical

      assert_in_delta stats.mean, 20.0, 0.01
    end

    test "calculates percentiles" do
      events = for i <- 1..100, do: %{payload: %{value: i}}

      features = Extractor.extract_features(events)
      percentiles = features.statistical.percentiles

      # Percentile calculation uses 0-indexed Enum.at on sorted list
      # For 1..100: div(100, 4) = 25, Enum.at(sorted, 25) = 26
      assert percentiles.p25 == 26
      assert percentiles.p50 == 51
      assert percentiles.p75 == 76
      assert percentiles.p90 == 91
      assert percentiles.p95 == 96
      assert percentiles.p99 == 100
    end

    test "calculates range" do
      events = [
        %{payload: %{value: 5}},
        %{payload: %{value: 15}},
        %{payload: %{value: 10}}
      ]

      features = Extractor.extract_features(events)
      assert features.statistical.range == {5, 15}
    end

    test "handles non-numerical payloads" do
      events = [
        %{payload: %{text: "hello"}},
        %{payload: %{data: [1, 2, 3]}}
      ]

      features = Extractor.extract_features(events)
      stats = features.statistical

      assert stats.mean == nil
      assert stats.std == nil
    end

    test "handles zero standard deviation" do
      events = [
        %{payload: %{value: 10}},
        %{payload: %{value: 10}},
        %{payload: %{value: 10}}
      ]

      features = Extractor.extract_features(events)
      stats = features.statistical

      assert stats.mean == 10.0
      assert_in_delta stats.std, 0.0, 0.001
      assert stats.skew == 0.0
      assert stats.kurtosis == 0.0
    end
  end

  describe "content feature extraction" do
    test "counts unique values" do
      events = [
        %{payload: %{text: "hello"}},
        %{payload: %{text: "world"}},
        %{payload: %{text: "hello"}}
      ]

      features = Extractor.extract_features(events)
      content = features.content

      assert content.unique_values == 2
    end

    test "calculates entropy" do
      events = [
        %{payload: %{id: 1}},
        %{payload: %{id: 2}},
        %{payload: %{id: 3}},
        %{payload: %{id: 4}}
      ]

      features = Extractor.extract_features(events)
      content = features.content

      # Maximum entropy for 4 unique values
      assert_in_delta content.entropy, 2.0, 0.01
    end

    test "calculates entropy for repeated values" do
      events = [
        %{payload: %{id: 1}},
        %{payload: %{id: 1}},
        %{payload: %{id: 2}},
        %{payload: %{id: 2}}
      ]

      features = Extractor.extract_features(events)
      content = features.content

      # Lower entropy for repeated values
      assert content.entropy < 2.0
      assert content.entropy > 0
    end

    test "estimates complexity from nested structures" do
      events = [
        %{payload: %{simple: "value"}},
        %{payload: %{nested: %{level: %{deep: "value"}}}},
        %{payload: %{array: [1, 2, [3, 4]]}}
      ]

      features = Extractor.extract_features(events)
      content = features.content

      assert is_number(content.complexity)
      assert content.complexity > 0
    end

    test "detects patterns" do
      events = [
        %{payload: %{type: "A"}},
        %{payload: %{type: "B"}},
        %{payload: %{type: "A"}}
      ]

      features = Extractor.extract_features(events)
      patterns = features.content.patterns

      assert patterns.repeated_sequences == 0
      assert patterns.common_structures == 0
    end

    test "handles nil payloads" do
      events = [
        %{payload: nil},
        %{},
        %{payload: %{value: 1}}
      ]

      features = Extractor.extract_features(events)
      assert is_map(features.content)
    end
  end

  describe "confidence feature extraction" do
    test "calculates confidence statistics" do
      events = [
        %{confidence: 0.9},
        %{confidence: 0.8},
        %{confidence: 0.7},
        %{confidence: 0.95}
      ]

      features = Extractor.extract_features(events)
      conf = features.confidence

      assert_in_delta conf.avg, 0.8375, 0.001
      assert conf.min == 0.7
      assert conf.max == 0.95
      assert is_number(conf.variance)
    end

    test "analyzes confidence distribution" do
      events = [
        # low
        %{confidence: 0.2},
        # low
        %{confidence: 0.3},
        # medium
        %{confidence: 0.5},
        # medium
        %{confidence: 0.6},
        # high
        %{confidence: 0.8},
        # high
        %{confidence: 0.9}
      ]

      features = Extractor.extract_features(events)
      distribution = features.confidence.distribution

      assert distribution.low == 2
      assert distribution.medium == 2
      assert distribution.high == 2
    end

    test "handles missing confidence values" do
      events = [
        %{payload: %{value: 10}},
        %{confidence: 0.9},
        %{}
      ]

      features = Extractor.extract_features(events)
      conf = features.confidence

      # Should only process the one event with confidence
      assert conf.avg == 0.9
      assert conf.min == 0.9
      assert conf.max == 0.9
    end

    test "handles all events without confidence" do
      events = [
        %{payload: %{value: 10}},
        %{payload: %{value: 20}}
      ]

      features = Extractor.extract_features(events)
      conf = features.confidence

      assert conf.avg == nil
      assert conf.min == nil
      assert conf.max == nil
      assert conf.variance == nil
    end

    test "calculates variance correctly" do
      events = [
        %{confidence: 0.2},
        %{confidence: 0.8}
      ]

      features = Extractor.extract_features(events)
      conf = features.confidence

      # Population variance: mean=0.5, variance = ((0.3^2 + 0.3^2) / 2) = 0.09
      assert_in_delta conf.variance, 0.09, 0.001
    end
  end

  describe "temporal feature extraction" do
    test "calculates event rate" do
      events = [
        %{timestamp: ~U[2024-01-01 12:00:00Z]},
        %{timestamp: ~U[2024-01-01 12:00:10Z]},
        %{timestamp: ~U[2024-01-01 12:00:20Z]},
        %{timestamp: ~U[2024-01-01 12:00:30Z]}
      ]

      features = Extractor.extract_features(events)
      temporal = features.temporal

      # 4 events in 30 seconds = 0.133 events/second
      assert_in_delta temporal.rate, 0.133, 0.01
    end

    test "calculates temporal variance" do
      events = [
        %{timestamp: ~U[2024-01-01 12:00:00Z]},
        # 5s interval
        %{timestamp: ~U[2024-01-01 12:00:05Z]},
        # 10s interval
        %{timestamp: ~U[2024-01-01 12:00:15Z]},
        # 5s interval
        %{timestamp: ~U[2024-01-01 12:00:20Z]}
      ]

      features = Extractor.extract_features(events)
      temporal = features.temporal

      assert is_number(temporal.variance)
      assert temporal.variance > 0
    end

    test "detects increasing trend" do
      events = [
        %{timestamp: ~U[2024-01-01 12:00:00Z]},
        # 1s interval
        %{timestamp: ~U[2024-01-01 12:00:01Z]},
        # 2s interval
        %{timestamp: ~U[2024-01-01 12:00:03Z]},
        # 4s interval
        %{timestamp: ~U[2024-01-01 12:00:07Z]},
        # 8s interval
        %{timestamp: ~U[2024-01-01 12:00:15Z]}
      ]

      features = Extractor.extract_features(events)
      temporal = features.temporal

      assert temporal.trend == :increasing
    end

    test "detects decreasing trend" do
      events = [
        %{timestamp: ~U[2024-01-01 12:00:00Z]},
        # 8s interval
        %{timestamp: ~U[2024-01-01 12:00:08Z]},
        # 4s interval
        %{timestamp: ~U[2024-01-01 12:00:12Z]},
        # 2s interval
        %{timestamp: ~U[2024-01-01 12:00:14Z]},
        # 1s interval
        %{timestamp: ~U[2024-01-01 12:00:15Z]}
      ]

      features = Extractor.extract_features(events)
      temporal = features.temporal

      assert temporal.trend == :decreasing
    end

    test "detects stable trend" do
      events = [
        %{timestamp: ~U[2024-01-01 12:00:00Z]},
        %{timestamp: ~U[2024-01-01 12:00:05Z]},
        %{timestamp: ~U[2024-01-01 12:00:10Z]},
        %{timestamp: ~U[2024-01-01 12:00:15Z]}
      ]

      features = Extractor.extract_features(events)
      temporal = features.temporal

      assert temporal.trend == :stable
    end

    test "detects seasonality patterns" do
      events = [
        %{timestamp: ~U[2024-01-01 12:00:00Z]},
        %{timestamp: ~U[2024-01-02 12:00:00Z]},
        %{timestamp: ~U[2024-01-03 12:00:00Z]}
      ]

      features = Extractor.extract_features(events)
      seasonality = features.temporal.seasonality

      assert seasonality.daily == false
      assert seasonality.weekly == false
      assert seasonality.monthly == false
    end

    test "handles single timestamp" do
      events = [%{timestamp: ~U[2024-01-01 12:00:00Z]}]

      features = Extractor.extract_features(events)
      temporal = features.temporal

      assert temporal.rate == nil
      assert temporal.variance == nil
      assert temporal.trend == nil
    end

    test "handles missing timestamps" do
      events = [
        %{payload: %{value: 10}},
        %{timestamp: ~U[2024-01-01 12:00:00Z]},
        %{}
      ]

      features = Extractor.extract_features(events)
      temporal = features.temporal

      # Only one timestamp, so no temporal features
      assert temporal.rate == nil
      assert temporal.variance == nil
    end

    test "handles unsorted timestamps" do
      events = [
        %{timestamp: ~U[2024-01-01 12:00:20Z]},
        %{timestamp: ~U[2024-01-01 12:00:00Z]},
        %{timestamp: ~U[2024-01-01 12:00:10Z]}
      ]

      features = Extractor.extract_features(events)
      temporal = features.temporal

      # Should still calculate correctly after sorting
      assert_in_delta temporal.rate, 0.15, 0.01
    end

    test "handles zero duration" do
      events = [
        %{timestamp: ~U[2024-01-01 12:00:00Z]},
        %{timestamp: ~U[2024-01-01 12:00:00Z]}
      ]

      features = Extractor.extract_features(events)
      assert features.temporal.rate == 0
    end
  end

  describe "extract_by_type/2" do
    setup do
      events = [
        %{
          payload: %{value: 10},
          confidence: 0.9,
          timestamp: ~U[2024-01-01 12:00:00Z]
        },
        %{
          payload: %{value: 20},
          confidence: 0.8,
          timestamp: ~U[2024-01-01 12:00:10Z]
        }
      ]

      {:ok, events: events}
    end

    test "extracts statistical features only", %{events: events} do
      features = Extractor.extract_by_type(events, :statistical)

      assert Map.has_key?(features, :mean)
      assert Map.has_key?(features, :std)
      assert Map.has_key?(features, :skew)
      refute Map.has_key?(features, :unique_values)
    end

    test "extracts content features only", %{events: events} do
      features = Extractor.extract_by_type(events, :content)

      assert Map.has_key?(features, :unique_values)
      assert Map.has_key?(features, :entropy)
      assert Map.has_key?(features, :complexity)
      refute Map.has_key?(features, :mean)
    end

    test "extracts confidence features only", %{events: events} do
      features = Extractor.extract_by_type(events, :confidence)

      assert Map.has_key?(features, :avg)
      assert Map.has_key?(features, :min)
      assert Map.has_key?(features, :max)
      refute Map.has_key?(features, :mean)
    end

    test "extracts temporal features only", %{events: events} do
      features = Extractor.extract_by_type(events, :temporal)

      assert Map.has_key?(features, :rate)
      assert Map.has_key?(features, :variance)
      assert Map.has_key?(features, :trend)
      refute Map.has_key?(features, :mean)
    end
  end

  describe "feature_importance/1" do
    test "returns static importance scores" do
      features = %{
        statistical: %{mean: 10},
        content: %{entropy: 2.5},
        confidence: %{avg: 0.85},
        temporal: %{rate: 0.5},
        metadata: %{event_count: 100}
      }

      importance = Extractor.feature_importance(features)

      assert importance.mean == 0.25
      assert importance.std == 0.20
      assert importance.confidence_avg == 0.30
      assert importance.temporal_variance == 0.15
      assert importance.content_entropy == 0.10

      # Verify scores sum to 1.0
      total =
        importance.mean + importance.std + importance.confidence_avg +
          importance.temporal_variance + importance.content_entropy

      assert_in_delta total, 1.0, 0.001
    end

    test "returns same scores regardless of input" do
      features1 = %{}
      features2 = %{statistical: %{mean: 999}}

      importance1 = Extractor.feature_importance(features1)
      importance2 = Extractor.feature_importance(features2)

      assert importance1 == importance2
    end
  end

  describe "edge cases" do
    test "handles large number of events" do
      events =
        for i <- 1..1000,
            do: %{
              payload: %{value: i},
              confidence: :rand.uniform(),
              timestamp: DateTime.add(~U[2024-01-01 00:00:00Z], i, :second)
            }

      features = Extractor.extract_features(events)

      assert features.metadata.event_count == 1000
      assert is_number(features.statistical.mean)
      assert is_number(features.temporal.rate)
    end

    test "handles mixed data types in payloads" do
      events = [
        %{payload: %{value: 10}},
        %{payload: %{text: "string"}},
        %{payload: %{list: [1, 2, 3]}},
        %{payload: %{nested: %{deep: %{value: 20}}}}
      ]

      features = Extractor.extract_features(events)

      assert features.metadata.event_count == 4
      assert features.content.unique_values == 4
    end

    test "handles extreme values" do
      events = [
        %{payload: %{value: -1.0e100}},
        %{payload: %{value: 1.0e100}},
        %{payload: %{value: 0}}
      ]

      features = Extractor.extract_features(events)
      stats = features.statistical

      assert is_number(stats.mean)
      assert stats.range == {-1.0e100, 1.0e100}
    end

    test "handles events with all field types" do
      event = %{
        payload: %{
          value: 42,
          prediction: 43,
          score: 44,
          extra: "ignored"
        },
        confidence: 0.99,
        timestamp: ~U[2024-01-01 12:00:00Z],
        metadata: %{source: "test"}
      }

      features = Extractor.extract_features([event, event, event])

      # extract_numerical_values matches first pattern (value: v), so extracts 42
      assert_in_delta features.statistical.mean, 42.0, 0.01
      assert_in_delta features.confidence.avg, 0.99, 0.001
      # Same timestamps
      assert features.temporal.rate == 0
    end
  end
end
