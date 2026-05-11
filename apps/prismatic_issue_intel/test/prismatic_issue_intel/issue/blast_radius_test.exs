defmodule PrismaticIssueIntel.Issue.BlastRadiusTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue.BlastRadius

  describe "validate/1" do
    test "returns :ok when worst_case_scenario is a sufficiently long binary" do
      br = %BlastRadius{
        worst_case_scenario: String.duplicate("x", 80),
        potentially_affected_systems: ["a"],
        data_at_risk: [],
        transitive_module_count: 1
      }

      assert :ok = BlastRadius.validate(br)
    end

    test "errors when worst_case_scenario is nil" do
      br = %BlastRadius{worst_case_scenario: nil}
      assert {:error, _} = BlastRadius.validate(br)
    end

    test "errors when worst_case_scenario is too short" do
      br = %BlastRadius{worst_case_scenario: "tiny"}
      assert {:error, _} = BlastRadius.validate(br)
    end
  end
end
