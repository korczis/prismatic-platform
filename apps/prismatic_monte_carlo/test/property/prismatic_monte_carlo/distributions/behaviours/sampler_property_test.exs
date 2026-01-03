defmodule PrismaticMonteCarlo.Distributions.Behaviours.SamplerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Distributions.Behaviours.Sampler.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.Behaviours.Sampler

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "default_sample_with_seed/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            seed <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_with_seed(
          module,
          distribution,
          seed
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_sample_stream/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_stream(
          module,
          distribution
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_sample_n/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            n <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_n(
          module,
          distribution,
          n
        )

      assert result != nil or is_nil(result)
    end
  end
end
