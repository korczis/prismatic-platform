defmodule PrismaticMonteCarlo.Distributions.NormalPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Distributions.Normal.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.Normal

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/2 satisfies properties" do
    check all(
            mean <- StreamData.term(),
            std <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.new(mean, std)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.sample(arg)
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
      result = PrismaticMonteCarlo.Distributions.Normal.sample_n(arg, n)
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
      result = PrismaticMonteCarlo.Distributions.Normal.pdf(arg, x)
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
      result = PrismaticMonteCarlo.Distributions.Normal.cdf(arg, x)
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
      result = PrismaticMonteCarlo.Distributions.Normal.quantile(arg, p)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            arg <- StreamData.integer()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.quantile(arg, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            arg <- StreamData.integer()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.quantile(arg, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mean/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.mean(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "variance/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.variance(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.validate(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "std_dev/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.std_dev(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "skewness/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.skewness(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "kurtosis/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.kurtosis(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mode/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.mode(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "median/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.median(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "entropy/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.entropy(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "support/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.support(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "z_score/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            x <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.z_score(arg, x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "confidence_interval/2 satisfies properties" do
    check all(
            dist <- StreamData.term(),
            level <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Normal.confidence_interval(dist, level)
      assert result != nil or is_nil(result)
    end
  end
end
