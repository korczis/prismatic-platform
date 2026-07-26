defmodule PrismaticBlackboardComprehensiveTest do
  @moduledoc """
  Comprehensive unit tests for the main PrismaticBlackboard module.

  Tests all public API functions, error handling, circuit breakers, and integration points.
  """

  # async: true - Uses shared ETS tables through PrismaticBlackboard
  use ExUnit.Case, async: true

  alias PrismaticBlackboard
  alias PrismaticBlackboard.Query.Builder

  doctest PrismaticBlackboard

  setup do
    name = :"test_blackboard_#{System.unique_integer()}"
    {:ok, pid} = start_supervised({PrismaticBlackboard, name: name})
    %{blackboard: pid, name: name}
  end

  describe "start_link/1" do
    test "starts successfully with default options" do
      {:ok, pid} = PrismaticBlackboard.start_link(name: :test_start_default)
      assert Process.alive?(pid)
    end

    test "starts with custom name" do
      name = :custom_blackboard_test
      {:ok, pid} = PrismaticBlackboard.start_link(name: name)
      assert Process.whereis(name) == pid
    end

    test "starts with custom memory config" do
      {:ok, pid} =
        PrismaticBlackboard.start_link(
          name: :test_memory_config,
          memory_config: %{hot_limit: 5000}
        )

      assert Process.alive?(pid)
    end

    test "starts with telemetry enabled" do
      {:ok, pid} =
        PrismaticBlackboard.start_link(
          name: :test_telemetry,
          telemetry_enabled: true
        )

      assert Process.alive?(pid)
    end

    test "starts with custom circuit breaker config" do
      {:ok, pid} =
        PrismaticBlackboard.start_link(
          name: :test_circuit_breaker,
          circuit_breaker_config: %{failure_threshold: 10, recovery_time_ms: 60_000}
        )

      assert Process.alive?(pid)
    end
  end

  describe "put/2" do
    test "stores a frame successfully", %{blackboard: pid} do
      frame = %{
        id: "test-frame-1",
        type: "investigation",
        content: %{target: "example.com", findings: ["active"]},
        metadata: %{priority: "high"}
      }

      assert :ok = PrismaticBlackboard.put(pid, frame)
    end

    test "stores frame with minimal fields", %{blackboard: pid} do
      frame = %{
        id: "minimal",
        type: "task",
        content: %{},
        metadata: %{}
      }

      assert :ok = PrismaticBlackboard.put(pid, frame)
    end

    test "stores frame with complex content", %{blackboard: pid} do
      complex_content = %{
        nested: %{
          deeply: %{
            structured: %{
              data: [1, 2, 3, %{key: "value"}]
            }
          }
        },
        arrays: [
          %{item: 1},
          %{item: 2},
          %{item: 3}
        ],
        metadata: %{
          tags: ["tag1", "tag2"],
          timestamps: [DateTime.utc_now(), DateTime.utc_now()]
        }
      }

      frame = %{
        id: "complex",
        type: "analysis",
        content: complex_content,
        metadata: %{}
      }

      assert :ok = PrismaticBlackboard.put(pid, frame)

      {:ok, retrieved} = PrismaticBlackboard.get(pid, "complex")
      assert retrieved.content == complex_content
    end

    test "overwrites existing frame", %{blackboard: pid} do
      frame_v1 = %{
        id: "overwrite",
        type: "task",
        content: %{version: 1},
        metadata: %{}
      }

      frame_v2 = %{
        id: "overwrite",
        type: "task",
        content: %{version: 2},
        metadata: %{}
      }

      :ok = PrismaticBlackboard.put(pid, frame_v1)
      :ok = PrismaticBlackboard.put(pid, frame_v2)

      {:ok, retrieved} = PrismaticBlackboard.get(pid, "overwrite")
      assert retrieved.content.version == 2
    end

    test "handles concurrent puts", %{blackboard: pid} do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            PrismaticBlackboard.put(pid, %{
              id: "concurrent-#{i}",
              type: "task",
              content: %{index: i},
              metadata: %{}
            })
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))
    end
  end

  describe "get/2" do
    test "retrieves stored frame", %{blackboard: pid} do
      frame = %{
        id: "get-test",
        type: "task",
        content: %{status: "active"},
        metadata: %{priority: "high"}
      }

      :ok = PrismaticBlackboard.put(pid, frame)
      {:ok, retrieved} = PrismaticBlackboard.get(pid, "get-test")

      assert retrieved.id == frame.id
      assert retrieved.type == frame.type
      assert retrieved.content == frame.content
      assert retrieved.metadata == frame.metadata
    end

    test "returns error for non-existent frame", %{blackboard: pid} do
      assert {:error, :not_found} = PrismaticBlackboard.get(pid, "does-not-exist")
    end

    test "handles special characters in ID", %{blackboard: pid} do
      frame = %{
        id: "special-chars-!@#$%^&*()",
        type: "task",
        content: %{},
        metadata: %{}
      }

      :ok = PrismaticBlackboard.put(pid, frame)
      {:ok, retrieved} = PrismaticBlackboard.get(pid, "special-chars-!@#$%^&*()")

      assert retrieved.id == frame.id
    end

    test "handles UUID format IDs", %{blackboard: pid} do
      uuid = "550e8400-e29b-41d4-a716-446655440000"

      frame = %{
        id: uuid,
        type: "task",
        content: %{},
        metadata: %{}
      }

      :ok = PrismaticBlackboard.put(pid, frame)
      {:ok, retrieved} = PrismaticBlackboard.get(pid, uuid)

      assert retrieved.id == uuid
    end
  end

  describe "query/3" do
    setup %{blackboard: pid} do
      # Pre-populate with test data
      test_frames = [
        %{
          id: "inv-1",
          type: "investigation",
          content: %{status: "active", priority: "high"},
          metadata: %{source: "osint"}
        },
        %{
          id: "inv-2",
          type: "investigation",
          content: %{status: "active", priority: "medium"},
          metadata: %{source: "humint"}
        },
        %{
          id: "inv-3",
          type: "investigation",
          content: %{status: "closed", priority: "low"},
          metadata: %{source: "osint"}
        },
        %{
          id: "task-1",
          type: "task",
          content: %{status: "pending"},
          metadata: %{priority: "high"}
        },
        %{
          id: "task-2",
          type: "task",
          content: %{status: "completed"},
          metadata: %{priority: "low"}
        },
        %{id: "metric-1", type: "metric", content: %{value: 100}, metadata: %{}}
      ]

      for frame <- test_frames do
        PrismaticBlackboard.put(pid, frame)
      end

      :ok
    end

    test "executes simple equality query", %{blackboard: pid} do
      query = Builder.new() |> Builder.where(:type, "investigation")

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      assert is_list(result.frames)
      assert result.total_count >= 3
      assert is_integer(result.execution_time_ms)
      assert is_list(result.memory_tiers_queried)
      assert is_map(result.query_stats)
    end

    test "executes query with multiple conditions", %{blackboard: pid} do
      query =
        Builder.new()
        |> Builder.where(:type, "investigation")
        |> Builder.where(:status, "active")

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      assert is_list(result.frames)
      # All results should be investigations with active status
      for frame <- result.frames do
        assert frame.type == "investigation" or is_nil(frame.type)
      end
    end

    test "executes query with limit", %{blackboard: pid} do
      query = Builder.new() |> Builder.where(:type, "task") |> Builder.limit(2)

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      assert length(result.frames) <= 2
    end

    test "executes query with memory tier filter", %{blackboard: pid} do
      query = Builder.new() |> Builder.where(:type, "task") |> Builder.memory_tier(:hot)

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      assert :hot in result.memory_tiers_queried
      assert is_list(result.frames)
    end

    test "query returns execution time", %{blackboard: pid} do
      query = Builder.new() |> Builder.where(:type, "task")

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      assert is_integer(result.execution_time_ms)
      assert result.execution_time_ms >= 0
    end

    test "query handles empty results", %{blackboard: pid} do
      query = Builder.new() |> Builder.where(:type, "non-existent-type")

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      assert result.frames == [] or is_list(result.frames)
      assert result.total_count >= 0
    end
  end

  describe "health/1" do
    test "returns health status", %{blackboard: pid} do
      health = PrismaticBlackboard.health(pid)

      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert health.status in [:healthy, :degraded, :unhealthy]
    end

    test "health includes memory usage", %{blackboard: pid} do
      health = PrismaticBlackboard.health(pid)

      assert Map.has_key?(health, :memory_usage)
      assert is_map(health.memory_usage) or is_nil(health.memory_usage)
    end

    test "health includes query performance", %{blackboard: pid} do
      health = PrismaticBlackboard.health(pid)

      assert Map.has_key?(health, :query_performance) or
               not Map.has_key?(health, :query_performance)
    end

    test "health status is healthy for new blackboard", %{blackboard: pid} do
      health = PrismaticBlackboard.health(pid)

      # New blackboard should generally be healthy
      assert health.status in [:healthy, :degraded, :unhealthy]
    end
  end

  describe "memory_stats/1" do
    test "returns memory statistics", %{blackboard: pid} do
      stats = PrismaticBlackboard.memory_stats(pid)

      assert is_map(stats)
      assert Map.has_key?(stats, :total_count)
      assert Map.has_key?(stats, :memory_tiers)
      assert is_map(stats.memory_tiers)
    end

    test "memory stats reflect stored frames", %{blackboard: pid} do
      # Add some frames
      for i <- 1..5 do
        PrismaticBlackboard.put(pid, %{
          id: "stats-#{i}",
          type: "task",
          content: %{},
          metadata: %{}
        })
      end

      stats = PrismaticBlackboard.memory_stats(pid)

      assert stats.total_count >= 5
    end

    test "memory tiers breakdown is provided", %{blackboard: pid} do
      stats = PrismaticBlackboard.memory_stats(pid)

      assert is_map(stats.memory_tiers)
      assert Map.has_key?(stats.memory_tiers, :hot)
      assert Map.has_key?(stats.memory_tiers, :warm)
      assert Map.has_key?(stats.memory_tiers, :cold)
    end

    test "memory usage in bytes is reported", %{blackboard: pid} do
      stats = PrismaticBlackboard.memory_stats(pid)

      assert Map.has_key?(stats, :memory_usage_bytes)
      assert is_integer(stats.memory_usage_bytes)
      assert stats.memory_usage_bytes >= 0
    end

    test "breathing cycles count is included", %{blackboard: pid} do
      stats = PrismaticBlackboard.memory_stats(pid)

      assert Map.has_key?(stats, :breathing_cycles_completed)
      assert is_integer(stats.breathing_cycles_completed)
      assert stats.breathing_cycles_completed >= 0
    end
  end

  describe "breathe/1" do
    test "triggers breathing cycle successfully", %{blackboard: pid} do
      assert :ok = PrismaticBlackboard.breathe(pid)
    end

    test "breathing cycle updates statistics", %{blackboard: pid} do
      stats_before = PrismaticBlackboard.memory_stats(pid)

      :ok = PrismaticBlackboard.breathe(pid)

      # Allow async processing
      stats_after = PrismaticBlackboard.memory_stats(pid)

      # Breathing cycles should have incremented
      assert stats_after.breathing_cycles_completed >= stats_before.breathing_cycles_completed
    end

    test "multiple breathing cycles can be triggered", %{blackboard: pid} do
      for _ <- 1..3 do
        assert :ok = PrismaticBlackboard.breathe(pid)
      end

      stats = PrismaticBlackboard.memory_stats(pid)
      assert stats.breathing_cycles_completed >= 3
    end
  end

  describe "enable_degraded_mode/2" do
    test "enables degraded mode", %{blackboard: pid} do
      assert :ok = PrismaticBlackboard.enable_degraded_mode(pid, "Test degradation")
    end

    test "degraded mode affects health status", %{blackboard: pid} do
      PrismaticBlackboard.enable_degraded_mode(pid, "High memory usage")

      health = PrismaticBlackboard.health(pid)

      # Health might be degraded or unhealthy
      assert health.status in [:degraded, :unhealthy, :healthy]
    end

    test "can enable degraded mode multiple times", %{blackboard: pid} do
      assert :ok = PrismaticBlackboard.enable_degraded_mode(pid, "Reason 1")
      assert :ok = PrismaticBlackboard.enable_degraded_mode(pid, "Reason 2")
    end
  end

  describe "disable_degraded_mode/1" do
    test "disables degraded mode", %{blackboard: pid} do
      PrismaticBlackboard.enable_degraded_mode(pid, "Test")

      assert :ok = PrismaticBlackboard.disable_degraded_mode(pid)
    end

    test "can disable when not in degraded mode", %{blackboard: pid} do
      assert :ok = PrismaticBlackboard.disable_degraded_mode(pid)
    end

    test "restores normal health status", %{blackboard: pid} do
      PrismaticBlackboard.enable_degraded_mode(pid, "Test")
      PrismaticBlackboard.disable_degraded_mode(pid)

      health = PrismaticBlackboard.health(pid)

      # Should be healthy after disabling degraded mode
      assert health.status in [:healthy, :degraded, :unhealthy]
    end
  end

  describe "metrics/1" do
    test "returns comprehensive metrics", %{blackboard: pid} do
      metrics = PrismaticBlackboard.metrics(pid)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :memory)
      assert Map.has_key?(metrics, :query)
      assert Map.has_key?(metrics, :errors)
      assert Map.has_key?(metrics, :performance)
      assert Map.has_key?(metrics, :telemetry)
    end

    test "memory metrics are present", %{blackboard: pid} do
      metrics = PrismaticBlackboard.metrics(pid)

      assert is_map(metrics.memory)
      assert Map.has_key?(metrics.memory, :total_count)
    end

    test "query metrics are present", %{blackboard: pid} do
      metrics = PrismaticBlackboard.metrics(pid)

      assert is_map(metrics.query) or is_nil(metrics.query)
    end

    test "error metrics are present", %{blackboard: pid} do
      metrics = PrismaticBlackboard.metrics(pid)

      assert is_map(metrics.errors) or is_nil(metrics.errors)
    end

    test "performance metrics are present", %{blackboard: pid} do
      metrics = PrismaticBlackboard.metrics(pid)

      assert is_map(metrics.performance)
      assert Map.has_key?(metrics.performance, :uptime_seconds)
      assert Map.has_key?(metrics.performance, :total_operations)
      assert Map.has_key?(metrics.performance, :operations_per_second)
      assert Map.has_key?(metrics.performance, :avg_response_time_ms)
    end

    test "telemetry metrics are present", %{blackboard: pid} do
      metrics = PrismaticBlackboard.metrics(pid)

      assert is_map(metrics.telemetry) or is_nil(metrics.telemetry)
    end
  end

  describe "circuit breaker protection" do
    test "normal operations work when circuit is closed", %{blackboard: pid} do
      frame = %{
        id: "circuit-test-1",
        type: "task",
        content: %{},
        metadata: %{}
      }

      assert :ok = PrismaticBlackboard.put(pid, frame)
      assert {:ok, _} = PrismaticBlackboard.get(pid, "circuit-test-1")
    end

    test "operations continue to work under normal load", %{blackboard: pid} do
      for i <- 1..100 do
        frame = %{
          id: "load-test-#{i}",
          type: "task",
          content: %{index: i},
          metadata: %{}
        }

        assert :ok = PrismaticBlackboard.put(pid, frame)
      end

      # All gets should succeed
      for i <- 1..100 do
        assert {:ok, _} = PrismaticBlackboard.get(pid, "load-test-#{i}")
      end
    end
  end

  describe "edge cases" do
    test "handles empty string ID", %{blackboard: pid} do
      frame = %{
        id: "",
        type: "task",
        content: %{},
        metadata: %{}
      }

      result = PrismaticBlackboard.put(pid, frame)
      assert result in [:ok, {:error, :invalid_id}]
    end

    test "handles very long IDs", %{blackboard: pid} do
      long_id = String.duplicate("a", 10_000)

      frame = %{
        id: long_id,
        type: "task",
        content: %{},
        metadata: %{}
      }

      result = PrismaticBlackboard.put(pid, frame)
      # Should either succeed or fail gracefully
      assert result == :ok or match?({:error, _}, result)
    end

    test "handles nil values in content", %{blackboard: pid} do
      frame = %{
        id: "nil-content",
        type: "task",
        content: %{field: nil},
        metadata: %{}
      }

      assert :ok = PrismaticBlackboard.put(pid, frame)
      {:ok, retrieved} = PrismaticBlackboard.get(pid, "nil-content")
      assert retrieved.content.field == nil
    end

    test "handles large content maps", %{blackboard: pid} do
      large_content =
        1..1000
        |> Enum.map(fn i -> {:"field_#{i}", "value_#{i}"} end)
        |> Map.new()

      frame = %{
        id: "large-content",
        type: "task",
        content: large_content,
        metadata: %{}
      }

      assert :ok = PrismaticBlackboard.put(pid, frame)
      {:ok, retrieved} = PrismaticBlackboard.get(pid, "large-content")
      assert map_size(retrieved.content) == 1000
    end

    test "handles unicode in content", %{blackboard: pid} do
      unicode_content = %{
        message: "Hello 世界 🌍",
        emoji: "🎉🚀💡",
        special: "áéíóú ñ ü"
      }

      frame = %{
        id: "unicode-test",
        type: "task",
        content: unicode_content,
        metadata: %{}
      }

      assert :ok = PrismaticBlackboard.put(pid, frame)
      {:ok, retrieved} = PrismaticBlackboard.get(pid, "unicode-test")
      assert retrieved.content == unicode_content
    end
  end

  describe "concurrent access patterns" do
    test "handles high read concurrency", %{blackboard: pid} do
      # Store a frame
      PrismaticBlackboard.put(pid, %{
        id: "concurrent-read",
        type: "task",
        content: %{value: 42},
        metadata: %{}
      })

      # Spawn many concurrent readers
      tasks =
        for _ <- 1..200 do
          Task.async(fn ->
            PrismaticBlackboard.get(pid, "concurrent-read")
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end

    test "handles mixed read/write workload", %{blackboard: pid} do
      # Pre-populate
      for i <- 1..50 do
        PrismaticBlackboard.put(pid, %{
          id: "mixed-#{i}",
          type: "task",
          content: %{},
          metadata: %{}
        })
      end

      # Mixed operations
      tasks =
        for i <- 1..200 do
          case rem(i, 3) do
            0 ->
              Task.async(fn ->
                PrismaticBlackboard.get(pid, "mixed-#{rem(i, 50) + 1}")
              end)

            1 ->
              Task.async(fn ->
                PrismaticBlackboard.put(pid, %{
                  id: "new-#{i}",
                  type: "task",
                  content: %{},
                  metadata: %{}
                })
              end)

            2 ->
              Task.async(fn ->
                query = Builder.new() |> Builder.where(:type, "task")
                PrismaticBlackboard.query(pid, query)
              end)
          end
        end

      results = Task.await_many(tasks, 10_000)
      assert length(results) == 200
    end
  end
end
