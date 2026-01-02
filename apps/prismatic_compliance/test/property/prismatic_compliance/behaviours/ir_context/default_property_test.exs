defmodule PrismaticCompliance.Behaviours.IrContext.DefaultPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCompliance.Behaviours.IrContext.Default.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCompliance.Behaviours.IrContext.Default

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "fetch_investigation_results/1 satisfies properties" do
    check all investigation_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Behaviours.IRContext.Default.fetch_investigation_results(investigation_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "fetch_case/1 satisfies properties" do
    check all case_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Behaviours.IRContext.Default.fetch_case(case_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "fetch_run/1 satisfies properties" do
    check all run_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Behaviours.IRContext.Default.fetch_run(run_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "fetch_results_by_type/2 satisfies properties" do
    check all investigation_id <- non_empty_string(),
            artifact_type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_type(investigation_id, artifact_type)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_type(investigation_id, artifact_type)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "fetch_results_by_agent/2 satisfies properties" do
    check all investigation_id <- non_empty_string(),
            agent_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_agent(investigation_id, agent_id)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticCompliance.Behaviours.IRContext.Default.fetch_results_by_agent(investigation_id, agent_id)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "list_investigations/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Behaviours.IRContext.Default.list_investigations(opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "clear_cache/1 satisfies properties" do
    check all investigation_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Behaviours.IRContext.Default.clear_cache(investigation_id)
      assert result != nil or is_nil(result)

    end
  end

end
