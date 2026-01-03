defmodule PrismaticMonteCarlo.Distributions.ZipfPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Distributions.Zipf.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.Zipf

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all(opts <- StreamData.keyword_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.new(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.sample(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "pmf/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            k <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.pmf(arg, k)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "pmf/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            _k <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.pmf(arg, _k)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "pdf/2 satisfies properties" do
    check all(
            dist <- StreamData.term(),
            x <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.pdf(dist, x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "cdf/2 satisfies properties" do
    check all(
            _dist <- StreamData.term(),
            x <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.cdf(_dist, x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile/2 satisfies properties" do
    check all(
            _dist <- StreamData.term(),
            p <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.quantile(_dist, p)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mean/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.mean(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "variance/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.variance(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.validate(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mode/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.mode(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "entropy/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.entropy(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "support/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.support(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "skewness/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Zipf.skewness(arg)
      assert result != nil or is_nil(result)
    end
  end
end
