defmodule Prismatic.Mycelium.PatternLearningEngineTest do
  @moduledoc """
  Outcome tracking, per-domain weights, learning cycles, statistics and resets of
  the pattern learning engine. The engine is a named singleton with named ETS
  tables, so this module is synchronous.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.PatternLearningEngine

  setup do
    case Process.whereis(PatternLearningEngine) do
      nil -> start_supervised!(PatternLearningEngine)
      _running -> :ok
    end

    PatternLearningEngine.reset_learning_data(:all)
    :ok
  end

  defp fingerprint, do: "pattern-#{System.unique_integer([:positive])}"

  test "a tracked success gives the pattern a weight in its domain" do
    fp = fingerprint()

    :ok = PatternLearningEngine.track_pattern_outcome(fp, :success, %{domain: :osint})

    # track_pattern_outcome/3 is a cast; the call below is handled after it.
    weights = PatternLearningEngine.get_pattern_weights(:osint)
    assert %{^fp => weight} = weights
    assert is_float(weight)
    assert PatternLearningEngine.get_pattern_weights(:nabla) == %{}
  end

  test "get_learning_stats/0 counts tracked outcomes and measured patterns" do
    before = PatternLearningEngine.get_learning_stats()

    :ok = PatternLearningEngine.track_pattern_outcome(fingerprint(), :success, %{domain: :osint})
    :ok = PatternLearningEngine.track_pattern_outcome(fingerprint(), :failure, %{domain: :osint})

    stats = PatternLearningEngine.get_learning_stats()
    assert stats.patterns_tracked == before.patterns_tracked + 2
    assert stats.pattern_count == 2
  end

  test "update_learning_cycle/0 advances the cycle and decays exploration" do
    before = PatternLearningEngine.get_learning_stats()

    :ok = PatternLearningEngine.update_learning_cycle()

    stats = PatternLearningEngine.get_learning_stats()
    assert stats.learning_cycles == before.learning_cycles + 1
    assert stats.exploration_rate <= before.exploration_rate
  end

  test "reset_learning_data/1 drops a domain's weights" do
    fp = fingerprint()
    :ok = PatternLearningEngine.track_pattern_outcome(fp, :success, %{domain: :osint})
    assert Map.has_key?(PatternLearningEngine.get_pattern_weights(:osint), fp)

    :ok = PatternLearningEngine.reset_learning_data(:osint)
    refute Map.has_key?(PatternLearningEngine.get_pattern_weights(:osint), fp)
  end
end
