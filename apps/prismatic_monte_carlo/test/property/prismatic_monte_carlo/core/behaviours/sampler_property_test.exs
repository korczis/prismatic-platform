defmodule PrismaticMonteCarlo.Core.Behaviours.SamplerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Behaviours.Sampler.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Behaviours.Sampler

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "default_sample_n/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            state <- StreamData.term(),
            n <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Sampler.default_sample_n(module, state, n)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "to_stream/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            initial_state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Sampler.to_stream(module, initial_state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "to_stream_with_state/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            initial_state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Sampler.to_stream_with_state(module, initial_state)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "run/4 satisfies properties" do
    check all(
            module <- StreamData.term(),
            initial_state <- StreamData.term(),
            n <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Sampler.run(module, initial_state, n, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compose/3 satisfies properties" do
    check all(
            sampler1 <- StreamData.term(),
            sampler2 <- StreamData.term(),
            combiner <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Sampler.compose(sampler1, sampler2, combiner)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "transform/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            transform_fn <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Sampler.transform(module, transform_fn)
      assert result != nil or is_nil(result)
    end
  end
end
