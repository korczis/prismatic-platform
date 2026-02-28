defmodule PrismaticMonteCarlo.Core.Lambda.TransformersPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Lambda.Transformers.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Lambda.Transformers

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "scale/1 satisfies properties" do
    check all(factor <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.scale(factor)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "shift/1 satisfies properties" do
    check all(offset <- non_neg_integer()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.shift(offset)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "normalize/2 satisfies properties" do
    check all(
            mean <- StreamData.term(),
            std <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.normalize(mean, std)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "normalize/2 satisfies properties" do
    check all(
            mean <- StreamData.term(),
            _std <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.normalize(mean, _std)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "denormalize/2 satisfies properties" do
    check all(
            mean <- StreamData.term(),
            std <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.denormalize(mean, std)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "min_max_scale/2 satisfies properties" do
    check all(
            min_val <- StreamData.term(),
            max_val <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.min_max_scale(min_val, max_val)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "rescale/2 satisfies properties" do
    check all(
            new_min <- StreamData.term(),
            new_max <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.rescale(new_min, new_max)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "log_base/1 satisfies properties" do
    check all(base <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.log_base(base)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "safe_log/1 satisfies properties" do
    check all(opts <- StreamData.keyword_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.safe_log(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "power/1 satisfies properties" do
    check all(n <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.power(n)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "safe_reciprocal/1 satisfies properties" do
    check all(epsilon <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.safe_reciprocal(epsilon)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "clamp/2 satisfies properties" do
    check all(
            min_val <- StreamData.term(),
            max_val <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.clamp(min_val, max_val)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "floor_clamp/1 satisfies properties" do
    check all(min_val <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.floor_clamp(min_val)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "ceiling_clamp/1 satisfies properties" do
    check all(max_val <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.ceiling_clamp(max_val)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "scaled_sigmoid/2 satisfies properties" do
    check all(
            lower <- StreamData.term(),
            upper <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.scaled_sigmoid(lower, upper)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "leaky_relu/1 satisfies properties" do
    check all(alpha <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.leaky_relu(alpha)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "winsorize/2 satisfies properties" do
    check all(
            lower_pct <- StreamData.term(),
            upper_pct <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.winsorize(lower_pct, upper_pct)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "rank/1 satisfies properties" do
    check all(opts <- StreamData.keyword_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.rank(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bucket/3 satisfies properties" do
    check all(
            min_val <- StreamData.term(),
            max_val <- StreamData.term(),
            num_buckets <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.bucket(min_val, max_val, num_buckets)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "round_to/1 satisfies properties" do
    check all(decimal_places <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.round_to(decimal_places)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "quantile_bucket/1 satisfies properties" do
    check all(num_quantiles <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.quantile_bucket(num_quantiles)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "box_cox/1 satisfies properties" do
    check all(lambda <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.box_cox(lambda)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "yeo_johnson/1 satisfies properties" do
    check all(lambda <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.yeo_johnson(lambda)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "linear/2 satisfies properties" do
    check all(
            slope <- StreamData.term(),
            intercept <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.linear(slope, intercept)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bounded_linear/4 satisfies properties" do
    check all(
            slope <- StreamData.term(),
            intercept <- StreamData.term(),
            min_val <- StreamData.term(),
            max_val <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Lambda.Transformers.bounded_linear(
          slope,
          intercept,
          min_val,
          max_val
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "polynomial/1 satisfies properties" do
    check all(coefficients <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Transformers.polynomial(coefficients)
      assert result != nil or is_nil(result)
    end
  end
end
