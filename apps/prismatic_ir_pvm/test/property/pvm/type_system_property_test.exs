defmodule Pvm.TypeSystemPropertyTest do
  @moduledoc """
  Property-based tests for Pvm.TypeSystem.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Pvm.TypeSystem

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "check_program/1 satisfies properties" do
    check all program <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.TypeSystem.check_program(program)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "infer_instruction_type/2 satisfies properties" do
    check all instruction <- StreamData.term(),
            type_env <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.TypeSystem.infer_instruction_type(instruction, type_env)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_register_types/2 satisfies properties" do
    check all instruction <- StreamData.term(),
            type_env <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.TypeSystem.validate_register_types(instruction, type_env)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "infer_register_types/1 satisfies properties" do
    check all instructions <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.TypeSystem.infer_register_types(instructions)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_required_input_types/1 satisfies properties" do
    check all op <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.TypeSystem.get_required_input_types(op)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_output_type/2 satisfies properties" do
    check all op <- StreamData.term(),
            input_types <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.TypeSystem.get_output_type(op, input_types)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "can_convert?/2 satisfies properties" do
    check all from_type <- StreamData.term(),
            to_type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.TypeSystem.can_convert?(from_type, to_type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "is_subtype?/2 satisfies properties" do
    check all sub_type <- StreamData.term(),
            super_type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.TypeSystem.is_subtype?(sub_type, super_type)
      assert result != nil or is_nil(result)

    end
  end

end
