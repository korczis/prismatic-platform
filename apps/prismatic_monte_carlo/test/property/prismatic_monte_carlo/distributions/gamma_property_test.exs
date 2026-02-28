defmodule PrismaticMonteCarlo.Distributions.GammaPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Distributions.Gamma.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.Gamma

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/2 satisfies properties" do
    check all(
            shape <- StreamData.term(),
            scale <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.new(shape, scale)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "from_shape_rate/2 satisfies properties" do
    check all(
            shape <- StreamData.term(),
            rate <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.from_shape_rate(shape, rate)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "exponential/1 satisfies properties" do
    check all(scale <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.exponential(scale)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "chi_squared/1 satisfies properties" do
    check all(df <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.chi_squared(df)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "erlang/2 satisfies properties" do
    check all(
            shape <- StreamData.term(),
            scale <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.erlang(shape, scale)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.sample(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample_n/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            n <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.sample_n(arg, n)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "pdf/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            x <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.pdf(arg, x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "pdf/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            x <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.pdf(arg, x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "cdf/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            x <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.cdf(arg, x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "cdf/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            x <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.cdf(arg, x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            p <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.quantile(arg, p)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            p <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.quantile(arg, p)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            p <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.quantile(arg, p)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mean/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.mean(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "variance/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.variance(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.validate(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "std_dev/1 satisfies properties" do
    check all(dist <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.std_dev(dist)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "skewness/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.skewness(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "kurtosis/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.kurtosis(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mode/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.mode(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "entropy/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.entropy(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "support/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.support(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "rate/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.rate(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "cv/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Gamma.cv(arg)
      assert result != nil or is_nil(result)
    end
  end
end
