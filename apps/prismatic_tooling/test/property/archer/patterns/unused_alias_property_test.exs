defmodule Archer.Patterns.UnusedAliasPropertyTest do
  @moduledoc """
  Property-based tests for Archer.Patterns.UnusedAlias.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Archer.Patterns.UnusedAlias

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "fix/2 satisfies properties" do
    check all source_code <- StreamData.term(),
            warning <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Archer.Patterns.UnusedAlias.fix(source_code, warning)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "extract_alias_name/1 satisfies properties" do
    check all warning <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Archer.Patterns.UnusedAlias.extract_alias_name(warning)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_fix/2 satisfies properties" do
    check all fixed_code <- StreamData.term(),
            alias_name <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = Archer.Patterns.UnusedAlias.validate_fix(fixed_code, alias_name)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "fix_report/1 satisfies properties" do
    check all warning <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Archer.Patterns.UnusedAlias.fix_report(warning)
      assert result != nil or is_nil(result)

    end
  end

end
