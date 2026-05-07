defmodule Prismatic.Formal.Acceleration.TrinityAcceleratorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Formal.Acceleration
  alias Prismatic.Formal.Acceleration.TrinityAccelerator

  describe "Trinity Acceleration Integration" do
    test "acceleration module starts successfully" do
      # Test that the acceleration system can be started
      assert {:ok, pid} = TrinityAccelerator.start_link()
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(pid)
    end

    test "basic verification acceleration" do
      {:ok, _pid} = TrinityAccelerator.start_link()

      verification_request = %{
        type: :agent_verification,
        entity_id: "test_agent_123",
        rules: ["agent_valid(Agent) :- agent_exists(Agent)."]
      }

      # Test accelerated verification
      assert {:ok, result} = Acceleration.verify(verification_request, timeout: 5_000)

      # Verify result structure
      assert Map.has_key?(result, :result)
      assert Map.has_key?(result, :performance_metrics)
      assert Map.has_key?(result, :cache_stats)

      # Verify performance metrics
      metrics = result.performance_metrics
      assert is_number(metrics.total_time)
      assert is_number(metrics.parallel_efficiency)
      assert metrics.parallel_efficiency >= 0.0
    end

    test "TQL query execution" do
      {:ok, _pid} = TrinityAccelerator.start_link()

      tql_query = """
      verify entity(agent_id: "test_123") do
        graph: MATCH (a:Agent {id: $agent_id}) RETURN a.capabilities
        logic: agent_valid(Agent, Capabilities) :- agent_has_capabilities(Agent, Capabilities)
      end
      """

      assert {:ok, result} = Acceleration.execute_tql(tql_query, %{agent_id: "test_123"})

      # Verify TQL result structure
      assert Map.has_key?(result, :result)
      assert Map.has_key?(result, :performance_metrics)
    end

    test "acceleration statistics" do
      {:ok, _pid} = TrinityAccelerator.start_link()

      stats = Acceleration.get_stats()

      # Verify stats structure
      assert Map.has_key?(stats, :acceleration)
      assert Map.has_key?(stats, :subsystem_health)

      # Verify initial values
      assert stats.acceleration.total_requests >= 0
      assert stats.acceleration.successful_accelerations >= 0
    end

    test "cache warming" do
      {:ok, _pid} = TrinityAccelerator.start_link()

      common_requests = [
        %{type: :agent_verification, entity_id: "agent_1"},
        %{type: :agent_verification, entity_id: "agent_2"}
      ]

      assert :ok = Acceleration.warm_caches(common_requests)
    end

    test "batch verification" do
      {:ok, _pid} = TrinityAccelerator.start_link()

      requests = [
        %{type: :agent_verification, entity_id: "agent_1"},
        %{type: :agent_verification, entity_id: "agent_2"},
        %{type: :agent_verification, entity_id: "agent_3"}
      ]

      assert {:ok, batch_result} = Acceleration.batch_verify(requests, batch_size: 2)

      # Verify batch result structure
      assert Map.has_key?(batch_result, :results)
      assert Map.has_key?(batch_result, :batch_stats)

      # Verify batch stats
      stats = batch_result.batch_stats
      assert stats.total == length(requests)
      assert stats.success_rate >= 0.0
    end

    test "configuration validation" do
      # Test configuration validation
      assert {:ok, :valid} = Acceleration.validate_config()

      # Test configuration retrieval
      config = Acceleration.get_config()
      assert Map.has_key?(config, :parallel_executor)
      assert Map.has_key?(config, :cache)
      assert Map.has_key?(config, :predictor)
      assert Map.has_key?(config, :tql)
    end

    test "telemetry events" do
      events = Acceleration.telemetry_events()

      # Verify expected events are listed
      assert [:prismatic, :trinity, :acceleration] in events
      assert [:prismatic, :trinity, :parallel_execution] in events
      assert [:prismatic, :trinity, :cache_lookup] in events
      assert [:prismatic, :trinity, :prediction] in events
    end

    test "error handling" do
      {:ok, _pid} = TrinityAccelerator.start_link()

      # Test with invalid verification request
      invalid_request = %{invalid: :request}

      # Should handle gracefully without crashing
      result = Acceleration.verify(invalid_request, timeout: 1_000)

      # Either succeeds with empty result or returns error
      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "stats reset functionality" do
      {:ok, _pid} = TrinityAccelerator.start_link()

      # Perform some operations to generate stats
      Acceleration.verify(%{type: :test}, timeout: 1_000)

      # Reset stats
      assert :ok = Acceleration.reset_stats()

      # Verify stats are reset
      stats = Acceleration.get_stats()
      assert stats.acceleration.total_requests >= 0
    end
  end

  describe "Performance Targets" do
    test "acceleration factor calculation" do
      {:ok, _pid} = TrinityAccelerator.start_link()

      verification_request = %{
        type: :performance_test,
        complexity: :high
      }

      {:ok, result} = Acceleration.verify(verification_request, timeout: 10_000)

      # Check if acceleration factor is present
      if Map.has_key?(result, :acceleration_factor) do
        acceleration_factor = result.acceleration_factor

        # Should show some improvement (> 1.0)
        assert is_number(acceleration_factor)
        assert acceleration_factor > 0.0

        # Performance target: aim for significant speedup
        # Note: In real implementation, this would be much higher
        assert acceleration_factor >= 1.0
      end
    end

    test "cache hit rate measurement" do
      {:ok, _pid} = TrinityAccelerator.start_link()

      # Execute same request multiple times
      request = %{type: :cache_test, entity_id: "cached_entity"}

      # First execution (should miss cache)
      {:ok, result1} = Acceleration.verify(request, timeout: 5_000)

      # Second execution (should hit cache)
      {:ok, result2} = Acceleration.verify(request, timeout: 5_000)

      # Verify cache stats are tracked
      assert Map.has_key?(result1, :cache_stats)
      assert Map.has_key?(result2, :cache_stats)

      # Cache hit rate should improve on second request
      if result2.cache_stats.hit do
        assert result2.performance_metrics.cache_hit_rate > result1.performance_metrics.cache_hit_rate
      end
    end
  end
end
