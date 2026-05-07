defmodule PrismaticNabla.Core.RecursionManagerTest do
  @moduledoc """
  Tests for the RecursionManager - manages recursive introspection and prevents infinite loops.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Core.RecursionManager
  alias PrismaticNabla.Types.EpistemicState

  describe "new/2" do
    test "creates manager with default max_depth" do
      manager = RecursionManager.new()

      assert manager.max_depth == 50
      assert manager.current_depth == 0
      assert manager.recursion_stack == []
      assert MapSet.size(manager.visited_states) == 0
      assert manager.start_time == nil
    end

    test "creates manager with custom max_depth" do
      manager = RecursionManager.new(10)

      assert manager.max_depth == 10
    end

    test "creates manager with custom timeout" do
      manager = RecursionManager.new(50, timeout_ms: 60_000)

      assert manager.timeout_ms == 60_000
    end

    test "creates manager with cycle detection disabled" do
      manager = RecursionManager.new(50, cycle_detection: false)

      assert manager.config.cycle_detection_enabled == false
    end

    test "creates manager with custom hash algorithm" do
      manager = RecursionManager.new(50, hash_algorithm: :sha256)

      assert manager.config.state_hash_algorithm == :sha256
    end
  end

  describe "enter_recursion/3" do
    test "successfully enters first recursion level" do
      manager = RecursionManager.new(10)

      {:ok, updated} = RecursionManager.enter_recursion(manager, 1, %{test: true})

      assert updated.current_depth == 1
      assert length(updated.recursion_stack) == 1
      assert MapSet.size(updated.visited_states) == 1
      assert updated.start_time != nil
    end

    test "increments depth on each entry" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{ctx: 1})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{ctx: 2})
      {:ok, m3} = RecursionManager.enter_recursion(m2, 3, %{ctx: 3})

      assert m1.current_depth == 1
      assert m2.current_depth == 2
      assert m3.current_depth == 3
    end

    test "builds recursion stack correctly" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{level: 1})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{level: 2})

      assert length(m2.recursion_stack) == 2

      [top | [bottom | _]] = m2.recursion_stack
      assert top.level == 2
      assert bottom.level == 1
    end

    test "terminates when max_depth exceeded" do
      manager = RecursionManager.new(2)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{})

      result = RecursionManager.enter_recursion(m2, 3, %{})

      assert {:terminate, :max_depth} = result
    end

    test "terminates on cycle detection" do
      manager = RecursionManager.new(10, cycle_detection: true)

      # First entry
      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{value: "same"})

      # Same state should be detected as cycle
      result = RecursionManager.enter_recursion(m1, 1, %{value: "same"})

      assert {:terminate, :cycle_detected} = result
    end

    test "allows same level with different context" do
      manager = RecursionManager.new(10, cycle_detection: true)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{value: "first"})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 1, %{value: "second"})

      assert m2.current_depth == 2
    end

    test "handles infinity level" do
      manager = RecursionManager.new(50)

      {:ok, updated} = RecursionManager.enter_recursion(manager, :infinity, %{})

      assert length(updated.recursion_stack) == 1
      [context | _] = updated.recursion_stack
      assert context.level == :infinity
    end

    test "initializes start_time on first entry" do
      manager = RecursionManager.new(10)

      assert manager.start_time == nil

      {:ok, updated} = RecursionManager.enter_recursion(manager, 1, %{})

      assert updated.start_time != nil
    end

    test "preserves start_time on subsequent entries" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      start_time = m1.start_time

      Process.sleep(10)
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{})

      assert m2.start_time == start_time
    end
  end

  describe "exit_recursion/1" do
    test "decrements depth on exit" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{})

      {:ok, exited} = RecursionManager.exit_recursion(m2)

      assert exited.current_depth == 1
    end

    test "pops from recursion stack" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{level: 1})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{level: 2})

      {:ok, exited} = RecursionManager.exit_recursion(m2)

      assert length(exited.recursion_stack) == 1
      [remaining | _] = exited.recursion_stack
      assert remaining.level == 1
    end

    test "returns error for empty stack" do
      manager = RecursionManager.new(10)

      result = RecursionManager.exit_recursion(manager)

      assert {:error, :empty_stack} = result
    end

    test "allows multiple exits in sequence" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{})
      {:ok, m3} = RecursionManager.enter_recursion(m2, 3, %{})

      {:ok, e1} = RecursionManager.exit_recursion(m3)
      {:ok, e2} = RecursionManager.exit_recursion(e1)
      {:ok, e3} = RecursionManager.exit_recursion(e2)

      assert e3.current_depth == 0
      assert e3.recursion_stack == []
    end

    test "depth cannot go below zero" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      {:ok, exited} = RecursionManager.exit_recursion(m1)

      assert exited.current_depth == 0
    end
  end

  describe "should_continue?/2" do
    test "returns true for normal recursion state" do
      manager = RecursionManager.new(10)
      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})

      epistemic_state = EpistemicState.new()

      assert RecursionManager.should_continue?(m1, epistemic_state) == true
    end

    test "returns false when max_depth reached" do
      manager = RecursionManager.new(2)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{ctx: 1})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{ctx: 2})

      epistemic_state = EpistemicState.new()

      assert RecursionManager.should_continue?(m2, epistemic_state) == false
    end

    test "returns false when stability score is high" do
      manager = RecursionManager.new(50)
      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})

      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_scores(0.8, 0.96)

      assert RecursionManager.should_continue?(m1, epistemic_state) == false
    end

    test "continues with moderate stability" do
      manager = RecursionManager.new(50)
      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})

      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_scores(0.5, 0.7)

      assert RecursionManager.should_continue?(m1, epistemic_state) == true
    end
  end

  describe "current_depth/1" do
    test "returns current depth" do
      manager = RecursionManager.new(10)

      assert RecursionManager.current_depth(manager) == 0

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      assert RecursionManager.current_depth(m1) == 1

      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{})
      assert RecursionManager.current_depth(m2) == 2
    end
  end

  describe "get_stack/1" do
    test "returns recursion stack" do
      manager = RecursionManager.new(10)

      assert RecursionManager.get_stack(manager) == []

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{})

      stack = RecursionManager.get_stack(m2)

      assert length(stack) == 2
      assert Enum.all?(stack, &Map.has_key?(&1, :level))
      assert Enum.all?(stack, &Map.has_key?(&1, :state_hash))
      assert Enum.all?(stack, &Map.has_key?(&1, :timestamp))
    end
  end

  describe "visited?/2" do
    test "returns false for unvisited state" do
      manager = RecursionManager.new(10)

      assert RecursionManager.visited?(manager, "some-hash") == false
    end

    test "returns true for visited state" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{test: true})

      # Get the hash that was stored
      [context | _] = m1.recursion_stack
      hash = context.state_hash

      assert RecursionManager.visited?(m1, hash) == true
    end
  end

  describe "compute_state_hash/3" do
    test "produces consistent hashes for same input" do
      config = %{state_hash_algorithm: :md5}

      hash1 = RecursionManager.compute_state_hash(1, %{a: 1, b: 2}, config)
      hash2 = RecursionManager.compute_state_hash(1, %{a: 1, b: 2}, config)

      assert hash1 == hash2
    end

    test "produces different hashes for different levels" do
      config = %{state_hash_algorithm: :md5}

      hash1 = RecursionManager.compute_state_hash(1, %{a: 1}, config)
      hash2 = RecursionManager.compute_state_hash(2, %{a: 1}, config)

      assert hash1 != hash2
    end

    test "produces different hashes for different contexts" do
      config = %{state_hash_algorithm: :md5}

      hash1 = RecursionManager.compute_state_hash(1, %{value: "first"}, config)
      hash2 = RecursionManager.compute_state_hash(1, %{value: "second"}, config)

      assert hash1 != hash2
    end

    test "ignores timestamp fields in context" do
      config = %{state_hash_algorithm: :md5}
      now = DateTime.utc_now()
      later = DateTime.add(now, 3600, :second)

      hash1 = RecursionManager.compute_state_hash(1, %{value: 1, timestamp: now}, config)
      hash2 = RecursionManager.compute_state_hash(1, %{value: 1, timestamp: later}, config)

      assert hash1 == hash2
    end

    test "ignores id fields in context" do
      config = %{state_hash_algorithm: :md5}

      hash1 = RecursionManager.compute_state_hash(1, %{value: 1, id: "abc"}, config)
      hash2 = RecursionManager.compute_state_hash(1, %{value: 1, id: "xyz"}, config)

      assert hash1 == hash2
    end

    test "handles infinity level" do
      config = %{state_hash_algorithm: :md5}

      hash = RecursionManager.compute_state_hash(:infinity, %{data: "test"}, config)

      assert is_binary(hash)
      # MD5 hex length
      assert String.length(hash) == 32
    end

    test "uses configured hash algorithm" do
      md5_config = %{state_hash_algorithm: :md5}
      sha_config = %{state_hash_algorithm: :sha256}

      md5_hash = RecursionManager.compute_state_hash(1, %{data: "test"}, md5_config)
      sha_hash = RecursionManager.compute_state_hash(1, %{data: "test"}, sha_config)

      # MD5 hex
      assert String.length(md5_hash) == 32
      # SHA256 hex
      assert String.length(sha_hash) == 64
    end
  end

  describe "reset/1" do
    test "resets manager to initial state" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{ctx: 1})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{ctx: 2})
      {:ok, m3} = RecursionManager.enter_recursion(m2, 3, %{ctx: 3})

      reset = RecursionManager.reset(m3)

      assert reset.current_depth == 0
      assert reset.recursion_stack == []
      assert MapSet.size(reset.visited_states) == 0
      assert reset.start_time == nil
    end

    test "preserves max_depth setting" do
      manager = RecursionManager.new(15)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      reset = RecursionManager.reset(m1)

      assert reset.max_depth == 15
    end

    test "preserves timeout setting" do
      manager = RecursionManager.new(10, timeout_ms: 60_000)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      reset = RecursionManager.reset(m1)

      assert reset.timeout_ms == 60_000
    end

    test "preserves config settings" do
      manager = RecursionManager.new(10, cycle_detection: false, hash_algorithm: :sha256)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      reset = RecursionManager.reset(m1)

      assert reset.config.cycle_detection_enabled == false
      assert reset.config.state_hash_algorithm == :sha256
    end
  end

  describe "stats/1" do
    test "returns comprehensive statistics" do
      manager = RecursionManager.new(20, timeout_ms: 60_000)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{ctx: 1})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{ctx: 2})
      {:ok, m3} = RecursionManager.enter_recursion(m2, 3, %{ctx: 3})

      stats = RecursionManager.stats(m3)

      assert stats.current_depth == 3
      assert stats.max_depth == 20
      assert stats.stack_size == 3
      assert stats.visited_states_count == 3
      assert stats.timeout_ms == 60_000
      assert stats.elapsed_ms >= 0
      assert stats.time_remaining_ms > 0
    end

    test "elapsed_ms is zero when not started" do
      manager = RecursionManager.new(10)

      stats = RecursionManager.stats(manager)

      assert stats.elapsed_ms == 0
    end

    test "elapsed_ms tracks time since start" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      Process.sleep(50)

      stats = RecursionManager.stats(m1)

      assert stats.elapsed_ms >= 50
    end

    test "time_remaining_ms decreases over time" do
      manager = RecursionManager.new(10, timeout_ms: 1000)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{})
      stats1 = RecursionManager.stats(m1)

      Process.sleep(100)
      stats2 = RecursionManager.stats(m1)

      assert stats2.time_remaining_ms < stats1.time_remaining_ms
    end
  end

  describe "timeout handling" do
    test "terminates when timeout exceeded" do
      manager = RecursionManager.new(100, timeout_ms: 50)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{ctx: 1})

      # Wait for timeout
      Process.sleep(60)

      result = RecursionManager.enter_recursion(m1, 2, %{ctx: 2})

      assert {:terminate, :timeout} = result
    end

    test "continues within timeout" do
      manager = RecursionManager.new(100, timeout_ms: 5000)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{ctx: 1})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{ctx: 2})

      assert m2.current_depth == 2
    end
  end

  describe "cycle detection" do
    test "detects exact same state" do
      manager = RecursionManager.new(100, cycle_detection: true)
      context = %{value: "repeated", static: true}

      {:ok, m1} = RecursionManager.enter_recursion(manager, 5, context)
      result = RecursionManager.enter_recursion(m1, 5, context)

      assert {:terminate, :cycle_detected} = result
    end

    test "does not detect cycle with cycle_detection disabled" do
      manager = RecursionManager.new(100, cycle_detection: false)
      context = %{value: "repeated", static: true}

      {:ok, m1} = RecursionManager.enter_recursion(manager, 5, context)
      {:ok, m2} = RecursionManager.enter_recursion(m1, 5, context)

      # Should succeed since cycle detection is disabled
      assert m2.current_depth == 2
    end

    test "tracks multiple unique states" do
      manager = RecursionManager.new(100, cycle_detection: true)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, %{state: "a"})
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, %{state: "b"})
      {:ok, m3} = RecursionManager.enter_recursion(m2, 3, %{state: "c"})

      assert MapSet.size(m3.visited_states) == 3
    end
  end

  describe "edge cases" do
    test "handles empty context" do
      manager = RecursionManager.new(10)

      {:ok, updated} = RecursionManager.enter_recursion(manager, 1, %{})

      assert updated.current_depth == 1
    end

    test "handles complex nested context" do
      manager = RecursionManager.new(10)

      complex_context = %{
        nested: %{
          deep: %{
            value: [1, 2, 3],
            tuple: {:a, :b, :c}
          }
        },
        list: [%{a: 1}, %{b: 2}]
      }

      {:ok, updated} = RecursionManager.enter_recursion(manager, 1, complex_context)

      assert updated.current_depth == 1
    end

    test "handles non-map context" do
      manager = RecursionManager.new(10)

      {:ok, m1} = RecursionManager.enter_recursion(manager, 1, "string context")
      {:ok, m2} = RecursionManager.enter_recursion(m1, 2, 12_345)
      {:ok, m3} = RecursionManager.enter_recursion(m2, 3, [:list, :context])

      assert m3.current_depth == 3
    end

    test "handles zero max_depth" do
      manager = RecursionManager.new(0)

      result = RecursionManager.enter_recursion(manager, 1, %{})

      assert {:terminate, :max_depth} = result
    end

    test "handles level 0" do
      manager = RecursionManager.new(10)

      {:ok, updated} = RecursionManager.enter_recursion(manager, 0, %{})

      assert length(updated.recursion_stack) == 1
      [context | _] = updated.recursion_stack
      assert context.level == 0
    end
  end
end
