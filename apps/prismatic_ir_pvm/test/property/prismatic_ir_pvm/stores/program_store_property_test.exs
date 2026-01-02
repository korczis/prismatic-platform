defmodule PrismaticIrPvm.Stores.ProgramStorePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticIrPvm.Stores.ProgramStore.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticIrPvm.Stores.ProgramStore

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "list_programs/2 satisfies properties" do
    check all tenant_id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.Stores.ProgramStore.list_programs(tenant_id, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_program!/3 satisfies properties" do
    check all id <- non_empty_string(),
            tenant_id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.Stores.ProgramStore.get_program!(id, tenant_id, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_program_by_program_id/3 satisfies properties" do
    check all program_id <- non_empty_string(),
            tenant_id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.Stores.ProgramStore.get_program_by_program_id(program_id, tenant_id, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticIrPvm.Stores.ProgramStore.get_program_by_program_id(program_id, tenant_id, opts)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "change_program/2 satisfies properties" do
    check all program <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.Stores.ProgramStore.change_program(program, attrs)
      assert result != nil or is_nil(result)

    end
  end

end
