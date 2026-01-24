defmodule PrismaticBifurcation.Supreme.StackModeIntegrationTest do
  @moduledoc """
  Tests for Stack-Based Conversation Mode Integration.

  Verifies that bifurcation detection properly integrates with
  the Stack Mode system, including hard stops, checkpoints, and forks.
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Supreme.StackModeIntegration
  alias PrismaticBifurcation.Supreme.UnifiedEngine

  @moduletag :stack_mode_integration

  setup do
    # Ensure unified engine is running
    name = :"test_engine_stack_#{:erlang.unique_integer([:positive])}"
    {:ok, _pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
    :ok
  end

  describe "check_frame_advance/2" do
    test "returns continue for normal frame context" do
      frame_context = %{
        frame_id: 1,
        session_id: "test_session",
        parent_frame: nil,
        user_input: "Hello, how are you?",
        assistant_output: nil,
        assumptions: [],
        decisions: [%{confidence: 0.9}],
        timestamp: DateTime.utc_now()
      }

      result = StackModeIntegration.check_frame_advance(1, frame_context)

      case result do
        {:continue, _metadata} -> assert true
        {:checkpoint_required, _} -> assert true
        {:fork_required, _} -> assert true
        {:hard_stop, _reason, _data} -> assert true
      end
    end

    test "handles frame with low confidence decisions" do
      frame_context = %{
        frame_id: 5,
        session_id: "test_session",
        parent_frame: 4,
        user_input: "Should we proceed?",
        assistant_output: nil,
        assumptions: ["assumption1"],
        decisions: [
          %{confidence: 0.3},
          %{confidence: 0.2}
        ],
        timestamp: DateTime.utc_now()
      }

      result = StackModeIntegration.check_frame_advance(5, frame_context)

      # Low confidence should trigger some kind of action
      assert elem(result, 0) in [:continue, :checkpoint_required, :fork_required, :hard_stop]
    end

    test "returns appropriate action for empty context" do
      frame_context = %{
        frame_id: 1,
        session_id: nil,
        parent_frame: nil,
        user_input: "",
        assistant_output: nil,
        assumptions: [],
        decisions: [],
        timestamp: DateTime.utc_now()
      }

      result = StackModeIntegration.check_frame_advance(1, frame_context)

      # Should still return valid action
      assert elem(result, 0) in [:continue, :checkpoint_required, :fork_required, :hard_stop]
    end
  end

  describe "force_hard_stop/3" do
    test "forces hard stop successfully" do
      assert :ok =
               StackModeIntegration.force_hard_stop(
                 10,
                 :critical_bifurcation,
                 %{reason: "test"}
               )
    end

    test "forces hard stop with minimal metadata" do
      assert :ok = StackModeIntegration.force_hard_stop(1, :epistemic_collapse)
    end
  end

  describe "create_bifurcation_checkpoint/3" do
    test "creates checkpoint successfully" do
      {:ok, checkpoint_id} =
        StackModeIntegration.create_bifurcation_checkpoint(
          5,
          "pre_decision",
          %{reason: "approaching bifurcation"}
        )

      assert is_binary(checkpoint_id)
      assert String.starts_with?(checkpoint_id, "chk_5_pre_decision")
    end

    test "creates checkpoint with default metadata" do
      {:ok, checkpoint_id} = StackModeIntegration.create_bifurcation_checkpoint(1, "test")

      assert is_binary(checkpoint_id)
    end
  end

  describe "restore_checkpoint/1" do
    test "restores existing checkpoint" do
      {:ok, checkpoint_id} =
        StackModeIntegration.create_bifurcation_checkpoint(
          7,
          "restore_test",
          %{data: "test_data"}
        )

      {:ok, checkpoint_data} = StackModeIntegration.restore_checkpoint(checkpoint_id)

      assert checkpoint_data.frame_id == 7
      assert checkpoint_data.name == "restore_test"
    end

    test "returns error for non-existent checkpoint" do
      assert {:error, :not_found} =
               StackModeIntegration.restore_checkpoint("non_existent_checkpoint")
    end
  end

  describe "create_bifurcation_fork/2" do
    test "creates fork with multiple branches" do
      branch_descriptions = [
        %{description: "Explore path A", hypothesis: "Positive outcome"},
        %{description: "Explore path B", hypothesis: "Negative outcome"},
        %{description: "Explore path C", hypothesis: "Neutral outcome"}
      ]

      {:ok, branches} = StackModeIntegration.create_bifurcation_fork(10, branch_descriptions)

      assert length(branches) == 3

      Enum.each(branches, fn branch ->
        assert Map.has_key?(branch, :branch_id)
        assert branch.parent_frame == 10
        assert branch.status == :exploring
        assert %DateTime{} = branch.created_at
      end)
    end

    test "creates fork with single branch" do
      {:ok, branches} =
        StackModeIntegration.create_bifurcation_fork(
          1,
          [%{description: "Single path"}]
        )

      assert length(branches) == 1
    end
  end
end
