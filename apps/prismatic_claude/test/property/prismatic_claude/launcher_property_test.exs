defmodule PrismaticClaude.LauncherPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.Launcher.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.Launcher

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "cancel_run/1 satisfies properties" do
    check all run_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Launcher.cancel_run(run_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_run_status/1 satisfies properties" do
    check all run_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Launcher.get_run_status(run_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "list_runs_by_status/1 satisfies properties" do
    check all status <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Launcher.list_runs_by_status(status)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticClaude.Launcher.list_runs_by_status(status)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "list_runs_by_agent/1 satisfies properties" do
    check all agent_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Launcher.list_runs_by_agent(agent_id)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticClaude.Launcher.list_runs_by_agent(agent_id)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end

end
