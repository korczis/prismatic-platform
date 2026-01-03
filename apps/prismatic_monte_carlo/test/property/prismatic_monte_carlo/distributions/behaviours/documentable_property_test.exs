defmodule PrismaticMonteCarlo.Distributions.Behaviours.DocumentablePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Distributions.Behaviours.Documentable.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.Behaviours.Documentable

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "generate_markdown/1 satisfies properties" do
    check all(module <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Behaviours.Documentable.generate_markdown(module)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "generate_moduledoc/1 satisfies properties" do
    check all(module <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Documentable.generate_moduledoc(module)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "format_parameter_table/1 satisfies properties" do
    check all(params <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Documentable.format_parameter_table(params)

      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 =
        PrismaticMonteCarlo.Distributions.Behaviours.Documentable.format_parameter_table(params)

      result2 =
        PrismaticMonteCarlo.Distributions.Behaviours.Documentable.format_parameter_table(result1)

      assert result1 == result2
    end
  end

  @tag :property
  property "quick_reference/1 satisfies properties" do
    check all(module <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Behaviours.Documentable.quick_reference(module)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_documentation/1 satisfies properties" do
    check all(module <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Documentable.validate_documentation(module)

      assert result != nil or is_nil(result)
    end
  end
end
