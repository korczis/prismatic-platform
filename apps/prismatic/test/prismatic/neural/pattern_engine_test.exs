defmodule Prismatic.Neural.PatternEngineTest do
  @moduledoc """
  Tests for AXON Neural Pattern Recognition Engine.

  Comprehensive test coverage for pattern encoding, prediction,
  cross-domain discovery, and training functionality.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Neural.PatternEngine

  setup do
    # Start the pattern engine for tests
    start_supervised!({PatternEngine, []})
    :ok
  end

  describe "encode_pattern/2" do
    test "encodes mycelial pattern successfully" do
      observation = %{
        signal_type: :nutrient_flow,
        strength: 0.8,
        source: "osint_domain"
      }

      assert {:ok, pattern_id} = PatternEngine.encode_pattern(:mycelial, observation)
      assert String.starts_with?(pattern_id, "pattern-")
    end

    test "encodes quality pattern" do
      observation = %{
        violation_type: :dialyzer,
        module: "Prismatic.MCP.Server",
        severity: :high
      }

      assert {:ok, pattern_id} = PatternEngine.encode_pattern(:quality, observation)
      assert is_binary(pattern_id)
    end

    test "rejects invalid pattern type" do
      assert {:error, {:invalid_pattern_type, :invalid}} =
               PatternEngine.encode_pattern(:invalid, %{})
    end

    test "handles empty observation" do
      assert {:ok, _pattern_id} = PatternEngine.encode_pattern(:agent, %{})
    end

    test "handles complex nested observation" do
      observation = %{
        agent: %{
          id: "osint-commander",
          capabilities: [:search, :analyze, :report]
        },
        context: %{
          domain: "investigations",
          priority: :high
        },
        metadata: %{source: "test"}
      }

      assert {:ok, pattern_id} = PatternEngine.encode_pattern(:agent, observation)
      assert is_binary(pattern_id)
    end
  end

  describe "get_embedding/1" do
    test "returns embedding for existing pattern" do
      {:ok, pattern_id} = PatternEngine.encode_pattern(:mycelial, %{test: true})

      assert {:ok, embedding} = PatternEngine.get_embedding(pattern_id)
      assert is_list(embedding)
      # Default dimensions
      assert length(embedding) == 128
      assert Enum.all?(embedding, &is_number/1)
    end

    test "returns error for non-existent pattern" do
      assert {:error, :not_found} = PatternEngine.get_embedding("non-existent")
    end
  end

  describe "predict_patterns/2" do
    test "returns predictions for pattern type" do
      # Encode some patterns first
      for i <- 1..5 do
        PatternEngine.encode_pattern(:quality, %{
          violation_type: :credo,
          index: i
        })
      end

      assert {:ok, predictions} = PatternEngine.predict_patterns(:quality, threshold: 0.0)
      assert is_list(predictions)
    end

    test "respects threshold parameter" do
      PatternEngine.encode_pattern(:osint, %{confidence: 0.9})

      {:ok, high_threshold} = PatternEngine.predict_patterns(:osint, threshold: 0.95)
      {:ok, low_threshold} = PatternEngine.predict_patterns(:osint, threshold: 0.1)

      assert length(low_threshold) >= length(high_threshold)
    end

    test "respects limit parameter" do
      for i <- 1..10 do
        PatternEngine.encode_pattern(:workflow, %{step: i})
      end

      {:ok, limited} = PatternEngine.predict_patterns(:workflow, limit: 3, threshold: 0.0)
      assert length(limited) <= 3
    end
  end

  describe "predict_matching/3" do
    test "finds matching patterns" do
      # Create similar patterns
      PatternEngine.encode_pattern(:storage, %{adapter: :ets, operation: :get})
      PatternEngine.encode_pattern(:storage, %{adapter: :ets, operation: :put})

      {:ok, matches} = PatternEngine.predict_matching(:storage, %{adapter: :ets}, threshold: 0.0)

      assert is_list(matches)
    end

    test "returns empty for no matches" do
      {:ok, matches} =
        PatternEngine.predict_matching(:storage, %{unique: :value}, threshold: 0.99)

      assert matches == [] or Enum.all?(matches, &(&1.similarity < 0.99))
    end
  end

  describe "record_feedback/2" do
    test "records correct feedback" do
      {:ok, pattern_id} = PatternEngine.encode_pattern(:quality, %{test: true})

      assert :ok = PatternEngine.record_feedback(pattern_id, :correct)
    end

    test "records incorrect feedback" do
      {:ok, pattern_id} = PatternEngine.encode_pattern(:quality, %{test: true})

      assert :ok = PatternEngine.record_feedback(pattern_id, :incorrect)
    end

    test "records partial feedback" do
      {:ok, pattern_id} = PatternEngine.encode_pattern(:quality, %{test: true})

      assert :ok = PatternEngine.record_feedback(pattern_id, :partial)
    end
  end

  describe "train/1" do
    test "trains with valid data" do
      training_data = [
        {List.duplicate(0.5, 128), List.duplicate(0.7, 128)},
        {List.duplicate(0.3, 128), List.duplicate(0.5, 128)}
      ]

      assert {:ok, stats} = PatternEngine.train(training_data)
      assert Map.has_key?(stats, :initial_loss)
      assert Map.has_key?(stats, :final_loss)
      assert Map.has_key?(stats, :improvement)
    end

    test "handles empty training data" do
      assert {:ok, stats} = PatternEngine.train([])
      assert stats.samples_trained == 0
    end
  end

  describe "discover_cross_domain/2" do
    test "discovers cross-domain patterns" do
      # Create patterns in different domains
      PatternEngine.encode_pattern(:osint, %{type: :email_lookup})
      PatternEngine.encode_pattern(:storage, %{type: :cache_hit})
      PatternEngine.encode_pattern(:agent, %{type: :activation})

      {:ok, discoveries} = PatternEngine.discover_cross_domain([:osint, :storage, :agent])

      assert is_list(discoveries)
    end

    test "respects min_confidence" do
      PatternEngine.encode_pattern(:osint, %{shared: true})
      PatternEngine.encode_pattern(:quality, %{shared: true})

      {:ok, high_conf} =
        PatternEngine.discover_cross_domain([:osint, :quality], min_confidence: 0.9)

      {:ok, low_conf} =
        PatternEngine.discover_cross_domain([:osint, :quality], min_confidence: 0.1)

      assert length(low_conf) >= length(high_conf)
    end
  end

  describe "get_stats/0" do
    test "returns engine statistics" do
      assert {:ok, stats} = PatternEngine.get_stats()

      assert Map.has_key?(stats, :engine_id)
      assert Map.has_key?(stats, :started_at)
      assert Map.has_key?(stats, :metrics)
      assert Map.has_key?(stats, :pattern_count)
    end

    test "tracks patterns encoded" do
      {:ok, initial_stats} = PatternEngine.get_stats()
      initial_count = initial_stats.metrics.patterns_encoded

      PatternEngine.encode_pattern(:mycelial, %{test: true})

      {:ok, new_stats} = PatternEngine.get_stats()
      assert new_stats.metrics.patterns_encoded == initial_count + 1
    end
  end
end
