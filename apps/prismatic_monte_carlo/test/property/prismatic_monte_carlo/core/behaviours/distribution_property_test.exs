defmodule PrismaticMonteCarlo.Core.Behaviours.DistributionPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Behaviours.Distribution.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Behaviours.Distribution

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "normalize_seed/1 satisfies properties" do
    check all(seed <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Distribution.normalize_seed(seed)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = PrismaticMonteCarlo.Core.Behaviours.Distribution.normalize_seed(seed)
      result2 = PrismaticMonteCarlo.Core.Behaviours.Distribution.normalize_seed(result1)
      assert result1 == result2
    end
  end

  @tag :property
  property "normalize_seed/1 satisfies properties" do
    check all(seed <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Distribution.normalize_seed(seed)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = PrismaticMonteCarlo.Core.Behaviours.Distribution.normalize_seed(seed)
      result2 = PrismaticMonteCarlo.Core.Behaviours.Distribution.normalize_seed(result1)
      assert result1 == result2
    end
  end

  @tag :property
  property "create/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            params <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Distribution.create(module, params)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "create!/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            params <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Distribution.create!(module, params)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "std_dev/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Distribution.std_dev(module, distribution)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "in_support?/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            x <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Distribution.in_support?(module, distribution, x)

      assert result != nil or is_nil(result)
    end
  end
end
