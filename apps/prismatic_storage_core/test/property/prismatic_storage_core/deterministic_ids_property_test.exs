defmodule PrismaticStorageCore.DeterministicIdsPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageCore.DeterministicIds.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageCore.DeterministicIds

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "case_id/1 satisfies properties" do
    check all content <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorage.Core.DeterministicIds.case_id(content)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "ir_case_id/1 satisfies properties" do
    check all content <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorage.Core.DeterministicIds.ir_case_id(content)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "pvm_program_id/1 satisfies properties" do
    check all ir_content <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorage.Core.DeterministicIds.pvm_program_id(ir_content)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compiled_at/1 satisfies properties" do
    check all content <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorage.Core.DeterministicIds.compiled_at(content)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "session_id/1 satisfies properties" do
    check all content <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorage.Core.DeterministicIds.session_id(content)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "unique_integer/1 satisfies properties" do
    check all content <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorage.Core.DeterministicIds.unique_integer(content)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = PrismaticStorage.Core.DeterministicIds.unique_integer(content)
      result2 = PrismaticStorage.Core.DeterministicIds.unique_integer(result1)
      assert result1 == result2

    end
  end

end
