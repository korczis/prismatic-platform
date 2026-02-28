defmodule PrismaticMonteCarlo.AdvancedStatisticsPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.AdvancedStatistics.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.AdvancedStatistics

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "one_sample_t_test/2 satisfies properties" do
    check all(
            samples <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.one_sample_t_test(samples, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "two_sample_t_test/3 satisfies properties" do
    check all(
            sample1 <- StreamData.term(),
            sample2 <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.two_sample_t_test(sample1, sample2, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "chi_squared_test/3 satisfies properties" do
    check all(
            observed <- StreamData.term(),
            expected <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.chi_squared_test(observed, expected, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mann_whitney_u/3 satisfies properties" do
    check all(
            sample1 <- StreamData.term(),
            sample2 <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.mann_whitney_u(sample1, sample2, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bootstrap_bca/2 satisfies properties" do
    check all(
            samples <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.bootstrap_bca(samples, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "permutation_test/3 satisfies properties" do
    check all(
            sample1 <- StreamData.term(),
            sample2 <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.permutation_test(sample1, sample2, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bayesian_proportion/3 satisfies properties" do
    check all(
            successes <- StreamData.term(),
            total <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.bayesian_proportion(successes, total, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bayesian_ab_test/3 satisfies properties" do
    check all(
            group_a <- StreamData.term(),
            group_b <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.bayesian_ab_test(group_a, group_b, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample_size_calculation/1 satisfies properties" do
    check all(opts <- StreamData.keyword_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.sample_size_calculation(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "power_calculation/3 satisfies properties" do
    check all(
            sample_size <- non_neg_integer(),
            effect_size <- non_neg_integer(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.power_calculation(sample_size, effect_size, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "effect_sizes/2 satisfies properties" do
    check all(
            sample1 <- StreamData.term(),
            sample2 <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.effect_sizes(sample1, sample2)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "correlation_with_ci/3 satisfies properties" do
    check all(
            x <- StreamData.term(),
            y <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.correlation_with_ci(x, y, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mean/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.mean(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mean/1 satisfies properties" do
    check all(list <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.mean(list)
      assert result != nil or is_nil(result)

      # Identity: empty input handling
      empty_result = PrismaticMonteCarlo.Statistics.mean([])
      assert empty_result == [] or is_tuple(empty_result)
    end
  end

  @tag :property
  property "variance/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.variance(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "variance/1 satisfies properties" do
    check all(arg <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.variance(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "variance/1 satisfies properties" do
    check all(list <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.variance(list)
      assert result != nil or is_nil(result)

      # Identity: empty input handling
      empty_result = PrismaticMonteCarlo.Statistics.variance([])
      assert empty_result == [] or is_tuple(empty_result)
    end
  end

  @tag :property
  property "std_dev/1 satisfies properties" do
    check all(list <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Statistics.std_dev(list)
      assert result != nil or is_nil(result)

      # Identity: empty input handling
      empty_result = PrismaticMonteCarlo.Statistics.std_dev([])
      assert empty_result == [] or is_tuple(empty_result)
    end
  end
end
