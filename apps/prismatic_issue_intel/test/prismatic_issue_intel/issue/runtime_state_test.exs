defmodule PrismaticIssueIntel.Issue.RuntimeStateTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue.RuntimeState

  defp populated_entry, do: %{expected: "behaves correctly", risk: :low}

  describe "validate/1" do
    test "ok when all 4 state entries have non-empty :expected" do
      state = %RuntimeState{
        cold_startup: populated_entry(),
        hot_reload: populated_entry(),
        missing_config: populated_entry(),
        partial_dependency_outage: populated_entry(),
        supervision_tree_impact: ["isolated to one worker"]
      }

      assert :ok = RuntimeState.validate(state)
    end

    test "errors when an entry has empty :expected" do
      state = %RuntimeState{
        cold_startup: %{expected: "", risk: :low},
        hot_reload: populated_entry(),
        missing_config: populated_entry(),
        partial_dependency_outage: populated_entry()
      }

      assert {:error, _} = RuntimeState.validate(state)
    end
  end
end
