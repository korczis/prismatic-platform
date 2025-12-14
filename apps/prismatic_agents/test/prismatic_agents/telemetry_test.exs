defmodule PrismaticAgents.TelemetryTest do
  use ExUnit.Case, async: false

  alias PrismaticAgents.Telemetry
  alias PrismaticAgents.Telemetry.MetricsCollector

  setup do
    # Start MetricsCollector for enhanced metrics tests
    start_supervised!(MetricsCollector)
    :ok
  end

  describe "agent_started/1" do
    test "emits telemetry event" do
      # Attach a test handler
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-agent-started-#{inspect(ref)}",
        [:prismatic_agents, :agent, :started],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-agent-started-#{inspect(ref)}")
      end)

      assert :ok = Telemetry.agent_started("test_agent")

      assert_receive {:event, measurements, metadata}
      assert measurements.count == 1
      assert metadata.agent_id == "test_agent"
    end

    test "normalizes atom agent_id to string" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-agent-started-atom-#{inspect(ref)}",
        [:prismatic_agents, :agent, :started],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:metadata, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-agent-started-atom-#{inspect(ref)}")
      end)

      :ok = Telemetry.agent_started(:atom_agent)

      assert_receive {:metadata, metadata}
      assert metadata.agent_id == "atom_agent"
    end
  end

  describe "agent_stopped/2" do
    test "emits telemetry event with reason" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-agent-stopped-#{inspect(ref)}",
        [:prismatic_agents, :agent, :stopped],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:metadata, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-agent-stopped-#{inspect(ref)}")
      end)

      :ok = Telemetry.agent_stopped("test_agent", :shutdown)

      assert_receive {:metadata, metadata}
      assert metadata.agent_id == "test_agent"
      assert metadata.reason == :shutdown
    end
  end

  describe "task_completed/3" do
    test "emits telemetry event with duration and status" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-task-completed-#{inspect(ref)}",
        [:prismatic_agents, :task, :completed],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-task-completed-#{inspect(ref)}")
      end)

      :ok = Telemetry.task_completed("test_agent", 1500, :success)

      assert_receive {:event, measurements, metadata}
      assert measurements.duration == 1500
      assert metadata.status == :success
    end
  end

  describe "span/3" do
    test "records start and stop events" do
      ref = make_ref()
      test_pid = self()
      events = []

      :telemetry.attach_many(
        "test-span-#{inspect(ref)}",
        [
          [:test, :span, :start],
          [:test, :span, :stop]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-span-#{inspect(ref)}")
      end)

      result = Telemetry.span([:test, :span], %{agent_id: "span_test"}, fn ->
        Process.sleep(10)
        {:ok, "result"}
      end)

      assert result == {:ok, "result"}

      assert_receive {:event, [:test, :span, :start], _start_measurements, %{agent_id: "span_test"}}
      assert_receive {:event, [:test, :span, :stop], stop_measurements, %{agent_id: "span_test"}}

      assert stop_measurements.duration > 0
    end

    test "records exception events on error" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-span-exception-#{inspect(ref)}",
        [:test, :exception, :exception],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:exception, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-span-exception-#{inspect(ref)}")
      end)

      assert_raise RuntimeError, fn ->
        Telemetry.span([:test, :exception], %{agent_id: "exception_test"}, fn ->
          raise "test error"
        end)
      end

      assert_receive {:exception, measurements, metadata}
      assert measurements.duration > 0
      assert metadata.kind == :error
    end
  end

  describe "get_resource_usage/0" do
    test "returns resource usage map" do
      {:ok, usage} = Telemetry.get_resource_usage()

      assert is_map(usage)
      assert is_float(usage.memory_mb)
      assert usage.memory_mb > 0
      assert is_integer(usage.process_count)
      assert usage.process_count > 0
    end
  end

  describe "get_percentiles/1" do
    test "returns error when no data" do
      result = Telemetry.get_percentiles("nonexistent_agent")
      assert result == {:error, :not_found}
    end

    test "returns percentiles after recording data" do
      agent_id = "percentile_test_agent"

      # Record some task executions
      for duration <- [100, 200, 300, 400, 500] do
        GenServer.cast(MetricsCollector, {:record, %{
          event: :task_executed,
          agent_id: agent_id,
          duration_ms: duration,
          status: :success,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }})
      end

      Process.sleep(20)

      {:ok, percentiles} = Telemetry.get_percentiles(agent_id)

      assert is_map(percentiles)
      assert is_float(percentiles.p50)
      assert is_float(percentiles.p95)
      assert is_float(percentiles.p99)
    end
  end

  describe "get_global_percentiles/0" do
    test "returns percentiles aggregated across all agents" do
      {:ok, percentiles} = Telemetry.get_global_percentiles()

      assert is_map(percentiles)
      assert Map.has_key?(percentiles, :p50)
      assert Map.has_key?(percentiles, :p95)
      assert Map.has_key?(percentiles, :p99)
    end
  end

  describe "dashboard_summary/0" do
    test "returns comprehensive summary" do
      {:ok, summary} = Telemetry.dashboard_summary()

      assert is_map(summary)
      assert is_map(summary.system)
      assert is_list(summary.top_agents)
      assert is_map(summary.resource_usage)
      assert is_map(summary.percentiles)
    end
  end

  describe "list_agent_metrics/1" do
    test "returns list of agent metrics" do
      {:ok, agents} = Telemetry.list_agent_metrics()
      assert is_list(agents)
    end

    test "respects limit option" do
      # Record data for multiple agents
      for n <- 1..10 do
        GenServer.cast(MetricsCollector, {:record, %{
          event: :task_executed,
          agent_id: "list_agent_#{n}",
          duration_ms: 100,
          status: :success,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }})
      end

      Process.sleep(20)

      {:ok, agents} = Telemetry.list_agent_metrics(limit: 5)
      assert length(agents) <= 5
    end
  end

  describe "get_enhanced_metrics/1" do
    test "returns enhanced metrics with percentiles" do
      agent_id = "enhanced_test_agent"

      # Record some executions
      for duration <- [100, 200, 300] do
        GenServer.cast(MetricsCollector, {:record, %{
          event: :task_executed,
          agent_id: agent_id,
          duration_ms: duration,
          status: :success,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }})
      end

      Process.sleep(20)

      {:ok, metrics} = Telemetry.get_enhanced_metrics(agent_id)

      assert metrics.agent_id == agent_id
      assert metrics.execution_count == 3
      assert is_map(metrics.percentiles) or is_nil(metrics.percentiles)
    end
  end
end
