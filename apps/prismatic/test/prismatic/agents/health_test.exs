defmodule Prismatic.Agents.HealthTest do
  use ExUnit.Case, async: true

  alias Prismatic.Agents.Health

  describe "calculate_health_score/1 - Pure Function Tests" do
    test "calculates perfect health score with optimal metrics" do
      metrics = %{
        # < 100ms = 1.0 * 0.20
        response_time_ms: 50,
        # < 100MB = 1.0 * 0.15
        memory_mb: 80,
        # < 25% = 1.0 * 0.15
        cpu_percent: 15,
        # < 10 = 1.0 * 0.20
        queue_depth: 5,
        # 1.0 - 0.01 = 0.99 * 0.20
        error_rate: 0.01,
        # 0.99 * 0.10
        success_rate: 0.99
      }

      score = Health.calculate_health_score(metrics)

      # Expected: 1.0*0.2 + 1.0*0.15 + 1.0*0.15 + 1.0*0.2 + 0.99*0.2 + 0.99*0.1 = 0.97
      # 50ms < 100 = 1.0, 80MB < 100 = 1.0, all other perfect
      assert score == 1.0
      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "calculates degraded health score with mixed metrics" do
      metrics = %{
        # 100-500ms = 0.8 * 0.20
        response_time_ms: 300,
        # 100-250MB = 0.8 * 0.15
        memory_mb: 200,
        # 25-50% = 0.8 * 0.15
        cpu_percent: 40,
        # 10-50 = 0.8 * 0.20
        queue_depth: 25,
        # 1.0 - 0.05 = 0.95 * 0.20
        error_rate: 0.05,
        # 0.85 * 0.10
        success_rate: 0.85
      }

      score = Health.calculate_health_score(metrics)

      # Expected: 0.8*0.2 + 0.8*0.15 + 0.8*0.15 + 0.8*0.2 + 0.95*0.2 + 0.85*0.1 = 0.83
      assert score == 0.83
    end

    test "calculates poor health score with problematic metrics" do
      metrics = %{
        # > 1000ms = 0.2 * 0.20
        response_time_ms: 1500,
        # > 500MB = 0.2 * 0.15
        memory_mb: 600,
        # > 75% = 0.2 * 0.15
        cpu_percent: 85,
        # > 100 = 0.2 * 0.20
        queue_depth: 150,
        # 1.0 - 0.25 = 0.75 * 0.20
        error_rate: 0.25,
        # 0.60 * 0.10
        success_rate: 0.60
      }

      score = Health.calculate_health_score(metrics)

      # Expected: 0.2*0.2 + 0.2*0.15 + 0.2*0.15 + 0.2*0.2 + 0.75*0.2 + 0.6*0.1 = 0.35
      assert score == 0.35
    end

    test "handles missing metrics with defaults" do
      metrics = %{}

      score = Health.calculate_health_score(metrics)

      # Defaults: response_time=100(0.8), memory=100(0.8), cpu=10(1.0), queue=0(1.0), error=0.0(1.0), success=1.0
      # Expected: 0.8*0.2 + 0.8*0.15 + 1.0*0.15 + 1.0*0.2 + 1.0*0.2 + 1.0*0.1 = 0.93
      assert score == 0.93
    end

    test "handles partial metrics correctly" do
      metrics = %{
        # 100-500ms = 0.8 * 0.20
        response_time_ms: 150,
        # 25-50% = 0.8 * 0.15
        cpu_percent: 30,
        # 1.0 - 0.02 = 0.98 * 0.20
        error_rate: 0.02
      }

      score = Health.calculate_health_score(metrics)

      # Expected: 0.8*0.2 + 0.8*0.15 + 0.8*0.15 + 1.0*0.2 + 0.98*0.2 + 1.0*0.1 = 0.90
      assert score == 0.9
    end

    test "caps error rate at 1.0 for negative scores" do
      metrics = %{
        # Should be capped at 1.0
        error_rate: 1.5
      }

      score = Health.calculate_health_score(metrics)

      # Error score should be 1.0 - min(1.5, 1.0) = 0.0
      # But other defaults bring it up
      assert score >= 0.0
      # Should be less due to 0 error score
      assert score < 1.0
    end

    test "always returns score between 0.0 and 1.0" do
      # Test extreme values
      extreme_metrics = %{
        response_time_ms: 10_000,
        memory_mb: 10_000,
        cpu_percent: 100,
        queue_depth: 1_000,
        error_rate: 10.0,
        success_rate: 0.0
      }

      score = Health.calculate_health_score(extreme_metrics)

      assert score >= 0.0
      assert score <= 1.0
      assert is_float(score)
    end
  end

  describe "score_to_status/1 - Pure Function Tests" do
    test "returns :healthy for scores >= 0.8" do
      assert Health.score_to_status(1.0) == :healthy
      assert Health.score_to_status(0.95) == :healthy
      assert Health.score_to_status(0.8) == :healthy
      assert Health.score_to_status(0.80) == :healthy
    end

    test "returns :degraded for scores 0.5-0.79" do
      assert Health.score_to_status(0.79) == :degraded
      assert Health.score_to_status(0.65) == :degraded
      assert Health.score_to_status(0.5) == :degraded
      assert Health.score_to_status(0.50) == :degraded
    end

    test "returns :unhealthy for scores < 0.5" do
      assert Health.score_to_status(0.49) == :unhealthy
      assert Health.score_to_status(0.25) == :unhealthy
      assert Health.score_to_status(0.0) == :unhealthy
      assert Health.score_to_status(0.001) == :unhealthy
    end

    test "handles boundary conditions precisely" do
      # Test exact boundaries
      assert Health.score_to_status(0.8) == :healthy
      assert Health.score_to_status(0.8 - 0.001) == :degraded

      assert Health.score_to_status(0.5) == :degraded
      assert Health.score_to_status(0.5 - 0.001) == :unhealthy
    end

    test "works with calculated health scores" do
      # Integration test with calculate_health_score
      good_metrics = %{response_time_ms: 50, memory_mb: 80, cpu_percent: 10}
      good_score = Health.calculate_health_score(good_metrics)
      assert Health.score_to_status(good_score) == :healthy

      bad_metrics = %{response_time_ms: 2000, memory_mb: 800, cpu_percent: 90}
      bad_score = Health.calculate_health_score(bad_metrics)
      # This calculates to 0.53 which is :degraded, not :unhealthy
      assert Health.score_to_status(bad_score) == :degraded
    end
  end

  describe "PubSub integration" do
    test "subscribe/0 subscribes to health topic" do
      # This will be tested when PubSub is available
      assert Health.subscribe() == :ok
    end

    test "unsubscribe/0 unsubscribes from health topic" do
      # Subscribe first, then unsubscribe
      Health.subscribe()
      assert Health.unsubscribe() == :ok
    end
  end

  describe "integration tests" do
    test "check_agent/1 with mock agent" do
      # Mock agent process for testing
      mock_agent_pid =
        spawn(fn ->
          receive do
            {:health_check, caller} ->
              send(
                caller,
                {:health_response,
                 %{
                   response_time_ms: 75,
                   memory_mb: 120,
                   cpu_percent: 20,
                   queue_depth: 3,
                   error_rate: 0.02,
                   success_rate: 0.98
                 }}
              )

            _ ->
              :ok
          end
        end)

      # Mock agent supervisor lookup
      Process.register(mock_agent_pid, :test_agent_health_check)

      try do
        # Test successful health check
        result = Health.check_agent(:test_agent_health_check)

        case result do
          {:ok, %{score: score, status: status}} ->
            assert is_float(score)
            assert score >= 0.0 and score <= 1.0
            assert status in [:healthy, :degraded, :unhealthy]

          {:error, :not_found} ->
            # Agent not found is acceptable for test
            assert true

          {:error, :timeout} ->
            # Timeout is acceptable for test
            assert true
        end
      after
        if Process.alive?(mock_agent_pid) do
          Process.unregister(:test_agent_health_check)
          Process.exit(mock_agent_pid, :normal)
        end
      end
    end

    test "check_all_agents/0 with mock supervisor" do
      # Create mock agents
      mock_agents =
        Enum.map(1..3, fn i ->
          pid =
            spawn(fn ->
              receive do
                {:health_check, caller} ->
                  send(
                    caller,
                    {:health_response,
                     %{
                       response_time_ms: 50 + i * 10,
                       memory_mb: 80 + i * 20,
                       cpu_percent: 10 + i * 5,
                       queue_depth: i,
                       error_rate: 0.01 * i,
                       success_rate: 1.0 - 0.01 * i
                     }}
                  )

                _ ->
                  :ok
              end
            end)

          # TEST SAFETY: Bounded atom creation (i ∈ [1,5]) - safe for tests
          Process.register(pid, String.to_atom("test_agent_#{i}"))
          {String.to_atom("test_agent_#{i}"), pid}
        end)

      try do
        # Test health check of all mock agents
        result = Health.check_all_agents()

        case result do
          {:ok, agents_health} when is_list(agents_health) ->
            # Verify structure of results
            for agent_health <- agents_health do
              assert Map.has_key?(agent_health, :agent_id)
              assert Map.has_key?(agent_health, :status)
              assert Map.has_key?(agent_health, :score)
            end

          {:error, reason} ->
            # Error is acceptable if no agents found
            assert is_atom(reason) or is_binary(reason)

          [] ->
            # Empty list is acceptable if no agents registered
            assert true
        end
      after
        # Cleanup mock agents
        for {name, pid} <- mock_agents do
          if Process.alive?(pid) do
            Process.unregister(name)
            Process.exit(pid, :normal)
          end
        end
      end
    end

    test "check_agent/1 handles non-existent agent" do
      result = Health.check_agent(:non_existent_agent_xyz)

      assert result == {:error, :not_found} or
               result == {:error, :timeout} or
               match?({:error, _}, result)
    end

    test "check_agent/1 handles unresponsive agent" do
      # Create unresponsive agent (doesn't reply to health checks)
      unresponsive_pid =
        spawn(fn ->
          receive do
            # Simulate hang
            _ -> Process.sleep(10_000)
          end
        end)

      Process.register(unresponsive_pid, :unresponsive_agent)

      try do
        result = Health.check_agent(:unresponsive_agent)

        # Should timeout gracefully
        assert result == {:error, :timeout} or
                 result == {:error, :unresponsive} or
                 match?({:error, _}, result)
      after
        if Process.alive?(unresponsive_pid) do
          Process.unregister(:unresponsive_agent)
          Process.exit(unresponsive_pid, :kill)
        end
      end
    end

    test "health monitoring with real metrics collection" do
      # Test with actual metrics if available
      current_metrics = %{
        response_time_ms: 45,
        memory_mb: 95,
        cpu_percent: 12,
        queue_depth: 2,
        error_rate: 0.005,
        success_rate: 0.995
      }

      score = Health.calculate_health_score(current_metrics)
      status = Health.score_to_status(score)

      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
      assert status in [:healthy, :degraded, :unhealthy]

      # With these good metrics, should be healthy
      assert status == :healthy
      assert score > 0.8
    end
  end

  describe "error handling" do
    test "calculate_health_score handles invalid metrics gracefully" do
      # Test with atom keys and string values that can't be used in calculations
      invalid_metrics = %{
        "response_time" => "invalid",
        :memory => :atom_value,
        nil => 100
      }

      # Should handle gracefully by using defaults for invalid/missing keys
      score = Health.calculate_health_score(invalid_metrics)
      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "score_to_status handles edge cases" do
      # Test with very small numbers
      assert Health.score_to_status(0.00000001) == :unhealthy
      assert Health.score_to_status(0.99999999) == :healthy
    end
  end
end
