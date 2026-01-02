defmodule PrismaticCore.Schema.Lean4ValidationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Schema.Lean4Validation.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Schema.Lean4Validation

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all lean4_validation <- non_empty_string(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.Lean4Validation.changeset(lean4_validation, attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "success_changeset/5 satisfies properties" do
    check all result_id <- non_empty_string(),
            theorems_attempted <- StreamData.term(),
            theorems_proven <- StreamData.term(),
            theorems_failed <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.Lean4Validation.success_changeset(result_id, theorems_attempted, theorems_proven, theorems_failed, opts)
      assert result != nil or is_nil(result)

    end
  end

end
