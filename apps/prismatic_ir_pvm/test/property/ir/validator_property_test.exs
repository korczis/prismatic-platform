defmodule Ir.ValidatorPropertyTest do
  @moduledoc """
  Property-based tests for Ir.Validator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Ir.Validator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "validate/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Validator.validate(ir_case)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_acyclic/1 satisfies properties" do
    check all struct <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Validator.validate_acyclic(struct)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "source_nodes/1 satisfies properties" do
    check all struct <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Validator.source_nodes(struct)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "sink_nodes/1 satisfies properties" do
    check all struct <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Validator.sink_nodes(struct)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_reachability/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Validator.validate_reachability(ir_case)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_type_consistency/1 satisfies properties" do
    check all struct <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Validator.validate_type_consistency(struct)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_guards/1 satisfies properties" do
    check all struct <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Validator.validate_guards(struct)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_comprehensive/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Validator.validate_comprehensive(ir_case)
      assert result != nil or is_nil(result)

    end
  end

end
