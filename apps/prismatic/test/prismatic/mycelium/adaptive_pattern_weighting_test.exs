defmodule Prismatic.Mycelium.AdaptivePatternWeightingTest do
  @moduledoc """
  Weight lookup, application and the weight cache of AdaptivePatternWeighting.

  The cache is the named ETS table `:adaptive_weight_cache`, created by `init/0`
  in the calling process, so this module is synchronous. Without a learned
  weight (the learning engine is not running, or has none for the pattern) a
  lookup falls back to 0.5.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.{AdaptivePatternWeighting, PatternLearningEngine}

  @table :adaptive_weight_cache

  setup do
    if :ets.whereis(@table) != :undefined, do: :ets.delete(@table)
    :ok
  end

  defp fingerprint, do: "pattern-#{System.unique_integer([:positive])}"

  defp encoded(fp), do: %{fingerprint: fp, weight: 0.5, success_metrics: %{accuracy: 0.5}}

  test "get_weight_stats/0 without a cache table names the missing cache" do
    # REGRESSION (#2110): one EtsInfo.size/1 read decides existence and size,
    # so a vanished table cannot surface as cached_weights: :undefined.
    assert AdaptivePatternWeighting.get_weight_stats() == %{
             error: "Weight cache not initialized"
           }
  end

  describe "with an initialized cache" do
    setup do
      :ok = AdaptivePatternWeighting.init()
      :ok
    end

    test "get_pattern_weight/2 falls back to 0.5 and caches the weight" do
      assert AdaptivePatternWeighting.get_pattern_weight(fingerprint(), :osint) == 0.5

      assert %{cached_weights: 1, average_weight: 0.5} =
               AdaptivePatternWeighting.get_weight_stats()
    end

    test "apply_learned_weights/3 marks the pattern as adaptively weighted" do
      fp = fingerprint()

      assert {:ok, enhanced} =
               AdaptivePatternWeighting.apply_learned_weights(%{domain: :osint}, encoded(fp))

      assert is_float(enhanced.weight)
    end

    test "apply_bulk_weights/2 answers one enhanced pattern per pair" do
      pairs = [
        {%{domain: :osint}, encoded(fingerprint())},
        {%{domain: :nabla}, encoded(fingerprint())}
      ]

      assert {:ok, [_, _]} = AdaptivePatternWeighting.apply_bulk_weights(pairs)
    end

    test "clear_cache/0 empties the cache" do
      _weight = AdaptivePatternWeighting.get_pattern_weight(fingerprint(), :osint)
      assert %{cached_weights: 1} = AdaptivePatternWeighting.get_weight_stats()

      assert :ok = AdaptivePatternWeighting.clear_cache()
      assert %{cached_weights: 0} = AdaptivePatternWeighting.get_weight_stats()
    end
  end

  describe "apply_bulk_weights/2 with a running learning engine" do
    setup do
      case Process.whereis(PatternLearningEngine) do
        nil -> start_supervised!(PatternLearningEngine)
        _running -> :ok
      end

      PatternLearningEngine.reset_learning_data(:all)
      :ok
    end

    test "applies the weight the engine learned for the pattern" do
      fp = fingerprint()
      :ok = PatternLearningEngine.track_pattern_outcome(fp, :success, %{domain: :osint})
      # The call below is handled after the cast above.
      %{^fp => learned} = PatternLearningEngine.get_pattern_weights(:osint)

      assert {:ok, [enhanced]} =
               AdaptivePatternWeighting.apply_bulk_weights([{%{domain: :osint}, encoded(fp)}])

      assert enhanced.metadata.learned_weight == learned
    end
  end
end
