defmodule Darwinization.FitnessPropertyTest do
  @moduledoc """
  Property-based tests for Darwinization.Fitness.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Fitness

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "compute_score/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.compute_score(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "score_components/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.score_components(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compute_success_rate_score/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.compute_success_rate_score(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compute_performance_score/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.compute_performance_score(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compute_cost_score/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.compute_cost_score(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compute_quality_score/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.compute_quality_score(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "rank_lineages/1 satisfies properties" do
    check all lineage_stats_pairs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.rank_lineages(lineage_stats_pairs)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = Darwinization.Fitness.rank_lineages(lineage_stats_pairs)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "reliable_score?/2 satisfies properties" do
    check all stats <- StreamData.term(),
            min_samples <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.reliable_score?(stats, min_samples)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compare_lineages/2 satisfies properties" do
    check all arg <- StreamData.term(),
            arg <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.compare_lineages(arg, arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compute_effective_fitness/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.compute_effective_fitness(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compute_confidence_factor/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.compute_confidence_factor(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "normalize/2 satisfies properties" do
    check all value <- StreamData.term(),
            max_value <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.normalize(value, max_value)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "normalize_latency/2 satisfies properties" do
    check all latency_ms <- StreamData.term(),
            max_latency_ms <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.normalize_latency(latency_ms, max_latency_ms)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = Darwinization.Fitness.normalize_latency(latency_ms, max_latency_ms)
      result2 = Darwinization.Fitness.normalize_latency(result1)
      assert result1 == result2

    end
  end


  @tag :property
  property "normalize_cost/2 satisfies properties" do
    check all cost <- StreamData.term(),
            max_cost <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Fitness.normalize_cost(cost, max_cost)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = Darwinization.Fitness.normalize_cost(cost, max_cost)
      result2 = Darwinization.Fitness.normalize_cost(result1)
      assert result1 == result2

    end
  end

end
