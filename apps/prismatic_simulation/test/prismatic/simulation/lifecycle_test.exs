defmodule Prismatic.Simulation.LifecycleTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.Lifecycle

  describe "allowed?/2" do
    test "permits exactly the documented transitions" do
      allowed = [
        {:initialized, :running},
        {:initialized, :failed},
        {:running, :paused},
        {:running, :completed},
        {:running, :failed},
        {:paused, :running},
        {:paused, :failed}
      ]

      for {from, to} <- allowed do
        assert Lifecycle.allowed?(from, to), "expected #{from} → #{to} to be allowed"
      end
    end

    test "terminal states accept no transitions at all" do
      for terminal <- [:completed, :failed],
          to <- [:initialized, :running, :paused, :completed, :failed] do
        refute Lifecycle.allowed?(terminal, to),
               "expected #{terminal} → #{to} to be refused"
      end
    end

    test "refuses transitions that skip the running state" do
      refute Lifecycle.allowed?(:initialized, :paused)
      refute Lifecycle.allowed?(:initialized, :completed)
    end

    test "refuses going back to initialized from anywhere" do
      for from <- [:running, :paused, :completed, :failed] do
        refute Lifecycle.allowed?(from, :initialized)
      end
    end

    test "an unknown status is refused rather than crashing" do
      refute Lifecycle.allowed?(:no_such_status, :running)
    end
  end

  describe "reserved event types" do
    test "every lifecycle event is recognised as reserved" do
      for type <- Lifecycle.reserved_event_types() do
        assert Lifecycle.reserved_event_type?(type)
      end
    end

    test "a domain event type is not reserved" do
      refute Lifecycle.reserved_event_type?(:counter_incremented)
      refute Lifecycle.reserved_event_type?("simulation_started")
    end

    test "the reserved set is exactly the six lifecycle events" do
      assert Enum.sort(Lifecycle.reserved_event_types()) ==
               Enum.sort([
                 :simulation_initialized,
                 :simulation_started,
                 :simulation_paused,
                 :simulation_resumed,
                 :simulation_completed,
                 :simulation_failed
               ])
    end
  end

  describe "status_for_event/1" do
    test "maps each reserved event to the status it produces" do
      assert Lifecycle.status_for_event(:simulation_initialized) == :initialized
      assert Lifecycle.status_for_event(:simulation_started) == :running
      assert Lifecycle.status_for_event(:simulation_paused) == :paused
      assert Lifecycle.status_for_event(:simulation_resumed) == :running
      assert Lifecycle.status_for_event(:simulation_completed) == :completed
      assert Lifecycle.status_for_event(:simulation_failed) == :failed
    end

    test "returns nil for a domain event" do
      assert Lifecycle.status_for_event(:counter_incremented) == nil
    end

    # Resuming and starting both land on :running, which is what makes
    # paused → running legal without a separate status.
    test "started and resumed both produce :running" do
      assert Lifecycle.status_for_event(:simulation_started) ==
               Lifecycle.status_for_event(:simulation_resumed)
    end
  end

  describe "event_type_for/1" do
    test "maps each lifecycle action to its reserved event type" do
      assert Lifecycle.event_type_for(:started) == :simulation_started
      assert Lifecycle.event_type_for(:paused) == :simulation_paused
      assert Lifecycle.event_type_for(:resumed) == :simulation_resumed
      assert Lifecycle.event_type_for(:completed) == :simulation_completed
      assert Lifecycle.event_type_for(:failed) == :simulation_failed
      assert Lifecycle.event_type_for(:initialized) == :simulation_initialized
    end

    test "returns nil for an unknown action" do
      assert Lifecycle.event_type_for(:teleported) == nil
    end

    test "every produced event type is itself reserved" do
      for action <- [:started, :paused, :resumed, :completed, :failed, :initialized] do
        assert action |> Lifecycle.event_type_for() |> Lifecycle.reserved_event_type?()
      end
    end
  end
end
