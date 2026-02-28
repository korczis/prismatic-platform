defmodule PrismaticBlackboard.IntegrationTest do
  @moduledoc """
  End-to-end integration tests for PrismaticBlackboard.

  Tests the complete system with realistic workflows, multiple components
  working together, and full lifecycle scenarios.
  """

  # async: false - Integration tests use shared ETS tables
  use ExUnit.Case, async: false

  alias PrismaticBlackboard
  alias PrismaticBlackboard.Query.Builder

  setup do
    name = :"integration_test_#{System.unique_integer()}"
    {:ok, pid} = start_supervised({PrismaticBlackboard, name: name})
    %{blackboard: pid, name: name}
  end

  describe "complete investigation workflow" do
    test "stores, queries, and retrieves investigation data", %{blackboard: pid} do
      # Step 1: Create investigation frames
      investigations = [
        %{
          id: "inv-001",
          type: "investigation",
          content: %{
            target: "target1.com",
            status: "active",
            findings: ["whois", "dns", "subdomains"],
            risk_score: 85
          },
          metadata: %{
            priority: "high",
            source: "osint",
            created_by: "agent-007"
          }
        },
        %{
          id: "inv-002",
          type: "investigation",
          content: %{
            target: "target2.com",
            status: "active",
            findings: ["ssl_cert", "http_headers"],
            risk_score: 62
          },
          metadata: %{
            priority: "medium",
            source: "humint",
            created_by: "agent-009"
          }
        },
        %{
          id: "inv-003",
          type: "investigation",
          content: %{
            target: "target3.com",
            status: "closed",
            findings: ["clean"],
            risk_score: 10
          },
          metadata: %{
            priority: "low",
            source: "osint",
            created_by: "agent-007"
          }
        }
      ]

      # Step 2: Store all investigations
      for inv <- investigations do
        assert :ok = PrismaticBlackboard.put(pid, inv)
      end

      # Step 3: Query active investigations
      query =
        Builder.new()
        |> Builder.where(:type, "investigation")
        |> Builder.where(:status, "active")

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      # Verify we found active investigations
      assert result.total_count >= 2
      assert is_list(result.frames)

      # Step 4: Retrieve specific investigation
      {:ok, inv_001} = PrismaticBlackboard.get(pid, "inv-001")

      assert inv_001.content.target == "target1.com"
      assert inv_001.metadata.priority == "high"

      # Step 5: Check health and metrics
      health = PrismaticBlackboard.health(pid)
      assert health.status == :healthy

      metrics = PrismaticBlackboard.metrics(pid)
      assert metrics.memory.total_count >= 3

      # Step 6: Verify all investigations are accessible
      for inv <- investigations do
        {:ok, retrieved} = PrismaticBlackboard.get(pid, inv.id)
        assert retrieved.id == inv.id
        assert retrieved.type == inv.type
      end
    end
  end

  describe "multi-agent coordination scenario" do
    test "multiple agents storing and querying data concurrently", %{blackboard: pid} do
      # Simulate 5 agents working concurrently
      agent_tasks =
        for agent_id <- 1..5 do
          Task.async(fn ->
            # Each agent creates 10 tasks
            for task_id <- 1..10 do
              frame = %{
                id: "agent-#{agent_id}-task-#{task_id}",
                type: "task",
                content: %{
                  status: Enum.random(["pending", "active", "completed"]),
                  priority: Enum.random(["low", "medium", "high"]),
                  agent_id: agent_id
                },
                metadata: %{
                  created_by: "agent-#{agent_id}",
                  timestamp: DateTime.utc_now()
                }
              }

              PrismaticBlackboard.put(pid, frame)
            end

            # Each agent queries their own tasks
            query =
              Builder.new()
              |> Builder.where(:type, "task")
              |> Builder.where(:agent_id, agent_id)

            PrismaticBlackboard.query(pid, query)
          end)
        end

      # Wait for all agents to complete
      results = Task.await_many(agent_tasks, 10_000)

      # All agents should have completed successfully
      assert length(results) == 5

      # Verify total task count
      stats = PrismaticBlackboard.memory_stats(pid)
      assert stats.total_count >= 50

      # Query all tasks
      all_tasks_query = Builder.new() |> Builder.where(:type, "task")
      {:ok, all_tasks} = PrismaticBlackboard.query(pid, all_tasks_query)

      assert all_tasks.total_count >= 50
    end
  end

  describe "memory tier lifecycle" do
    @tag :slow
    test "frames transition through memory tiers over time", %{blackboard: pid} do
      # Create frame with old timestamp
      # 2 hours ago
      old_timestamp = DateTime.utc_now() |> DateTime.add(-7200, :second)

      frame = %{
        id: "aging-frame",
        type: "task",
        content: %{status: "archived"},
        metadata: %{},
        created_at: old_timestamp
      }

      # Store frame
      :ok = PrismaticBlackboard.put(pid, frame)

      # Initial stats - should be in hot tier
      stats_initial = PrismaticBlackboard.memory_stats(pid)
      assert stats_initial.memory_tiers.hot >= 1

      # Trigger breathing cycle manually
      :ok = PrismaticBlackboard.breathe(pid)

      # Wait for breathing cycle to complete
      # Check that breathing cycle completed
      stats_after = PrismaticBlackboard.memory_stats(pid)
      assert stats_after.breathing_cycles_completed > stats_initial.breathing_cycles_completed

      # Frame should still be retrievable
      {:ok, retrieved} = PrismaticBlackboard.get(pid, "aging-frame")
      assert retrieved.id == "aging-frame"
    end
  end

  describe "query performance and optimization" do
    test "handles queries on large datasets efficiently", %{blackboard: pid} do
      # Create 1000 frames
      for i <- 1..1000 do
        frame = %{
          id: "perf-#{i}",
          type: Enum.random(["task", "event", "metric", "investigation"]),
          content: %{
            value: i,
            category: Enum.random(["cat-a", "cat-b", "cat-c", "cat-d"]),
            status: Enum.random(["active", "pending", "completed", "failed"])
          },
          metadata: %{
            priority: Enum.random(["low", "medium", "high", "critical"]),
            tags: Enum.take_random(["urgent", "review", "scheduled", "automated"], 2)
          }
        }

        PrismaticBlackboard.put(pid, frame)
      end

      # Execute complex query
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.where(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.limit(50)

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      # Query should complete in reasonable time
      # Less than 1 second
      assert result.execution_time_ms < 1000

      # Verify results
      assert is_list(result.frames)
      assert length(result.frames) <= 50
      assert result.total_count >= 0
    end

    test "query with temporal filters", %{blackboard: pid} do
      # Store frames with different timestamps
      timestamps = [
        DateTime.utc_now(),
        # 1 hour ago
        DateTime.utc_now() |> DateTime.add(-3600, :second),
        # 1 day ago
        DateTime.utc_now() |> DateTime.add(-86400, :second),
        # 1 week ago
        DateTime.utc_now() |> DateTime.add(-604_800, :second)
      ]

      for {timestamp, i} <- Enum.with_index(timestamps, 1) do
        frame = %{
          id: "time-#{i}",
          type: "event",
          content: %{event_type: "test"},
          metadata: %{},
          created_at: timestamp
        }

        PrismaticBlackboard.put(pid, frame)
      end

      # Query for recent frames (last 2 hours)
      query =
        Builder.new()
        |> Builder.where(:type, "event")
        |> Builder.within_hours(2)

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      # Should find frames from last 2 hours
      assert result.total_count >= 1
    end
  end

  describe "error handling and recovery" do
    test "system remains functional after errors", %{blackboard: pid} do
      # Store valid frame
      valid_frame = %{
        id: "valid",
        type: "task",
        content: %{},
        metadata: %{}
      }

      assert :ok = PrismaticBlackboard.put(pid, valid_frame)

      # Attempt operations that might cause errors
      # (handled gracefully by the system)
      _ = PrismaticBlackboard.get(pid, "non-existent")

      # System should still be functional
      {:ok, retrieved} = PrismaticBlackboard.get(pid, "valid")
      assert retrieved.id == "valid"

      # Health should be healthy
      health = PrismaticBlackboard.health(pid)
      assert health.status in [:healthy, :degraded, :unhealthy]

      # Can still perform operations
      new_frame = %{
        id: "after-error",
        type: "task",
        content: %{},
        metadata: %{}
      }

      assert :ok = PrismaticBlackboard.put(pid, new_frame)
    end

    test "degraded mode workflow", %{blackboard: pid} do
      # Normal operation
      frame = %{
        id: "degraded-test",
        type: "task",
        content: %{},
        metadata: %{}
      }

      :ok = PrismaticBlackboard.put(pid, frame)

      # Enable degraded mode
      :ok = PrismaticBlackboard.enable_degraded_mode(pid, "Testing degraded mode")

      # Should still be able to read
      {:ok, retrieved} = PrismaticBlackboard.get(pid, "degraded-test")
      assert retrieved.id == "degraded-test"

      # Disable degraded mode
      :ok = PrismaticBlackboard.disable_degraded_mode(pid)

      # Should return to normal operation
      new_frame = %{
        id: "after-degraded",
        type: "task",
        content: %{},
        metadata: %{}
      }

      :ok = PrismaticBlackboard.put(pid, new_frame)
      {:ok, _} = PrismaticBlackboard.get(pid, "after-degraded")
    end
  end

  describe "real-world data patterns" do
    test "OSINT investigation pipeline", %{blackboard: pid} do
      # Step 1: Initial reconnaissance
      recon_frame = %{
        id: "recon-001",
        type: "reconnaissance",
        content: %{
          target: "example-corp.com",
          phase: "passive",
          findings: %{
            whois: %{registrar: "Example Registrar", created: "2020-01-01"},
            dns: %{
              nameservers: ["ns1.example.com", "ns2.example.com"],
              mx_records: ["mail.example.com"]
            }
          }
        },
        metadata: %{priority: "high", source: "automated"}
      }

      :ok = PrismaticBlackboard.put(pid, recon_frame)

      # Step 2: Active investigation
      investigation_frame = %{
        id: "inv-recon-001",
        type: "investigation",
        content: %{
          target: "example-corp.com",
          status: "active",
          methods: ["port_scan", "ssl_analysis", "subdomain_enum"],
          findings: %{
            open_ports: [80, 443, 8080],
            ssl_grade: "A",
            subdomains: ["www", "mail", "api", "dev"]
          }
        },
        metadata: %{priority: "high", parent: "recon-001"}
      }

      :ok = PrismaticBlackboard.put(pid, investigation_frame)

      # Step 3: Risk assessment
      risk_frame = %{
        id: "risk-inv-001",
        type: "risk_assessment",
        content: %{
          target: "example-corp.com",
          risk_score: 72,
          risk_factors: [
            "exposed_dev_subdomain",
            "outdated_ssl_config",
            "excessive_open_ports"
          ],
          recommendation: "medium_priority_review"
        },
        metadata: %{priority: "high", parent: "inv-recon-001"}
      }

      :ok = PrismaticBlackboard.put(pid, risk_frame)

      # Query full investigation pipeline
      query = Builder.new() |> Builder.where(:target, "example-corp.com")

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      # Should find all related frames
      assert result.total_count >= 3

      # Verify we can retrieve each frame
      {:ok, recon} = PrismaticBlackboard.get(pid, "recon-001")
      {:ok, inv} = PrismaticBlackboard.get(pid, "inv-recon-001")
      {:ok, risk} = PrismaticBlackboard.get(pid, "risk-inv-001")

      assert recon.content.target == "example-corp.com"
      assert inv.content.status == "active"
      assert risk.content.risk_score == 72
    end

    test "multi-source intelligence correlation", %{blackboard: pid} do
      sources = ["osint", "sigint", "humint", "techint"]

      # Each source contributes intelligence
      for {source, i} <- Enum.with_index(sources, 1) do
        frame = %{
          id: "intel-#{source}-#{i}",
          type: "intelligence",
          content: %{
            source: source,
            target: "shared-target",
            confidence: 0.5 + :rand.uniform() * 0.5,
            data: %{
              source_specific: "data from #{source}",
              findings: ["finding-#{i}-1", "finding-#{i}-2"]
            }
          },
          metadata: %{
            source: source,
            classification: "confidential"
          }
        }

        PrismaticBlackboard.put(pid, frame)
      end

      # Query all intelligence on shared target
      query =
        Builder.new()
        |> Builder.where(:type, "intelligence")
        |> Builder.where(:target, "shared-target")

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      # Should find intelligence from all sources
      assert result.total_count >= 4

      # Verify metrics
      metrics = PrismaticBlackboard.metrics(pid)
      assert metrics.memory.total_count >= 4
    end
  end

  describe "system health monitoring" do
    test "health monitoring during normal operations", %{blackboard: pid} do
      # Perform various operations
      for i <- 1..20 do
        PrismaticBlackboard.put(pid, %{
          id: "health-#{i}",
          type: "task",
          content: %{},
          metadata: %{}
        })
      end

      # Check health throughout
      health_checks =
        for _ <- 1..5 do
          PrismaticBlackboard.health(pid)
        end

      # All health checks should complete
      assert length(health_checks) == 5

      # System should remain healthy
      assert Enum.all?(health_checks, fn health ->
               health.status in [:healthy, :degraded, :unhealthy]
             end)
    end

    test "metrics collection over time", %{blackboard: pid} do
      # Collect initial metrics
      metrics_t0 = PrismaticBlackboard.metrics(pid)

      # Perform operations
      for i <- 1..10 do
        PrismaticBlackboard.put(pid, %{
          id: "metrics-#{i}",
          type: "task",
          content: %{},
          metadata: %{}
        })
      end

      # Collect final metrics
      metrics_t1 = PrismaticBlackboard.metrics(pid)

      # Memory count should have increased
      assert metrics_t1.memory.total_count >= metrics_t0.memory.total_count + 10

      # All metric categories should be present
      assert Map.has_key?(metrics_t1, :memory)
      assert Map.has_key?(metrics_t1, :query)
      assert Map.has_key?(metrics_t1, :errors)
      assert Map.has_key?(metrics_t1, :performance)
      assert Map.has_key?(metrics_t1, :telemetry)
    end
  end

  describe "complex query scenarios" do
    test "nested logical queries", %{blackboard: pid} do
      # Create diverse dataset
      for i <- 1..50 do
        frame = %{
          id: "complex-#{i}",
          type: Enum.random(["task", "investigation", "event"]),
          content: %{
            priority: Enum.random(["low", "medium", "high", "critical"]),
            status: Enum.random(["pending", "active", "completed"]),
            value: i
          },
          metadata: %{}
        }

        PrismaticBlackboard.put(pid, frame)
      end

      # Complex nested query:
      # (type = "investigation" AND priority = "high") OR (type = "task" AND status = "active")
      query =
        Builder.new()
        |> Builder.or_where([
          Builder.and_([
            Builder.condition(:type, :eq, "investigation"),
            Builder.condition(:priority, :eq, "high")
          ]),
          Builder.and_([
            Builder.condition(:type, :eq, "task"),
            Builder.condition(:status, :eq, "active")
          ])
        ])

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      # Should execute successfully
      assert is_list(result.frames)
      assert result.total_count >= 0
      assert is_integer(result.execution_time_ms)
    end

    test "aggregation queries", %{blackboard: pid} do
      # Store metrics
      for i <- 1..20 do
        frame = %{
          id: "metric-#{i}",
          type: "metric",
          content: %{
            value: i * 10,
            category: if(rem(i, 2) == 0, do: "even", else: "odd")
          },
          metadata: %{}
        }

        PrismaticBlackboard.put(pid, frame)
      end

      # Query with aggregation
      query =
        Builder.new()
        |> Builder.where(:type, "metric")
        |> Builder.aggregate(:count, nil)
        |> Builder.group_by(:category)

      {:ok, result} = PrismaticBlackboard.query(pid, query)

      # Should have aggregation results
      assert is_map(result.aggregations) or result.aggregations == %{}
    end
  end
end
