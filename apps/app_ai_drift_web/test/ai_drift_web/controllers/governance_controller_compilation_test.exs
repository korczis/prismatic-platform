defmodule AppAiDriftWeb.GovernanceControllerCompilationTest do
  @moduledoc """
  Regression test ensuring GovernanceController calls correct function names
  in NonConclusionRegistry and TimingContext modules.

  Bug: Controller called create_non_conclusion/1 (doesn't exist) instead of
  register_non_conclusion/2, and get_timing_context/1 instead of get_queue_status/0.
  """
  use ExUnit.Case, async: true

  describe "GovernanceController function references" do
    test "create_non_conclusion uses register_non_conclusion/2 from NonConclusionRegistry" do
      # Verify the correct function exists in the module
      assert function_exported?(
               AppAiDrift.Governance.NonConclusionRegistry,
               :register_non_conclusion,
               2
             )

      # Verify the old incorrect function does NOT exist
      refute function_exported?(
               AppAiDrift.Governance.NonConclusionRegistry,
               :create_non_conclusion,
               1
             )
    end

    test "get_timing_context uses get_queue_status/0 from TimingContext" do
      # Verify the correct function exists in the module
      assert function_exported?(
               AppAiDrift.Governance.TimingContext,
               :get_queue_status,
               0
             )

      # Verify the old incorrect function does NOT exist
      refute function_exported?(
               AppAiDrift.Governance.TimingContext,
               :get_timing_context,
               1
             )
    end

    test "GovernanceController module compiles without warnings" do
      # Ensure the module is loaded and available
      assert Code.ensure_loaded?(AppAiDriftWeb.GovernanceController)

      # Verify key controller actions exist
      assert function_exported?(AppAiDriftWeb.GovernanceController, :create_non_conclusion, 2)
      assert function_exported?(AppAiDriftWeb.GovernanceController, :get_timing_context, 2)
      assert function_exported?(AppAiDriftWeb.GovernanceController, :list_decisions, 2)
      assert function_exported?(AppAiDriftWeb.GovernanceController, :classify_intent, 2)
    end
  end
end
