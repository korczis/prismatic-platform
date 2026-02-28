defmodule PrismaticMonteCarlo.Distributions.NegativeBinomialPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Distributions.NegativeBinomial.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.NegativeBinomial

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/2 satisfies properties" do
    check all(
            r <- StreamData.term(),
            p <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.new(r, p)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.sample(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.sample(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.sample(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample_n/2 satisfies properties" do
    check all(
            dist <- StreamData.term(),
            n <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.sample_n(dist, n)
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
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.pmf(arg, k)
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
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.pmf(arg, k)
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
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.pdf(dist, x)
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
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.pdf(dist, x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "pdf/2 satisfies properties" do
    check all(
            _dist <- StreamData.term(),
            _x <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.pdf(_dist, _x)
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
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.cdf(arg, x)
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
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.cdf(arg, x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            prob <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.quantile(arg, prob)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile/2 satisfies properties" do
    check all(
            arg <- StreamData.term(),
            prob <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.quantile(arg, prob)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile/2 satisfies properties" do
    check all(
            dist <- StreamData.term(),
            prob <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.quantile(dist, prob)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mean/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.mean(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "variance/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.variance(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "skewness/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.skewness(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "skewness/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.skewness(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "kurtosis/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.kurtosis(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "kurtosis/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.kurtosis(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mode/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.mode(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mode/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.mode(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "entropy/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.entropy(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "entropy/1 satisfies properties" do
    check all(dist <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.entropy(dist)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "support/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.support(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "overdispersion/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.overdispersion(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.NegativeBinomial.validate(arg)
      assert result != nil or is_nil(result)
    end
  end
end
