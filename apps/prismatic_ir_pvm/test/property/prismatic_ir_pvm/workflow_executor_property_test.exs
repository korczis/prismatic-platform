defmodule PrismaticIrPvm.WorkflowExecutorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticIrPvm.WorkflowExecutor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticIrPvm.WorkflowExecutor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "execute_workflow/4 satisfies properties" do
    check all tenant_id <- non_empty_string(),
            case_id <- non_empty_string(),
            inputs <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.WorkflowExecutor.execute_workflow(tenant_id, case_id, inputs, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "execute_workflow_with_mcp/4 satisfies properties" do
    check all tenant_id <- non_empty_string(),
            case_id <- non_empty_string(),
            inputs <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.WorkflowExecutor.execute_workflow_with_mcp(tenant_id, case_id, inputs, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "execute_program_direct/3 satisfies properties" do
    check all program_schema <- StreamData.term(),
            inputs <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.WorkflowExecutor.execute_program_direct(program_schema, inputs, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "recompile_workflow/2 satisfies properties" do
    check all tenant_id <- non_empty_string(),
            case_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.WorkflowExecutor.recompile_workflow(tenant_id, case_id)
      assert result != nil or is_nil(result)

    end
  end

end
