defmodule PrismaticIssueIntel.Issue.CoordinationTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue.Coordination

  describe "validate/1" do
    test "returns :ok when wt_risk_score is in 0..100" do
      assert :ok = Coordination.validate(%Coordination{wt_risk_score: 42})
    end

    test "ok for boundary values 0 and 100" do
      assert :ok = Coordination.validate(%Coordination{wt_risk_score: 0})
      assert :ok = Coordination.validate(%Coordination{wt_risk_score: 100})
    end

    test "errors when wt_risk_score is out of range" do
      assert {:error, _} = Coordination.validate(%Coordination{wt_risk_score: 101})
      assert {:error, _} = Coordination.validate(%Coordination{wt_risk_score: -1})
    end

    test "errors when wt_risk_score is not an integer" do
      assert {:error, _} = Coordination.validate(%Coordination{wt_risk_score: "high"})
    end
  end
end
