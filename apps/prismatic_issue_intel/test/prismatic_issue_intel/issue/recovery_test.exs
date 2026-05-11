defmodule PrismaticIssueIntel.Issue.RecoveryTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue.Recovery

  describe "validate/1" do
    test "ok for a well-formed Recovery struct" do
      r = %Recovery{
        failure_mode: "service unavailable",
        revert_steps: ["step 1", "step 2"],
        verification_commands: ["mix test"],
        estimated_recovery_minutes: 30,
        requires_manual_intervention: false
      }

      assert :ok = Recovery.validate(r)
    end

    test "errors when failure_mode is missing" do
      r = %Recovery{
        failure_mode: "",
        revert_steps: ["step"],
        estimated_recovery_minutes: 5
      }

      assert {:error, _} = Recovery.validate(r)
    end

    test "errors when revert_steps is empty" do
      r = %Recovery{
        failure_mode: "x",
        revert_steps: [],
        estimated_recovery_minutes: 5
      }

      assert {:error, _} = Recovery.validate(r)
    end
  end
end
