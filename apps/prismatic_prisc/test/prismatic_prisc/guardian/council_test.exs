defmodule PrismaticPrisc.Guardian.CouncilTest do
  @moduledoc """
  Tests for Guardian Council governance.

  Validates:
  - 1-of-3 PAUSE authority
  - 2-of-3 ACTION quorum
  - Vote recording and tracking
  - Session management
  """

  use ExUnit.Case, async: false
  alias PrismaticPrisc.Guardian.Council
  alias PrismaticPrisc.Audit.EventStore
  alias PrismaticPrisc.StateMachine

  @guardians [:linh, :klob, :zadr]

  setup do
    start_supervised!(EventStore)
    start_supervised!({StateMachine, autostart: false})
    start_supervised!(Council)

    :ok
  end

  describe "initialization" do
    test "council starts and accepts requests" do
      # Council should be running
      assert Process.whereis(Council) != nil
    end

    test "all guardians are recognized" do
      for guardian <- @guardians do
        assert Council.valid_guardian?(guardian)
      end
    end

    test "non-guardians are rejected" do
      refute Council.valid_guardian?(:unknown)
      refute Council.valid_guardian?(:admin)
    end
  end

  describe "pause authority (1-of-3)" do
    test "any single guardian can pause" do
      for guardian <- @guardians do
        result = Council.request_pause(guardian, "Testing pause by #{guardian}")
        assert match?({:ok, :paused}, result)
      end
    end

    test "invalid guardian cannot pause" do
      result = Council.request_pause(:intruder, "Malicious pause")
      assert {:error, :invalid_guardian} = result
    end
  end

  describe "voting (2-of-3 quorum)" do
    test "single vote is recorded" do
      result = Council.vote(:linh, :expedite, "Ready to proceed")
      assert match?({:ok, :vote_recorded}, result)
    end

    test "two votes achieve quorum" do
      {:ok, :vote_recorded} = Council.vote(:linh, :expedite, "Confirmed")
      result = Council.vote(:klob, :expedite, "Seconded")

      # Two votes should trigger action
      assert match?({:ok, _}, result)
    end
  end

  describe "vote types" do
    test "expedite vote type" do
      assert {:ok, _} = Council.vote(:linh, :expedite, nil)
    end

    test "override_pause vote type" do
      assert {:ok, _} = Council.vote(:klob, :override_pause, nil)
    end

    test "emergency_execute vote type" do
      assert {:ok, _} = Council.vote(:zadr, :emergency_execute, nil)
    end

    test "invalid vote type rejected" do
      result = Council.vote(:linh, :invalid_type, nil)
      assert {:error, _} = result
    end
  end
end
