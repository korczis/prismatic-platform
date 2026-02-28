defmodule PrismaticAgents.Telemetry.MetricsCollectorTest do
  use ExUnit.Case, async: false

  alias PrismaticAgents.Telemetry.MetricsCollector

  setup do
    # MetricsCollector is started by Application supervisor
    # Reset state for clean tests
    MetricsCollector.reset()
    :ok
  end

  describe "get_system_metrics/0" do
    test "returns system metrics with default values" do
      {:ok, metrics} = MetricsCollector.get_system_metrics()

      assert is_map(metrics)
      assert metrics.total_agents == 0
      assert metrics.total_executions == 0
      assert metrics.global_success_rate == 1.0
      assert metrics.uptime_seconds >= 0
      assert is_integer(metrics.process_count)
      assert is_float(metrics.memory_usage_mb)
    end

    test "includes all expected fields" do
      {:ok, metrics} = MetricsCollector.get_system_metrics()

      expected_fields = [
        :total_agents,
        :total_executions,
        :total_success,
        :total_failures,
        :global_success_rate,
        :avg_duration_ms,
        :agent_starts,
        :agent_stops,
        :heartbeats,
        :health_checks,
        :uptime_seconds,
        :started_at,
        :memory_usage_mb,
        :process_count
      ]

      for field <- expected_fields do
        assert Map.has_key?(metrics, field), "Missing field: #{field}"
      end
    end
  end

  describe "get_agent_metrics/1" do
    test "returns not_found for unknown agent" do
      assert {:error, :not_found} = MetricsCollector.get_agent_metrics("unknown_agent")
    end

    test "returns metrics after recording task execution" do
      # Record a successful task execution
      GenServer.cast(MetricsCollector, {:record, %{
        event: :task_executed,
        agent_id: "test_agent",
        task_type: "test",
        duration_ms: 100,
        status: :success,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      # Give the GenServer time to process
      Process.sleep(10)

      {:ok, metrics} = MetricsCollector.get_agent_metrics("test_agent")

      assert metrics.agent_id == "test_agent"
      assert metrics.execution_count == 1
      assert metrics.success_count == 1
      assert metrics.failure_count == 0
      assert metrics.success_rate == 1.0
      assert metrics.avg_duration_ms == 100.0
    end

    test "tracks failed executions" do
      GenServer.cast(MetricsCollector, {:record, %{
        event: :task_failed,
        agent_id: "failing_agent",
        task_type: "test",
        duration_ms: 50,
        status: :error,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      Process.sleep(10)

      {:ok, metrics} = MetricsCollector.get_agent_metrics("failing_agent")

      assert metrics.execution_count == 1
      assert metrics.success_count == 0
      assert metrics.failure_count == 1
      assert metrics.success_rate == 0.0
    end

    test "calculates correct success rate with mixed results" do
      agent_id = "mixed_agent"

      # Record 3 successes
      for _ <- 1..3 do
        GenServer.cast(MetricsCollector, {:record, %{
          event: :task_executed,
          agent_id: agent_id,
          duration_ms: 100,
          status: :success,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }})
      end

      # Record 1 failure
      GenServer.cast(MetricsCollector, {:record, %{
        event: :task_failed,
        agent_id: agent_id,
        duration_ms: 50,
        status: :error,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      Process.sleep(20)

      {:ok, metrics} = MetricsCollector.get_agent_metrics(agent_id)

      assert metrics.execution_count == 4
      assert metrics.success_count == 3
      assert metrics.failure_count == 1
      assert metrics.success_rate == 0.75
    end
  end

  describe "get_percentiles/1" do
    test "returns no_data for agent without executions" do
      GenServer.cast(MetricsCollector, {:record, %{
        event: :agent_started,
        agent_id: "no_tasks_agent",
        agent_type: "test",
        count: 1,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      Process.sleep(10)

      assert {:error, :not_found} = MetricsCollector.get_percentiles("no_tasks_agent")
    end

    test "calculates percentiles from execution durations" do
      agent_id = "percentile_agent"

      # Record multiple executions with varying durations
      durations = [100, 200, 300, 400, 500, 600, 700, 800, 900, 1000]

      for duration <- durations do
        GenServer.cast(MetricsCollector, {:record, %{
          event: :task_executed,
          agent_id: agent_id,
          duration_ms: duration,
          status: :success,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }})
      end

      Process.sleep(20)

      {:ok, percentiles} = MetricsCollector.get_percentiles(agent_id)

      assert is_float(percentiles.p50)
      assert is_float(percentiles.p95)
      assert is_float(percentiles.p99)
      assert percentiles.min == 100.0
      assert percentiles.max == 1000.0
      assert percentiles.p50 <= percentiles.p95
      assert percentiles.p95 <= percentiles.p99
    end
  end

  describe "get_global_percentiles/0" do
    test "returns zero percentiles when no data" do
      {:ok, percentiles} = MetricsCollector.get_global_percentiles()

      assert percentiles.p50 == 0.0
      assert percentiles.p95 == 0.0
      assert percentiles.p99 == 0.0
    end

    test "aggregates percentiles across all agents" do
      # Record executions for multiple agents
      for agent_num <- 1..3 do
        agent_id = "agent_#{agent_num}"

        for duration <- [100 * agent_num, 200 * agent_num, 300 * agent_num] do
          GenServer.cast(MetricsCollector, {:record, %{
            event: :task_executed,
            agent_id: agent_id,
            duration_ms: duration,
            status: :success,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }})
        end
      end

      Process.sleep(20)

      {:ok, percentiles} = MetricsCollector.get_global_percentiles()

      assert percentiles.min > 0
      assert percentiles.max > percentiles.min
    end
  end

  describe "get_resource_usage/0" do
    test "returns resource usage metrics" do
      {:ok, usage} = MetricsCollector.get_resource_usage()

      assert is_float(usage.memory_mb)
      assert usage.memory_mb > 0
      assert is_integer(usage.process_count)
      assert usage.process_count > 0
      assert is_integer(usage.atom_count)
      assert is_integer(usage.ets_tables)
      assert usage.ets_tables >= 0
    end

    test "includes all expected resource fields" do
      {:ok, usage} = MetricsCollector.get_resource_usage()

      expected_fields = [
        :memory_mb,
        :memory_processes_mb,
        :memory_binary_mb,
        :memory_ets_mb,
        :process_count,
        :process_limit,
        :atom_count,
        :atom_limit,
        :ets_tables,
        :port_count,
        :port_limit,
        :run_queue
      ]

      for field <- expected_fields do
        assert Map.has_key?(usage, field), "Missing field: #{field}"
      end
    end
  end

  describe "list_agent_metrics/1" do
    test "returns empty list when no agents" do
      {:ok, agents} = MetricsCollector.list_agent_metrics()
      assert agents == []
    end

    test "returns agents sorted by execution count" do
      # Record varying execution counts
      GenServer.cast(MetricsCollector, {:record, %{
        event: :task_executed,
        agent_id: "agent_low",
        duration_ms: 100,
        status: :success,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      for _ <- 1..5 do
        GenServer.cast(MetricsCollector, {:record, %{
          event: :task_executed,
          agent_id: "agent_high",
          duration_ms: 100,
          status: :success,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }})
      end

      Process.sleep(20)

      {:ok, agents} = MetricsCollector.list_agent_metrics()

      assert length(agents) == 2
      assert hd(agents).agent_id == "agent_high"
      assert hd(agents).execution_count == 5
    end

    test "respects limit option" do
      for n <- 1..10 do
        GenServer.cast(MetricsCollector, {:record, %{
          event: :task_executed,
          agent_id: "agent_#{n}",
          duration_ms: 100,
          status: :success,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }})
      end

      Process.sleep(20)

      {:ok, agents} = MetricsCollector.list_agent_metrics(limit: 5)
      assert length(agents) == 5
    end
  end

  describe "reset/0" do
    test "clears all metrics" do
      # Record some data
      GenServer.cast(MetricsCollector, {:record, %{
        event: :task_executed,
        agent_id: "reset_test_agent",
        duration_ms: 100,
        status: :success,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      Process.sleep(10)

      {:ok, before_metrics} = MetricsCollector.get_system_metrics()
      assert before_metrics.total_executions == 1

      # Reset
      :ok = MetricsCollector.reset()

      {:ok, after_metrics} = MetricsCollector.get_system_metrics()
      assert after_metrics.total_executions == 0
      assert after_metrics.total_agents == 0
    end
  end

  describe "dashboard_summary/0" do
    test "returns comprehensive summary" do
      {:ok, summary} = MetricsCollector.dashboard_summary()

      assert is_map(summary.system)
      assert is_list(summary.top_agents)
      assert is_map(summary.resource_usage)
      assert is_map(summary.percentiles)
      assert is_struct(summary.generated_at, DateTime)
    end
  end

  describe "event recording" do
    test "records agent_started events" do
      GenServer.cast(MetricsCollector, {:record, %{
        event: :agent_started,
        agent_id: "new_agent",
        agent_type: "test",
        count: 1,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      Process.sleep(10)

      {:ok, metrics} = MetricsCollector.get_system_metrics()
      assert metrics.agent_starts == 1
    end

    test "records agent_stopped events" do
      GenServer.cast(MetricsCollector, {:record, %{
        event: :agent_stopped,
        agent_id: "stopped_agent",
        reason: :normal,
        count: 1,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      Process.sleep(10)

      {:ok, metrics} = MetricsCollector.get_system_metrics()
      assert metrics.agent_stops == 1
    end

    test "records heartbeat events" do
      GenServer.cast(MetricsCollector, {:record, %{
        event: :heartbeat,
        agent_id: "heartbeat_agent",
        agent_status: :idle,
        count: 1,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      Process.sleep(10)

      {:ok, metrics} = MetricsCollector.get_system_metrics()
      assert metrics.heartbeats == 1
    end

    test "records health_check events" do
      GenServer.cast(MetricsCollector, {:record, %{
        event: :health_check,
        total_agents: 10,
        unhealthy_count: 1,
        stale_count: 0,
        healthy_count: 9,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }})

      Process.sleep(10)

      {:ok, metrics} = MetricsCollector.get_system_metrics()
      assert metrics.health_checks == 1
    end
  end
end
