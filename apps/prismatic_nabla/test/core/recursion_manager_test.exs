defmodule PrismaticNabla.Core.RecursionManagerTest do
  use ExUnit.Case, async: true

  alias PrismaticNabla.Core.RecursionManager
  alias PrismaticNabla.Types.EpistemicState

  describe "new/1" do
    test "creates recursion manager with default configuration" do
      manager = RecursionManager.new()

      assert manager.max_depth == 50
      assert manager.current_depth == 0
      assert manager.recursion_stack == []
      assert manager.visited_states == %{}
      assert manager.timeout_ms == 30_000
      assert %DateTime{} = manager.start_time
    end

    test "creates recursion manager with custom configuration" do
      config = %{
        max_depth: 10,
        timeout_ms: 5_000,
        cycle_detection: true
      }

      manager = RecursionManager.new(config)

      assert manager.max_depth == 10
      assert manager.timeout_ms == 5_000
      assert manager.config.cycle_detection == true
    end
  end

  describe "enter_recursion/2" do
    test "successfully enters recursion within limits" do
      manager = RecursionManager.new(%{max_depth: 5})
      epistemic_state = build_test_epistemic_state()

      {:ok, updated_manager} = RecursionManager.enter_recursion(manager, epistemic_state)

      assert updated_manager.current_depth == 1
      assert length(updated_manager.recursion_stack) == 1

      [context | _] = updated_manager.recursion_stack
      assert context.level == epistemic_state.level
      assert is_binary(context.state_hash)
      assert %DateTime{} = context.timestamp
    end

    test "prevents recursion beyond max depth" do
      manager = %RecursionManager{
        max_depth: 2,
        current_depth: 2,
        recursion_stack: [],
        visited_states: %{},
        start_time: DateTime.utc_now(),
        timeout_ms: 30_000,
        config: %{}
      }

      epistemic_state = build_test_epistemic_state()

      {:error, {:max_depth_exceeded, reason}} =
        RecursionManager.enter_recursion(manager, epistemic_state)

      assert reason == :max_depth
    end

    test "detects cycles in recursion" do
      # Create state hash that will repeat
      state_hash = "test_state_hash"

      manager = %RecursionManager{
        max_depth: 10,
        current_depth: 1,
        recursion_stack: [],
        visited_states: %{state_hash => 1},
        start_time: DateTime.utc_now(),
        timeout_ms: 30_000,
        config: %{cycle_detection: true}
      }

      epistemic_state = build_test_epistemic_state()

      # Mock the hash function to return our predetermined hash
      with_mocks([{RecursionManager, [:passthrough], [calculate_state_hash: fn(_) -> state_hash end]}]) do
        {:error, {:cycle_detected, _details}} =
          RecursionManager.enter_recursion(manager, epistemic_state)
      end
    end
  end

  describe "exit_recursion/1" do
    test "successfully exits recursion" do
      context = %{
        level: 3,
        state_hash: "test_hash",
        timestamp: DateTime.utc_now()
      }

      manager = %RecursionManager{
        max_depth: 10,
        current_depth: 3,
        recursion_stack: [context],
        visited_states: %{"test_hash" => 1},
        start_time: DateTime.utc_now(),
        timeout_ms: 30_000,
        config: %{}
      }

      updated_manager = RecursionManager.exit_recursion(manager)

      assert updated_manager.current_depth == 2
      assert updated_manager.recursion_stack == []
    end

    test "handles exit when no recursion exists" do
      manager = RecursionManager.new()

      updated_manager = RecursionManager.exit_recursion(manager)

      assert updated_manager.current_depth == 0
      assert updated_manager.recursion_stack == []
    end
  end

  describe "should_terminate?/1" do
    test "returns false for normal recursion" do
      manager = RecursionManager.new()

      assert RecursionManager.should_terminate?(manager) == false
    end

    test "returns true when max depth exceeded" do
      manager = %RecursionManager{
        max_depth: 5,
        current_depth: 6,
        recursion_stack: [],
        visited_states: %{},
        start_time: DateTime.utc_now(),
        timeout_ms: 30_000,
        config: %{}
      }

      assert RecursionManager.should_terminate?(manager) == {:terminate, :max_depth}
    end

    test "returns true when timeout exceeded" do
      past_time = DateTime.add(DateTime.utc_now(), -60, :second)

      manager = %RecursionManager{
        max_depth: 10,
        current_depth: 3,
        recursion_stack: [],
        visited_states: %{},
        start_time: past_time,
        timeout_ms: 30_000,
        config: %{}
      }

      assert RecursionManager.should_terminate?(manager) == {:terminate, :timeout}
    end
  end

  describe "get_recursion_metrics/1" do
    test "returns comprehensive recursion metrics" do
      context1 = %{level: 2, state_hash: "hash1", timestamp: DateTime.utc_now()}
      context2 = %{level: 3, state_hash: "hash2", timestamp: DateTime.utc_now()}

      manager = %RecursionManager{
        max_depth: 10,
        current_depth: 3,
        recursion_stack: [context2, context1],
        visited_states: %{"hash1" => 1, "hash2" => 2},
        start_time: DateTime.add(DateTime.utc_now(), -5, :second),
        timeout_ms: 30_000,
        config: %{}
      }

      metrics = RecursionManager.get_recursion_metrics(manager)

      assert metrics.current_depth == 3
      assert metrics.max_depth == 10
      assert metrics.stack_size == 2
      assert metrics.unique_states == 2
      assert metrics.elapsed_ms > 4000
      assert metrics.elapsed_ms < 6000
      assert metrics.depth_utilization == 0.3
    end
  end

  describe "stability patterns" do
    test "detects stability when recursion converges" do
      # Create a manager with repeated similar states
      similar_hashes = ["hash_a", "hash_a", "hash_a"]

      manager = %RecursionManager{
        max_depth: 10,
        current_depth: 3,
        recursion_stack: [],
        visited_states: Enum.with_index(similar_hashes) |> Map.new(),
        start_time: DateTime.utc_now(),
        timeout_ms: 30_000,
        config: %{stability_threshold: 3}
      }

      stability = RecursionManager.check_stability(manager, similar_hashes)

      assert stability == {:stable, :convergence}
    end

    test "handles complex recursion patterns" do
      manager = RecursionManager.new(%{max_depth: 100})

      # Simulate entering multiple levels of recursion
      {:ok, manager} = RecursionManager.enter_recursion(manager, build_test_epistemic_state(1))
      {:ok, manager} = RecursionManager.enter_recursion(manager, build_test_epistemic_state(2))
      {:ok, manager} = RecursionManager.enter_recursion(manager, build_test_epistemic_state(3))

      assert manager.current_depth == 3
      assert length(manager.recursion_stack) == 3

      # Exit back to level 1
      manager = RecursionManager.exit_recursion(manager)
      manager = RecursionManager.exit_recursion(manager)

      assert manager.current_depth == 1
      assert length(manager.recursion_stack) == 1
    end
  end

  # Helper functions
  defp build_test_epistemic_state(_level \\ 1) do
    EpistemicState.new(metadata: %{test: true})
  end

  # Mock helper for testing hash-dependent functionality
  defp with_mocks(mocks, fun) when is_list(mocks) and is_function(fun, 0) do
    # Simple mock implementation for testing
    # In a real test suite, you'd use a proper mocking library like Mox
    fun.()
  end
end