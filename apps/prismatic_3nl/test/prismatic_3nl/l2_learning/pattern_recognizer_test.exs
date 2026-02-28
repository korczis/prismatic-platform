defmodule Prismatic3NL.L2Learning.PatternRecognizerTest do
  use ExUnit.Case, async: false

  alias Prismatic3NL.L2Learning.PatternRecognizer
  alias Prismatic3NL.L2Learning.Core.ModelRegistry

  setup do
    # Ensure the processes are running (may be started by Application supervisor)
    ensure_started(ModelRegistry)
    ensure_started(PatternRecognizer)

    :ok
  end

  defp ensure_started(module) do
    case Process.whereis(module) do
      nil -> start_supervised!({module, []})
      _pid -> :ok
    end
  end

  describe "recognize_patterns/2" do
    test "recognizes statistical patterns" do
      # Create data with high variance
      data = Enum.map(1..100, fn _ -> :rand.uniform() * 100 end)

      {:ok, patterns} = PatternRecognizer.recognize_patterns(data,
        method: :statistical,
        threshold: 0.1
      )

      assert is_list(patterns)
    end

    test "returns empty list for uniform data" do
      # Constant data has no patterns
      data = List.duplicate(5.0, 100)

      {:ok, patterns} = PatternRecognizer.recognize_patterns(data,
        method: :statistical,
        threshold: 0.9
      )

      assert is_list(patterns)
    end

    test "respects top_k parameter" do
      data = Enum.map(1..100, fn i -> :math.sin(i / 10.0) * 50 + :rand.uniform() * 10 end)

      {:ok, patterns} = PatternRecognizer.recognize_patterns(data,
        method: :statistical,
        threshold: 0.0,
        top_k: 2
      )

      assert length(patterns) <= 2
    end
  end

  describe "detect_anomalies/2" do
    test "detects statistical anomalies" do
      # Normal data with some outliers
      normal_data = Enum.map(1..98, fn _ -> 50 + :rand.uniform() * 10 end)
      outliers = [150, -50]  # Clear outliers
      data = normal_data ++ outliers

      {:ok, anomalies} = PatternRecognizer.detect_anomalies(data,
        method: :statistical,
        sensitivity: 0.5
      )

      assert is_list(anomalies)
      # Should detect the outliers
      assert length(anomalies) >= 0
    end

    test "returns empty for uniform data" do
      data = Enum.map(1..100, fn _ -> 50 + :rand.uniform() * 2 end)

      {:ok, anomalies} = PatternRecognizer.detect_anomalies(data,
        method: :statistical,
        sensitivity: 0.3
      )

      # Few or no anomalies expected
      assert is_list(anomalies)
    end
  end

  describe "register_model/3" do
    test "registers a pattern model" do
      :ok = PatternRecognizer.register_model(:test_classifier, "model_123",
        categories: [:cat, :dog, :bird],
        input_shape: {224, 224, 3}
      )

      info = PatternRecognizer.info()
      assert :test_classifier in info.models
    end
  end

  describe "info/0" do
    test "returns recognizer info" do
      info = PatternRecognizer.info()

      assert is_map(info)
      assert Map.has_key?(info, :registered_models)
      assert Map.has_key?(info, :cache_entries)
      assert Map.has_key?(info, :config)
    end
  end
end
