defmodule PrismaticPrisc.StateMachineTest do
  @moduledoc """
  Tests for PriSC State Machine.

  Validates:
  - State transitions (ALIVE → PENDING → FINALIZING → EXECUTED)
  - Heartbeat processing and life resets
  - Pause functionality
  - Timeline enforcement
  - Edge cases and error handling
  """

  use ExUnit.Case, async: false
  alias PrismaticPrisc.StateMachine
  alias PrismaticPrisc.Audit.EventStore

  setup do
    # Start required services
    start_supervised!(EventStore)
    start_supervised!({StateMachine, autostart: false})

    :ok
  end

  describe "initialization" do
    test "starts in alive state" do
      assert :alive = StateMachine.get_state()
    end

    test "get_status returns detailed info" do
      status = StateMachine.get_status()
      assert status.state == :alive
      assert %DateTime{} = status.entered_at
      assert status.paused == false
    end
  end

  describe "heartbeat processing" do
    test "valid heartbeat maintains alive" do
      heartbeat = %{
        type: :git_commit,
        timestamp: DateTime.utc_now(),
        signature: "valid_sig",
        payload: %{commit: "abc123"}
      }

      assert {:ok, :alive} = StateMachine.submit_heartbeat(heartbeat)
    end

    test "multiple heartbeat types accepted" do
      types = [:git_commit, :pgp_email, :mobile_ping, :physical_presence, :video_proof]

      for type <- types do
        heartbeat = %{
          type: type,
          timestamp: DateTime.utc_now(),
          signature: "sig_#{type}",
          payload: %{}
        }

        assert {:ok, :alive} = StateMachine.submit_heartbeat(heartbeat)
      end
    end

    test "heartbeat without signature is rejected" do
      heartbeat = %{type: :git_commit, timestamp: DateTime.utc_now()}
      assert {:error, :missing_signature} = StateMachine.submit_heartbeat(heartbeat)
    end

    test "heartbeat without type is rejected" do
      heartbeat = %{signature: "sig", timestamp: DateTime.utc_now()}
      assert {:error, :missing_type} = StateMachine.submit_heartbeat(heartbeat)
    end
  end

  describe "pause functionality" do
    test "guardian_pause/2 sets paused state" do
      assert {:ok, :paused} = StateMachine.guardian_pause(:linh, "Testing pause")
      assert StateMachine.paused?() == true
    end

    test "different guardians can pause" do
      for guardian <- [:linh, :klob, :zadr] do
        assert {:ok, :paused} = StateMachine.guardian_pause(guardian, "Test")
      end
    end

    test "pause info in status" do
      {:ok, :paused} = StateMachine.guardian_pause(:klob, "Review needed")

      status = StateMachine.get_status()
      assert status.paused == true
      assert status.pause_info.guardian == :klob
      assert status.pause_info.reason == "Review needed"
    end
  end

  describe "guardian voting" do
    test "single vote is recorded" do
      assert {:ok, :vote_recorded} = StateMachine.guardian_vote(:linh, :expedite)
    end

    test "second vote from same guardian same day is rejected" do
      {:ok, :vote_recorded} = StateMachine.guardian_vote(:linh, :expedite)
      result = StateMachine.guardian_vote(:linh, :expedite)
      assert {:error, :already_voted} = result
    end

    test "different guardians can vote" do
      {:ok, :vote_recorded} = StateMachine.guardian_vote(:linh, :expedite)
      result = StateMachine.guardian_vote(:klob, :expedite)
      # Second vote triggers action
      assert match?({:ok, _}, result)
    end
  end

  describe "decision inputs" do
    test "submit_decision_input returns probability" do
      input = %{
        type: :guardian_report,
        death_probability: 0.5
      }

      {:ok, probability} = StateMachine.submit_decision_input(input)
      assert is_float(probability)
    end

    test "multiple inputs affect probability" do
      input1 = %{type: :social_silence, death_probability: 0.3}
      input2 = %{type: :obituary_detection, death_probability: 0.9}

      {:ok, prob1} = StateMachine.submit_decision_input(input1)
      {:ok, prob2} = StateMachine.submit_decision_input(input2)

      # Probability should change with more evidence
      assert prob1 != prob2
    end
  end

  describe "state queries" do
    test "get_death_probability returns float" do
      prob = StateMachine.get_death_probability()
      assert is_float(prob)
      assert prob >= 0.0
      assert prob <= 1.0
    end

    test "time_until_transition returns info" do
      result = StateMachine.time_until_transition()
      assert match?({:alive_to_pending, _seconds}, result)
    end
  end

  describe "expedite and emergency execution" do
    test "expedite_execution from non-finalizing state returns error" do
      # We're in :alive state
      result = StateMachine.expedite_execution()
      assert {:error, {:invalid_state, :alive}} = result
    end

    test "emergency_execute works from any non-executed state" do
      result = StateMachine.emergency_execute()
      assert {:ok, :executed} = result
    end
  end
end
