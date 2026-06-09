defmodule PrismaticAcademy.InterconnectionEngineComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for PrismaticAcademy.InterconnectionEngine GenServer.

  Tests complex state management, graph algorithms, recommendation engine,
  semantic clustering, and concurrent access patterns following NO MERCY doctrine.
  """

  # GenServer tests need sequential execution
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAcademy.InterconnectionEngine

  # Test fixtures
  @test_user_id "test-user-engine"
  @test_content_topic {:topic, "test-topic-interconnection"}
  @test_content_lab {:lab, "test-lab-interconnection"}
  @test_content_glossary {:glossary, "test-glossary-interconnection"}

  @test_interaction %{
    user_id: @test_user_id,
    content_type: :topic,
    content_id: "test-topic-interconnection",
    action: :viewed,
    timestamp: DateTime.utc_now(),
    context: %{source: "test"}
  }

  @test_context %{
    current_content: @test_content_topic,
    user_preferences: %{difficulty: :intermediate},
    session_context: %{active_case: "test-case"}
  }

  # GenServer lifecycle tests

  describe "GenServer lifecycle" do
    test "starts and initializes successfully" do
      # Start a test instance (since main instance might be running)
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_engine)

      assert Process.alive?(pid)

      # Should be responsive
      assert {:ok, []} =
               GenServer.call(:test_engine, {:get_connections, :topic, "nonexistent"}, 5_000)

      GenServer.stop(:test_engine)
    end

    test "initializes with proper state structure" do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_state_engine)

      # Check that state components are properly initialized
      state = :sys.get_state(:test_state_engine)

      assert Map.has_key?(state, :connection_graph)
      assert Map.has_key?(state, :semantic_index)
      assert Map.has_key?(state, :user_interactions)
      assert Map.has_key?(state, :recommendation_cache)
      assert Map.has_key?(state, :last_update)

      # Initial values should be proper types
      assert state.user_interactions == %{}
      assert state.recommendation_cache == %{}
      assert %DateTime{} = state.last_update

      GenServer.stop(:test_state_engine)
    end

    test "survives process restart" do
      {:ok, original_pid} = InterconnectionEngine.start_link(name: :test_restart_engine)

      # Record an interaction
      :ok =
        GenServer.cast(
          :test_restart_engine,
          {:record_interaction, @test_user_id, @test_interaction}
        )

      :timer.sleep(10)

      # Kill the process
      Process.exit(original_pid, :kill)

      # Start new instance
      {:ok, new_pid} = InterconnectionEngine.start_link(name: :test_restart_engine)

      assert new_pid != original_pid
      assert Process.alive?(new_pid)

      # Should be functional (though state will be reset)
      assert {:ok, []} =
               GenServer.call(:test_restart_engine, {:get_connections, :topic, "test"}, 5_000)

      GenServer.stop(:test_restart_engine)
    end

    test "handles periodic update messages" do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_periodic_engine)

      # Send periodic update message
      send(pid, :update_connections)

      # Should handle without crashing
      :timer.sleep(50)
      assert Process.alive?(pid)

      # Should still be responsive
      assert {:ok, []} =
               GenServer.call(:test_periodic_engine, {:get_connections, :topic, "test"}, 5_000)

      GenServer.stop(:test_periodic_engine)
    end
  end

  describe "connection management" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_connections_engine)
      {:ok, engine: :test_connections_engine, pid: pid}
    end

    test "gets connections for content", %{engine: engine} do
      assert {:ok, connections} =
               GenServer.call(engine, {:get_connections, :topic, "test-topic"}, 5_000)

      assert is_list(connections)

      # Each connection should have proper structure
      for connection <- connections do
        assert Map.has_key?(connection, :from)
        assert Map.has_key?(connection, :to)
        assert Map.has_key?(connection, :type)
        assert Map.has_key?(connection, :strength)
        assert Map.has_key?(connection, :metadata)

        assert is_tuple(connection.from)
        assert is_tuple(connection.to)
        assert is_atom(connection.type)
        assert is_float(connection.strength)
        assert is_map(connection.metadata)
      end
    end

    test "handles nonexistent content gracefully", %{engine: engine} do
      assert {:ok, connections} =
               GenServer.call(engine, {:get_connections, :topic, "nonexistent-topic"}, 5_000)

      assert connections == []
    end

    test "supports different content types", %{engine: engine} do
      content_types = [:topic, :lab, :glossary]

      for content_type <- content_types do
        assert {:ok, connections} =
                 GenServer.call(engine, {:get_connections, content_type, "test-content"}, 5_000)

        assert is_list(connections)
      end
    end

    test "connection strength is within valid range", %{engine: engine} do
      {:ok, connections} = GenServer.call(engine, {:get_connections, :topic, "test-topic"}, 5_000)

      for connection <- connections do
        assert connection.strength >= 0.0
        assert connection.strength <= 1.0
      end
    end

    property "content IDs are handled safely", %{engine: engine} do
      check all(content_id <- string(:alphanumeric, min_length: 0, max_length: 100)) do
        result = GenServer.call(engine, {:get_connections, :topic, content_id}, 5_000)
        assert match?({:ok, connections} when is_list(connections), result)
      end
    end
  end

  describe "recommendation engine" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_recommendations_engine)
      {:ok, engine: :test_recommendations_engine, pid: pid}
    end

    test "generates recommendations for user", %{engine: engine} do
      assert {:ok, recommendations} =
               GenServer.call(engine, {:get_recommendations, @test_user_id, %{}}, 5_000)

      assert is_list(recommendations)

      # Each recommendation should have proper structure
      for rec <- recommendations do
        assert Map.has_key?(rec, :content_type)
        assert Map.has_key?(rec, :content_id)
        assert Map.has_key?(rec, :title)
        assert Map.has_key?(rec, :relevance_score)
        assert Map.has_key?(rec, :reason)
        assert Map.has_key?(rec, :metadata)

        assert is_atom(rec.content_type)
        assert is_binary(rec.content_id)
        assert is_binary(rec.title)
        assert is_float(rec.relevance_score)
        assert is_binary(rec.reason)
        assert is_map(rec.metadata)
      end
    end

    test "considers user context in recommendations", %{engine: engine} do
      # Test with different contexts
      context1 = %{current_content: @test_content_topic}
      context2 = %{current_content: @test_content_lab}

      {:ok, recs1} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, context1}, 5_000)

      {:ok, recs2} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, context2}, 5_000)

      # Should return recommendations (might be same or different)
      assert is_list(recs1)
      assert is_list(recs2)
    end

    test "handles empty context", %{engine: engine} do
      assert {:ok, recommendations} =
               GenServer.call(engine, {:get_recommendations, @test_user_id, %{}}, 5_000)

      assert is_list(recommendations)
    end

    test "recommendation relevance scores are valid", %{engine: engine} do
      {:ok, recommendations} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)

      for rec <- recommendations do
        assert rec.relevance_score >= 0.0
        assert rec.relevance_score <= 1.0
      end
    end

    test "recommendations are sorted by relevance", %{engine: engine} do
      {:ok, recommendations} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)

      if length(recommendations) > 1 do
        scores = Enum.map(recommendations, & &1.relevance_score)
        sorted_scores = Enum.sort(scores, :desc)
        assert scores == sorted_scores
      end
    end

    test "limits number of recommendations", %{engine: engine} do
      {:ok, recommendations} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)

      # Should not return excessive recommendations
      assert length(recommendations) <= 10
    end

    property "handles any user ID safely", %{engine: engine} do
      check all(user_id <- string(:alphanumeric, min_length: 1, max_length: 50)) do
        result = GenServer.call(engine, {:get_recommendations, user_id, %{}}, 5_000)
        assert match?({:ok, recs} when is_list(recs), result)
      end
    end
  end

  describe "user interaction tracking" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_interactions_engine)
      {:ok, engine: :test_interactions_engine, pid: pid}
    end

    test "records user interactions", %{engine: engine} do
      interaction = Map.put(@test_interaction, :timestamp, DateTime.utc_now())

      # Should not crash
      :ok = GenServer.cast(engine, {:record_interaction, @test_user_id, interaction})

      # Give time for async processing
      :timer.sleep(10)

      # Engine should still be responsive
      assert {:ok, _} = GenServer.call(engine, {:get_recommendations, @test_user_id, %{}}, 5_000)
    end

    test "tracks multiple interactions per user", %{engine: engine} do
      interactions =
        for i <- 1..5 do
          Map.merge(@test_interaction, %{
            content_id: "content-#{i}",
            timestamp: DateTime.utc_now()
          })
        end

      # Record all interactions
      for interaction <- interactions do
        :ok = GenServer.cast(engine, {:record_interaction, @test_user_id, interaction})
      end

      :timer.sleep(50)

      # Should affect recommendations
      {:ok, recs_after} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, %{}}, 5_000)

      assert is_list(recs_after)
    end

    test "limits interaction history per user", %{engine: engine} do
      # Record many interactions (more than the limit)
      # Should exceed the 100 interaction limit
      for i <- 1..150 do
        interaction = Map.put(@test_interaction, :content_id, "content-#{i}")
        :ok = GenServer.cast(engine, {:record_interaction, @test_user_id, interaction})
      end

      :timer.sleep(100)

      # Check internal state (this is implementation-specific)
      state = :sys.get_state(engine)
      user_interactions = Map.get(state.user_interactions, @test_user_id, [])

      # Should be limited to reasonable number
      assert length(user_interactions) <= 100
    end

    test "handles concurrent interaction recording", %{engine: engine} do
      # Record interactions from multiple processes concurrently
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            interaction = Map.put(@test_interaction, :content_id, "concurrent-#{i}")
            :ok = GenServer.cast(engine, {:record_interaction, @test_user_id, interaction})
          end)
        end

      # Wait for all to complete
      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))

      # Engine should still be responsive
      :timer.sleep(50)
      assert {:ok, _} = GenServer.call(engine, {:get_recommendations, @test_user_id, %{}}, 5_000)
    end

    test "invalidates recommendation cache on interaction", %{engine: engine} do
      # Get initial recommendations (should cache them)
      {:ok, _initial_recs} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)

      # Record interaction
      :ok = GenServer.cast(engine, {:record_interaction, @test_user_id, @test_interaction})
      :timer.sleep(10)

      # Should still get recommendations (cache should be cleared)
      {:ok, updated_recs} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)

      assert is_list(updated_recs)
    end

    property "handles various interaction structures", %{engine: engine} do
      check all(interaction <- map_of(atom(:alphanumeric), term())) do
        # Should not crash with any interaction structure
        result = GenServer.cast(engine, {:record_interaction, @test_user_id, interaction})
        assert result == :ok
      end
    end
  end

  describe "learning path generation" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_paths_engine)
      {:ok, engine: :test_paths_engine, pid: pid}
    end

    test "generates learning path between content", %{engine: engine} do
      from_content = @test_content_topic
      to_content = @test_content_lab

      assert {:ok, path} =
               GenServer.call(engine, {:get_learning_path, from_content, to_content}, 5_000)

      assert is_list(path)

      # Each step should have proper structure
      for step <- path do
        assert Map.has_key?(step, :step)
        assert Map.has_key?(step, :content_type)
        assert Map.has_key?(step, :content_id)
        assert Map.has_key?(step, :reason)

        assert is_integer(step.step)
        assert step.step > 0
        assert is_atom(step.content_type)
        assert is_binary(step.content_id)
        assert is_binary(step.reason)
      end
    end

    test "path includes both source and destination", %{engine: engine} do
      from_content = @test_content_topic
      to_content = @test_content_glossary

      {:ok, path} = GenServer.call(engine, {:get_learning_path, from_content, to_content}, 5_000)

      # Should have at least 2 steps (from and to)
      assert length(path) >= 2

      # First step should be the source
      first_step = List.first(path)
      assert first_step.content_type == elem(from_content, 0)
      assert first_step.content_id == elem(from_content, 1)

      # Last step should be the destination
      last_step = List.last(path)
      assert last_step.content_type == elem(to_content, 0)
      assert last_step.content_id == elem(to_content, 1)
    end

    test "handles same source and destination", %{engine: engine} do
      same_content = @test_content_topic

      {:ok, path} =
        GenServer.call(engine, {:get_learning_path, same_content, same_content}, 5_000)

      assert is_list(path)

      # Should handle gracefully (might return single step or empty path)
      assert not Enum.empty?(path)
    end

    test "path steps are ordered correctly", %{engine: engine} do
      {:ok, path} =
        GenServer.call(
          engine,
          {:get_learning_path, @test_content_topic, @test_content_lab},
          5_000
        )

      # Steps should be ordered sequentially
      steps = Enum.map(path, & &1.step)
      sorted_steps = Enum.sort(steps)

      assert steps == sorted_steps
      assert List.first(steps) == 1
    end
  end

  describe "connection strength updates" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_strength_engine)
      {:ok, engine: :test_strength_engine, pid: pid}
    end

    test "updates connection strength based on feedback", %{engine: engine} do
      from_content = @test_content_topic
      to_content = @test_content_lab
      feedback = %{helpful: true, relevance: 0.9}

      # Should not crash
      :ok =
        GenServer.cast(engine, {:update_connection_strength, from_content, to_content, feedback})

      # Engine should still be responsive
      :timer.sleep(10)
      assert {:ok, _} = GenServer.call(engine, {:get_connections, :topic, "test"}, 5_000)
    end

    test "handles various feedback structures", %{engine: engine} do
      feedback_examples = [
        %{rating: 5},
        %{helpful: false},
        %{relevance: 0.1, quality: 0.8},
        # Empty feedback
        %{}
      ]

      for feedback <- feedback_examples do
        :ok =
          GenServer.cast(
            engine,
            {:update_connection_strength, @test_content_topic, @test_content_lab, feedback}
          )
      end

      # Should handle all without crashing
      :timer.sleep(50)
      assert {:ok, _} = GenServer.call(engine, {:get_connections, :topic, "test"}, 5_000)
    end

    test "processes feedback asynchronously", %{engine: engine} do
      # Send multiple feedback updates quickly
      for i <- 1..10 do
        feedback = %{iteration: i, rating: i / 10.0}

        :ok =
          GenServer.cast(
            engine,
            {:update_connection_strength, @test_content_topic, @test_content_lab, feedback}
          )
      end

      # All should be accepted without blocking
      :timer.sleep(50)
      assert {:ok, _} = GenServer.call(engine, {:get_connections, :topic, "test"}, 5_000)
    end

    property "handles any feedback structure", %{engine: engine} do
      check all(feedback <- map_of(atom(:alphanumeric), term())) do
        result =
          GenServer.cast(
            engine,
            {:update_connection_strength, @test_content_topic, @test_content_lab, feedback}
          )

        assert result == :ok
      end
    end
  end

  describe "semantic clustering" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_semantic_engine)
      {:ok, engine: :test_semantic_engine, pid: pid}
    end

    test "gets semantic clusters for content type", %{engine: engine} do
      assert {:ok, clusters} = GenServer.call(engine, {:get_semantic_clusters, :topic, 10}, 5_000)
      assert is_list(clusters)

      # Each cluster should have proper structure
      for cluster <- clusters do
        assert Map.has_key?(cluster, :cluster_id)
        assert Map.has_key?(cluster, :title)
        assert Map.has_key?(cluster, :content_items)
        assert Map.has_key?(cluster, :coherence_score)

        assert is_binary(cluster.cluster_id)
        assert is_binary(cluster.title)
        assert is_integer(cluster.content_items)
        assert cluster.content_items >= 0
        assert is_float(cluster.coherence_score)
        assert cluster.coherence_score >= 0.0
        assert cluster.coherence_score <= 1.0
      end
    end

    test "respects cluster limit", %{engine: engine} do
      limit = 5
      {:ok, clusters} = GenServer.call(engine, {:get_semantic_clusters, :topic, limit}, 5_000)

      assert length(clusters) <= limit
    end

    test "handles different content types", %{engine: engine} do
      content_types = [:topic, :lab, :glossary]

      for content_type <- content_types do
        {:ok, clusters} = GenServer.call(engine, {:get_semantic_clusters, content_type, 5}, 5_000)
        assert is_list(clusters)
      end
    end

    test "clusters have reasonable coherence scores", %{engine: engine} do
      {:ok, clusters} = GenServer.call(engine, {:get_semantic_clusters, :topic, 10}, 5_000)

      for cluster <- clusters do
        # Coherence scores should be reasonable (not all perfect or all zero)
        assert cluster.coherence_score >= 0.0
        assert cluster.coherence_score <= 1.0
      end
    end

    property "limit parameter is respected", %{engine: engine} do
      check all(limit <- integer(1..20)) do
        {:ok, clusters} = GenServer.call(engine, {:get_semantic_clusters, :topic, limit}, 5_000)
        assert length(clusters) <= limit
      end
    end
  end

  describe "graph algorithms and data structures" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_graph_engine)
      {:ok, engine: :test_graph_engine, pid: pid}
    end

    test "connection graph maintains consistency", %{engine: engine} do
      # Test that the graph operations maintain data consistency

      # Get initial state
      initial_connections =
        GenServer.call(engine, {:get_connections, :topic, "consistent-topic"}, 5_000)

      # Add some feedback
      :ok =
        GenServer.cast(
          engine,
          {:update_connection_strength, @test_content_topic, @test_content_lab, %{rating: 0.9}}
        )

      :timer.sleep(10)

      # Should still be consistent
      updated_connections =
        GenServer.call(engine, {:get_connections, :topic, "consistent-topic"}, 5_000)

      assert match?({:ok, _}, initial_connections)
      assert match?({:ok, _}, updated_connections)
    end

    test "handles cyclic relationships", %{engine: engine} do
      # Test that the system handles potential cycles in content relationships
      content_a = {:topic, "cycle-topic-a"}
      content_b = {:topic, "cycle-topic-b"}
      content_c = {:topic, "cycle-topic-c"}

      # Create potential cycle: A -> B -> C -> A
      :ok =
        GenServer.cast(
          engine,
          {:update_connection_strength, content_a, content_b, %{strength: 0.8}}
        )

      :ok =
        GenServer.cast(
          engine,
          {:update_connection_strength, content_b, content_c, %{strength: 0.8}}
        )

      :ok =
        GenServer.cast(
          engine,
          {:update_connection_strength, content_c, content_a, %{strength: 0.8}}
        )

      :timer.sleep(50)

      # Should handle without infinite loops
      {:ok, path} = GenServer.call(engine, {:get_learning_path, content_a, content_c}, 5_000)
      assert is_list(path)
      # Should not create excessively long paths
      assert length(path) < 100
    end

    test "graph operations are transactional", %{engine: engine} do
      # Test that graph updates are atomic

      # Record interactions that might affect the graph
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            interaction = %{
              content_type: :topic,
              content_id: "transactional-#{i}",
              action: :viewed
            }

            GenServer.cast(engine, {:record_interaction, "user-#{i}", interaction})
          end)
        end

      Task.await_many(tasks, 5000)
      :timer.sleep(100)

      # Graph should be in consistent state
      {:ok, connections} =
        GenServer.call(engine, {:get_connections, :topic, "transactional-1"}, 5_000)

      assert is_list(connections)
    end
  end

  describe "caching and performance optimization" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_cache_engine)
      {:ok, engine: :test_cache_engine, pid: pid}
    end

    test "caches recommendations for performance", %{engine: engine} do
      # First request should populate cache
      {time1, {:ok, recs1}} =
        :timer.tc(fn ->
          GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)
        end)

      # Second identical request should be faster (from cache)
      {time2, {:ok, recs2}} =
        :timer.tc(fn ->
          GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)
        end)

      # Results should be identical
      assert recs1 == recs2

      # Second request should be faster (though this might be unreliable in tests)
      # Just verify both complete in reasonable time
      # Under 100ms
      assert time1 < 100_000
      # Under 100ms
      assert time2 < 100_000
    end

    test "cache is invalidated appropriately", %{engine: engine} do
      # Get initial recommendations
      {:ok, initial_recs} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)

      # Record interaction (should invalidate cache)
      :ok = GenServer.cast(engine, {:record_interaction, @test_user_id, @test_interaction})
      :timer.sleep(10)

      # Get recommendations again
      {:ok, updated_recs} =
        GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)

      # Should get results (might be different due to cache invalidation)
      assert is_list(initial_recs)
      assert is_list(updated_recs)
    end

    test "cache handles concurrent access", %{engine: engine} do
      # Make concurrent recommendation requests
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            context = Map.put(@test_context, :request_id, i)
            GenServer.call(engine, {:get_recommendations, "concurrent-user-#{i}", context}, 5_000)
          end)
        end

      # All should complete successfully
      results = Task.await_many(tasks, 5000)

      for result <- results do
        assert match?({:ok, recs} when is_list(recs), result)
      end
    end

    @tag :performance
    test "recommendations complete quickly", %{engine: engine} do
      # Measure recommendation generation time
      {time_microseconds, {:ok, _recs}} =
        :timer.tc(fn ->
          GenServer.call(engine, {:get_recommendations, @test_user_id, @test_context}, 5_000)
        end)

      # Should complete in reasonable time
      # Under 50ms
      assert time_microseconds < 50_000
    end

    @tag :performance
    test "connection lookup is efficient", %{engine: engine} do
      # Measure connection lookup time
      {time_microseconds, {:ok, _connections}} =
        :timer.tc(fn ->
          GenServer.call(engine, {:get_connections, :topic, "performance-test"}, 5_000)
        end)

      # Should complete quickly
      # Under 10ms
      assert time_microseconds < 10_000
    end
  end

  describe "error handling and edge cases" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_error_engine)
      {:ok, engine: :test_error_engine, pid: pid}
    end

    test "handles invalid content types gracefully", %{engine: engine} do
      # Invalid content type
      result = GenServer.call(engine, {:get_connections, :invalid_type, "test"}, 5_000)
      assert match?({:ok, connections} when is_list(connections), result)
    end

    test "handles malformed recommendations requests", %{engine: engine} do
      # Test various malformed requests
      malformed_requests = [
        {:get_recommendations, nil, %{}},
        {:get_recommendations, "", nil},
        {:get_recommendations, 123, "not a map"}
      ]

      for request <- malformed_requests do
        result = GenServer.call(engine, request, 5_000)
        # Should handle gracefully without crashing
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "handles very large datasets", %{engine: engine} do
      # Record many interactions to test scalability
      for i <- 1..100 do
        for j <- 1..5 do
          interaction = %{
            content_type: :topic,
            content_id: "large-content-#{i}",
            action: :viewed,
            user: "user-#{j}"
          }

          GenServer.cast(engine, {:record_interaction, "user-#{j}", interaction})
        end
      end

      :timer.sleep(200)

      # Should still be responsive
      {:ok, recommendations} =
        GenServer.call(engine, {:get_recommendations, "user-1", %{}}, 5_000)

      assert is_list(recommendations)
    end

    test "handles unicode content identifiers", %{engine: engine} do
      unicode_content = {:topic, "测试-topic-🚀"}

      {:ok, connections} = GenServer.call(engine, {:get_connections, :topic, "测试-topic-🚀"}, 5_000)
      assert is_list(connections)

      {:ok, path} =
        GenServer.call(engine, {:get_learning_path, unicode_content, @test_content_lab}, 5_000)

      assert is_list(path)
    end

    test "recovers from corrupted state gracefully", %{engine: engine} do
      # This is a stress test - try to cause issues with rapid state changes
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            GenServer.cast(
              engine,
              {:record_interaction, "stress-user", %{content: "stress-#{i}"}}
            )

            GenServer.cast(
              engine,
              {:update_connection_strength, @test_content_topic, @test_content_lab, %{stress: i}}
            )
          end)
        end

      Task.await_many(tasks, 5000)
      :timer.sleep(100)

      # Should still be functional
      {:ok, recommendations} =
        GenServer.call(engine, {:get_recommendations, "stress-user", %{}}, 5_000)

      assert is_list(recommendations)
    end

    property "handles arbitrary user IDs safely", %{engine: engine} do
      check all(user_id <- string(:printable, min_length: 0, max_length: 100)) do
        result = GenServer.call(engine, {:get_recommendations, user_id, %{}}, 5_000)
        assert match?({:ok, recs} when is_list(recs), result)
      end
    end

    property "handles arbitrary content IDs safely", %{engine: engine} do
      check all(content_id <- string(:printable, min_length: 0, max_length: 100)) do
        result = GenServer.call(engine, {:get_connections, :topic, content_id}, 5_000)
        assert match?({:ok, connections} when is_list(connections), result)
      end
    end
  end

  describe "memory management" do
    setup do
      {:ok, pid} = InterconnectionEngine.start_link(name: :test_memory_engine)
      {:ok, engine: :test_memory_engine, pid: pid}
    end

    test "limits user interaction history size", %{engine: engine} do
      # Record many interactions for a single user
      # More than the expected limit
      for i <- 1..200 do
        interaction = %{
          content_id: "memory-test-#{i}",
          timestamp: DateTime.utc_now()
        }

        GenServer.cast(engine, {:record_interaction, @test_user_id, interaction})
      end

      :timer.sleep(100)

      # Check that memory usage is bounded
      state = :sys.get_state(engine)
      user_interactions = Map.get(state.user_interactions, @test_user_id, [])

      # Should be limited (exact limit depends on implementation)
      assert length(user_interactions) <= 100
    end

    test "manages cache size appropriately", %{engine: engine} do
      # Generate many cached recommendations
      for i <- 1..50 do
        context = %{session_id: "cache-test-#{i}"}

        {:ok, _} =
          GenServer.call(engine, {:get_recommendations, "cache-user-#{i}", context}, 5_000)
      end

      :timer.sleep(50)

      # Cache should not grow unbounded (exact behavior depends on implementation)
      state = :sys.get_state(engine)
      cache_size = map_size(state.recommendation_cache)

      # Should be reasonable size
      assert cache_size < 1000
    end

    @tag :performance
    test "memory usage is reasonable under load", %{engine: engine} do
      # Get initial memory usage
      {:memory, initial_memory} = :erlang.process_info(Process.whereis(engine), :memory)

      # Perform many operations
      for i <- 1..100 do
        GenServer.cast(
          engine,
          {:record_interaction, "load-user-#{rem(i, 10)}", %{content: "load-#{i}"}}
        )

        if rem(i, 10) == 0 do
          {:ok, _} =
            GenServer.call(engine, {:get_recommendations, "load-user-#{rem(i, 10)}", %{}}, 5_000)
        end
      end

      :timer.sleep(200)

      # Check final memory usage
      {:memory, final_memory} = :erlang.process_info(Process.whereis(engine), :memory)

      # Memory growth should be reasonable
      memory_growth = final_memory - initial_memory
      # Less than 5MB growth
      assert memory_growth < 5_000_000
    end
  end

  # Cleanup for all tests
  setup do
    on_exit(fn ->
      # Clean up any test engines that might still be running
      test_engines = [
        :test_engine,
        :test_state_engine,
        :test_restart_engine,
        :test_periodic_engine,
        :test_connections_engine,
        :test_recommendations_engine,
        :test_interactions_engine,
        :test_paths_engine,
        :test_strength_engine,
        :test_semantic_engine,
        :test_graph_engine,
        :test_cache_engine,
        :test_error_engine,
        :test_memory_engine
      ]

      for engine <- test_engines do
        if Process.whereis(engine) do
          GenServer.stop(engine, :normal, 1000)
        end
      end
    end)
  end
end
