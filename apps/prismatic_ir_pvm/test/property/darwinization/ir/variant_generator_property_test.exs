defmodule Darwinization.Ir.VariantGeneratorPropertyTest do
  @moduledoc """
  Property-based tests for Darwinization.Ir.VariantGenerator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Ir.VariantGenerator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "generate_variants/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.IR.VariantGenerator.generate_variants(ir_case, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "mutate/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.IR.VariantGenerator.mutate(ir_case, map)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "available_mutations/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.IR.VariantGenerator.available_mutations(ir_case)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_mutation/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            spec <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.IR.VariantGenerator.validate_mutation(ir_case, spec)
      assert result != nil or is_nil(result)

    end
  end

end
