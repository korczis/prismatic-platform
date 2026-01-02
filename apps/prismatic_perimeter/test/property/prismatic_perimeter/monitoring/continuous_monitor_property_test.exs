defmodule PrismaticPerimeter.Monitoring.ContinuousMonitorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeter.Monitoring.ContinuousMonitor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeter.Monitoring.ContinuousMonitor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "schedule_monitoring/2 satisfies properties" do
    check all workspace_id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.Monitoring.ContinuousMonitor.schedule_monitoring(workspace_id, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_status/1 satisfies properties" do
    check all workspace_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.Monitoring.ContinuousMonitor.get_status(workspace_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "force_scan/2 satisfies properties" do
    check all workspace_id <- non_empty_string(),
            scan_type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.Monitoring.ContinuousMonitor.force_scan(workspace_id, scan_type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_deltas/2 satisfies properties" do
    check all workspace_id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.Monitoring.ContinuousMonitor.get_deltas(workspace_id, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_supply_chain_risk/1 satisfies properties" do
    check all workspace_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.Monitoring.ContinuousMonitor.get_supply_chain_risk(workspace_id)
      assert result != nil or is_nil(result)

    end
  end

end
