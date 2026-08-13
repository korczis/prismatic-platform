defmodule Prismatic.AIBridge.StateMachineTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Mission
  alias Prismatic.AIBridge.StateMachine

  doctest Prismatic.AIBridge.StateMachine

  test "valid happy-path transitions" do
    assert StateMachine.valid_transition?(:created, :baselining)
    assert StateMachine.valid_transition?(:ready_to_merge, :merging)
    assert StateMachine.valid_transition?(:merged, :post_merge_verification)
  end

  test "terminal statuses admit no transition" do
    for s <- Mission.terminal_statuses() do
      assert StateMachine.allowed(s) == []
      refute StateMachine.valid_transition?(s, :implementing)
    end
  end

  test "transition/2 increments lock_version and rejects invalid" do
    m = Mission.new(title: "x")
    {:ok, m} = StateMachine.transition(m, :baselining)
    assert m.status == :baselining
    assert m.lock_version == 1

    assert {:error, {:invalid_transition, :baselining, :merged}} =
             StateMachine.transition(m, :merged)
  end

  test "evaluate_stop detects budget exhaustion and terminal status" do
    m = Mission.new(title: "x", budget: [max_turns: 0])
    assert {:stop, :budget_exhausted} = StateMachine.evaluate_stop(m)

    done = %{Mission.new(title: "y") | status: :completed}
    assert {:stop, :terminal_status} = StateMachine.evaluate_stop(done)
  end

  test "a rejected transition leaves status and lock_version unchanged" do
    m = Mission.new(title: "x")

    assert {:error, {:invalid_transition, :created, :merged}} =
             StateMachine.transition(m, :merged)

    assert m.status == :created
    assert m.lock_version == 0
  end

  test "a mission can resume into every status it can be paused from" do
    # Pause was reachable from any reversible status, but resume was a static
    # subset — a mission paused during :merging or :validating had no legal way
    # back and could only be cancelled.
    for status <- Mission.statuses(),
        :paused in StateMachine.allowed(status) do
      assert StateMachine.valid_transition?(:paused, status),
             "can pause from #{status} but cannot resume into it"
    end
  end

  test "resume does not lead into terminal, irreversible or paused states" do
    resume_targets = StateMachine.allowed(:paused)

    refute :paused in resume_targets
    refute :merged in resume_targets

    for terminal <- Mission.terminal_statuses() do
      refute terminal in resume_targets, "resume must not jump straight to #{terminal}"
    end
  end

  test "a merged mission cannot be cancelled or paused" do
    # Pause/cancel are injected into every non-terminal status, and :merged is
    # deliberately non-terminal (it goes on to :post_merge_verification). That
    # made :merged -> :cancelled legal while nothing here reverts a merge, so the
    # recorded status and the repository would disagree.
    refute StateMachine.valid_transition?(:merged, :cancelled)
    refute StateMachine.valid_transition?(:merged, :paused)
    assert StateMachine.valid_transition?(:merged, :post_merge_verification)
  end

  test "every other non-terminal status still admits pause and cancel" do
    non_terminal = Mission.statuses() -- Mission.terminal_statuses()

    for s <- non_terminal -- [:merged, :paused] do
      assert :paused in StateMachine.allowed(s), "#{s} lost its pause edge"
      assert :cancelled in StateMachine.allowed(s), "#{s} lost its cancel edge"
    end
  end
end
