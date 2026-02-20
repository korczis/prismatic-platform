defmodule AppAiDrift.Detection.SignalTest do
  @moduledoc """
  Tests for multivariate signal extraction from AI drift events.
  """
  use ExUnit.Case, async: true

  alias AppAiDrift.Detection.Signal

  describe "extract_value!/1" do
    test "extracts from payload.features.value (string keys)" do
      event = %{payload: %{"features" => %{"value" => 0.85}}}
      assert Signal.extract_value!(event) == 0.85
    end

    test "extracts from payload.features.value (atom keys)" do
      event = %{payload: %{features: %{value: 0.75}}}
      assert Signal.extract_value!(event) == 0.75
    end

    test "extracts from confidence field" do
      event = %{confidence: 0.92}
      assert Signal.extract_value!(event) == 0.92
    end

    test "extracts from payload.confidence (string keys)" do
      event = %{payload: %{"confidence" => 0.88}}
      assert Signal.extract_value!(event) == 0.88
    end

    test "raises on missing numeric value" do
      assert_raise ArgumentError, fn ->
        Signal.extract_value!(%{payload: %{"text" => "hello"}})
      end
    end
  end

  describe "extract_features/1" do
    test "extracts value from payload.features" do
      event = %{payload: %{"features" => %{"value" => 0.5}}}
      features = Signal.extract_features(event)
      assert features.value == 0.5
    end

    test "extracts confidence" do
      event = %{confidence: 0.9, payload: %{}}
      features = Signal.extract_features(event)
      assert features.confidence == 0.9
    end

    test "extracts multiple features" do
      event = %{
        confidence: 0.9,
        payload: %{
          "features" => %{"value" => 0.5, "score" => 0.7},
          "prediction" => 0.8
        }
      }

      features = Signal.extract_features(event)
      assert features.value == 0.5
      assert features.score == 0.7
      assert features.confidence == 0.9
      assert features.prediction == 0.8
    end

    test "ignores non-numeric features" do
      event = %{payload: %{"features" => %{"label" => "cat", "value" => 0.5}}}
      features = Signal.extract_features(event)
      assert features == %{value: 0.5}
    end

    test "returns empty map for empty event" do
      features = Signal.extract_features(%{})
      assert features == %{}
    end
  end

  describe "extract_feature_vectors/1" do
    test "transposes events into per-feature sorted vectors" do
      events = [
        %{confidence: 0.9, payload: %{"features" => %{"value" => 3.0}}},
        %{confidence: 0.7, payload: %{"features" => %{"value" => 1.0}}},
        %{confidence: 0.8, payload: %{"features" => %{"value" => 2.0}}}
      ]

      vectors = Signal.extract_feature_vectors(events)
      assert vectors.value == [1.0, 2.0, 3.0]
      assert vectors.confidence == [0.7, 0.8, 0.9]
    end

    test "filters sparse features (< 50% presence)" do
      events = [
        %{confidence: 0.9, payload: %{"features" => %{"value" => 1.0}}},
        %{confidence: 0.8, payload: %{"features" => %{"value" => 2.0}}},
        %{confidence: 0.7, payload: %{"features" => %{"value" => 3.0}}},
        %{confidence: 0.6, payload: %{}}
      ]

      vectors = Signal.extract_feature_vectors(events)
      # value only in 3/4 events (75%) - included
      assert Map.has_key?(vectors, :value)
      # confidence in 4/4 events (100%) - included
      assert Map.has_key?(vectors, :confidence)
    end

    test "returns empty map for empty events" do
      assert Signal.extract_feature_vectors([]) == %{}
    end

    test "handles events with different feature sets" do
      events = [
        %{confidence: 0.9, payload: %{"prediction" => 0.8}},
        %{confidence: 0.7, payload: %{"prediction" => 0.6}},
        %{confidence: 0.5, payload: %{"prediction" => 0.4}}
      ]

      vectors = Signal.extract_feature_vectors(events)
      assert Map.has_key?(vectors, :confidence)
      assert Map.has_key?(vectors, :prediction)
      assert vectors.confidence == [0.5, 0.7, 0.9]
      assert vectors.prediction == [0.4, 0.6, 0.8]
    end
  end
end
