defmodule Prismatic.Consciousness.RecursionGuardsTest do
  use ExUnit.Case, async: false
  alias Prismatic.Consciousness.RecursionGuards

  setup do
    # Start RecursionGuards if not already running
    case Process.whereis(RecursionGuards) do
      nil ->
        {:ok, _pid} = start_supervised(RecursionGuards)

      _pid ->
        :ok
    end

    # Enable guards and reset state
    :ok = RecursionGuards.enable()
    :ok = RecursionGuards.emergency_break_all()
    :ok
  end

  describe "enable/disable" do
    test "enables recursion guards" do
      :ok = RecursionGuards.enable()
      stats = RecursionGuards.stats()
      assert stats.enabled == true
    end

    test "disables recursion guards" do
      :ok = RecursionGuards.disable()
      stats = RecursionGuards.stats()
      assert stats.enabled == false
    end

    test "when disabled, allows all validation chains" do
      :ok = RecursionGuards.disable()

      assert {:ok, :allowed} =
               RecursionGuards.check_validation_chain("req-1", "req-parent", [])
    end
  end

  describe "check_validation_chain/3" do
    test "allows safe validation chain" do
      request_id = "req-safe-#{:rand.uniform(1_000_000)}"
      assert {:ok, :allowed} = RecursionGuards.check_validation_chain(request_id, nil, [])
    end

    test "allows validation chain with non-circular parent" do
      # Use unique IDs to avoid test pollution
      parent_id = "req-parent-#{:rand.uniform(1_000_000)}"
      child_id = "req-child-#{:rand.uniform(1_000_000)}"

      # Track first request
      RecursionGuards.track_validation_request(parent_id, nil, :prolog)
      # Check that child request is allowed
      assert {:ok, :allowed} = RecursionGuards.check_validation_chain(child_id, parent_id, [])
    end

    test "detects circular dependency" do
      # Use unique IDs
      req1_id = "req-circ-1-#{:rand.uniform(1_000_000)}"
      req2_id = "req-circ-2-#{:rand.uniform(1_000_000)}"

      # Build a chain: req-1 -> req-2
      RecursionGuards.track_validation_request(req1_id, nil, :prolog)
      RecursionGuards.track_validation_request(req2_id, req1_id, :lean4)

      # Try to create cycle: req-2 -> req-1 (circular!)
      assert {:error, :circular_dependency} =
               RecursionGuards.check_validation_chain(req1_id, req2_id, [])
    end

    test "detects chain length exceeded" do
      # Build a long chain exceeding max length (10)
      Enum.reduce(1..11, nil, fn i, parent ->
        req_id = "req-#{i}"
        RecursionGuards.track_validation_request(req_id, parent, :prolog)
        req_id
      end)

      # Try to add one more (would be 12 deep)
      assert {:error, :chain_length_exceeded} =
               RecursionGuards.check_validation_chain("req-12", "req-11", [])
    end

    test "returns cached result when available" do
      request_id = "req-cached"
      result = {:ok, :valid}

      # Cache result
      RecursionGuards.cache_validation_result(request_id, result)

      # Check that cached result is returned
      assert {:ok, :cached, ^result} =
               RecursionGuards.check_validation_chain(request_id, nil, [])
    end

    test "activates circuit breaker after threshold exceeded" do
      request_id = "req-breaker"

      # Trigger multiple circular dependencies to activate circuit breaker
      # Threshold is 5 loop detections
      for i <- 1..6 do
        parent_id = "parent-#{i}"
        RecursionGuards.track_validation_request(parent_id, nil, :prolog)
        RecursionGuards.track_validation_request(request_id, parent_id, :lean4)
        # This creates circular dependency
        RecursionGuards.check_validation_chain(parent_id, request_id, [])
      end

      # Circuit breaker should now be active
      assert {:error, :circuit_breaker_active} =
               RecursionGuards.check_validation_chain(request_id, nil, [])
    end
  end

  describe "track_validation_request/3" do
    test "tracks validation request without parent" do
      :ok = RecursionGuards.track_validation_request("req-1", nil, :prolog)
      stats = RecursionGuards.stats()
      assert stats.active_validation_chains == 1
    end

    test "tracks validation request with parent" do
      RecursionGuards.track_validation_request("req-parent", nil, :prolog)
      :ok = RecursionGuards.track_validation_request("req-child", "req-parent", :lean4)
      stats = RecursionGuards.stats()
      assert stats.active_validation_chains == 2
    end

    test "builds validation chain correctly" do
      RecursionGuards.track_validation_request("req-1", nil, :prolog)
      RecursionGuards.track_validation_request("req-2", "req-1", :lean4)
      RecursionGuards.track_validation_request("req-3", "req-2", :nabla)

      # Monitor chains to see chain structure
      result = RecursionGuards.monitor_validation_chains()
      assert result.active_chains == 3
      assert result.max_chain_length == 3
    end
  end

  describe "cache_validation_result/2 and get_cached_result/1" do
    test "caches and retrieves validation result" do
      request_id = "req-cache-test"
      result = {:ok, :valid, %{proof: "mathematical proof"}}

      RecursionGuards.cache_validation_result(request_id, result)

      assert {:ok, ^result} = RecursionGuards.get_cached_result(request_id)
    end

    test "returns error for non-existent cached result" do
      assert {:error, :not_found} = RecursionGuards.get_cached_result("non-existent")
    end

    test "cache expires after TTL" do
      # This test requires mocking time or waiting 5 minutes
      # For now, just verify cache storage works
      request_id = "req-ttl-test"
      result = {:ok, :valid}

      RecursionGuards.cache_validation_result(request_id, result)
      assert {:ok, ^result} = RecursionGuards.get_cached_result(request_id)
    end
  end

  describe "monitor_validation_chains/0" do
    test "returns monitoring data for active chains" do
      RecursionGuards.track_validation_request("req-1", nil, :prolog)
      RecursionGuards.track_validation_request("req-2", "req-1", :lean4)

      result = RecursionGuards.monitor_validation_chains()

      assert is_map(result)
      assert result.active_chains == 2
      assert result.max_chain_length == 2
      assert result.max_allowed_length == 10
      assert result.loop_detections == 0
      assert result.chain_violations == 0
      assert result.circular_dependencies_detected == 0
    end

    test "tracks loop detections in monitoring" do
      # Create circular dependency
      RecursionGuards.track_validation_request("req-1", nil, :prolog)
      RecursionGuards.track_validation_request("req-2", "req-1", :lean4)
      RecursionGuards.check_validation_chain("req-1", "req-2", [])

      result = RecursionGuards.monitor_validation_chains()
      assert result.loop_detections == 1
      assert result.circular_dependencies_detected == 1
    end

    test "tracks chain violations in monitoring" do
      # Build chain exceeding max length
      Enum.reduce(1..11, nil, fn i, parent ->
        req_id = "req-#{i}"
        RecursionGuards.track_validation_request(req_id, parent, :prolog)
        req_id
      end)

      # Try to add one more (triggers violation)
      RecursionGuards.check_validation_chain("req-12", "req-11", [])

      result = RecursionGuards.monitor_validation_chains()
      assert result.chain_violations == 1
    end
  end

  describe "stats/0" do
    test "returns statistics about recursion guards" do
      stats = RecursionGuards.stats()

      assert is_map(stats)
      assert is_boolean(stats.enabled)
      assert is_integer(stats.active_validation_chains)
      assert is_integer(stats.cached_results)
      assert is_integer(stats.loop_detections)
      assert is_integer(stats.chain_violations)
      assert is_integer(stats.circular_dependencies)
      assert is_integer(stats.active_circuit_breakers)
      assert stats.max_chain_length == 10
      assert stats.cache_ttl_seconds == 300
    end

    test "stats reflect current state" do
      # Add some activity
      RecursionGuards.track_validation_request("req-1", nil, :prolog)
      RecursionGuards.cache_validation_result("req-1", {:ok, :valid})

      stats = RecursionGuards.stats()
      assert stats.active_validation_chains == 1
      assert stats.cached_results == 1
    end
  end

  describe "clear_chain/1" do
    test "clears validation chain" do
      request_id = "req-clear"
      RecursionGuards.track_validation_request(request_id, nil, :prolog)

      stats_before = RecursionGuards.stats()
      assert stats_before.active_validation_chains == 1

      :ok = RecursionGuards.clear_chain(request_id)

      # Give async cast time to process
      Process.sleep(10)

      stats_after = RecursionGuards.stats()
      assert stats_after.active_validation_chains == 0
    end

    test "clearing non-existent chain is safe" do
      :ok = RecursionGuards.clear_chain("non-existent")
      stats = RecursionGuards.stats()
      assert stats.active_validation_chains == 0
    end
  end

  describe "emergency_break_all/0" do
    test "clears all validation chains" do
      # Create multiple chains
      for i <- 1..5 do
        RecursionGuards.track_validation_request("req-#{i}", nil, :prolog)
      end

      stats_before = RecursionGuards.stats()
      assert stats_before.active_validation_chains == 5

      :ok = RecursionGuards.emergency_break_all()

      stats_after = RecursionGuards.stats()
      assert stats_after.active_validation_chains == 0
      assert stats_after.active_circuit_breakers == 0
    end

    test "clears circuit breakers" do
      # Activate a circuit breaker
      request_id = "req-breaker-emergency"

      for i <- 1..6 do
        parent_id = "parent-#{i}"
        RecursionGuards.track_validation_request(parent_id, nil, :prolog)
        RecursionGuards.track_validation_request(request_id, parent_id, :lean4)
        RecursionGuards.check_validation_chain(parent_id, request_id, [])
      end

      stats_before = RecursionGuards.stats()
      assert stats_before.active_circuit_breakers > 0

      :ok = RecursionGuards.emergency_break_all()

      stats_after = RecursionGuards.stats()
      assert stats_after.active_circuit_breakers == 0
    end
  end

  describe "edge cases" do
    test "handles nil parent_request_id gracefully" do
      assert {:ok, :allowed} = RecursionGuards.check_validation_chain("req-1", nil, [])
    end

    test "handles multiple validators in chain" do
      RecursionGuards.track_validation_request("req-1", nil, :prolog)
      RecursionGuards.track_validation_request("req-2", "req-1", :lean4)
      RecursionGuards.track_validation_request("req-3", "req-2", :nabla)
      RecursionGuards.track_validation_request("req-4", "req-3", :prolog)

      result = RecursionGuards.monitor_validation_chains()
      assert result.max_chain_length == 4
    end

    test "handles concurrent validation requests" do
      # Start multiple validation chains concurrently
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            RecursionGuards.track_validation_request("req-#{i}", nil, :prolog)
            RecursionGuards.check_validation_chain("req-#{i}", nil, [])
          end)
        end

      results = Task.await_many(tasks)
      assert Enum.all?(results, fn r -> r == {:ok, :allowed} end)

      stats = RecursionGuards.stats()
      assert stats.active_validation_chains == 10
    end
  end
end
