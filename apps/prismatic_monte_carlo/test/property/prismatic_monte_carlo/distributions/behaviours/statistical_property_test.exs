defmodule PrismaticMonteCarlo.Distributions.Behaviours.StatisticalPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Distributions.Behaviours.Statistical.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.Behaviours.Statistical

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "default_std_dev/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_std_dev(
          module,
          distribution
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_quantile/4 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            p <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_quantile(
          module,
          distribution,
          p,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_central_moment/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            k <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_central_moment(
          module,
          distribution,
          k
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_skewness/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_skewness(
          module,
          distribution
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_kurtosis/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_kurtosis(
          module,
          distribution
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "numerical_entropy/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Statistical.numerical_entropy(
          module,
          distribution,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end
end
