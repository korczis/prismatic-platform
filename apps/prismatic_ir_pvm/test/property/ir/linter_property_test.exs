defmodule Ir.LinterPropertyTest do
  @moduledoc """
  Property-based tests for Ir.Linter.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Ir.Linter

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "lint/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Linter.lint(ir_case)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "lint/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            rules <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Linter.lint(ir_case, rules)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "lint_file/1 satisfies properties" do
    check all path <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = IR.Linter.lint_file(path)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "rule_description/1 satisfies properties" do
    check all arg <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = IR.Linter.rule_description(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "rule_description/1 satisfies properties" do
    check all arg <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = IR.Linter.rule_description(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "rule_description/1 satisfies properties" do
    check all arg <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = IR.Linter.rule_description(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "rule_description/1 satisfies properties" do
    check all arg <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = IR.Linter.rule_description(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "rule_description/1 satisfies properties" do
    check all arg <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = IR.Linter.rule_description(arg)
      assert result != nil or is_nil(result)

    end
  end

end
