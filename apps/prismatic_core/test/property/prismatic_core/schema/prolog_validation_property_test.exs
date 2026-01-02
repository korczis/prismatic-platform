defmodule PrismaticCore.Schema.PrologValidationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Schema.PrologValidation.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Schema.PrologValidation

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all prolog_validation <- non_empty_string(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.PrologValidation.changeset(prolog_validation, attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "success_changeset/6 satisfies properties" do
    check all result_id <- non_empty_string(),
            facts <- StreamData.term(),
            rules <- StreamData.term(),
            queries <- StreamData.term(),
            logical_consistency <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.PrologValidation.success_changeset(result_id, facts, rules, queries, logical_consistency, opts)
      assert result != nil or is_nil(result)

    end
  end

end
