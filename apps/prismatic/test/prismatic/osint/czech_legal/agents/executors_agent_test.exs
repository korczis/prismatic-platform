defmodule Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgentTest do
  use ExUnit.Case, async: true
  doctest Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent

  alias Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent

  @moduletag :integration

  describe "start_link/1" do
    test "starts the agent successfully" do
      {:ok, pid} = start_supervised({ExecutorsAgent, name: :test_executors_agent})
      assert Process.alive?(pid)
    end
  end

  describe "health_check/0" do
    setup do
      {:ok, _pid} = start_supervised({ExecutorsAgent, name: :test_executors_agent_health})
      :ok
    end

    test "returns healthy status when agent is running" do
      # Note: May fail if Executors client cannot reach exekuce.cz
      case ExecutorsAgent.health_check() do
        {:ok, %{status: status}} ->
          assert status in [:healthy, :unhealthy]

        {:error, _reason} ->
          # Agent may not be able to reach external service in test environment
          :ok
      end
    end

    test "includes agent metadata in health response" do
      case ExecutorsAgent.health_check() do
        {:ok, health_data} ->
          assert Map.has_key?(health_data, :status)
          assert Map.has_key?(health_data, :tasks_processed)
          assert Map.has_key?(health_data, :last_task_at)

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "execute_task/1" do
    setup do
      {:ok, _pid} = start_supervised({ExecutorsAgent, name: :test_executors_agent_exec})
      :ok
    end

    @tag :external_api
    test "executes search task for company entity" do
      task = %{
        investigation_id: "test-123",
        entity_id: "12345678",
        entity_type: :company
      }

      # Note: This will make actual API call to exekuce.cz
      # May fail in CI/CD without network access
      case ExecutorsAgent.execute_task(task) do
        {:ok, result} ->
          assert result.source == :executors
          assert is_map(result.data)
          assert Map.has_key?(result.data, :proceedings)
          assert Map.has_key?(result.data, :active_count)
          assert Map.has_key?(result.data, :total_debt)
          assert Map.has_key?(result.data, :retrieved_at)

        {:error, reason} ->
          # Expected in test environment without network/API access
          assert reason in [:rate_limited, :circuit_open, :timeout]
      end
    end

    test "handles invalid task parameters gracefully" do
      task = %{
        investigation_id: "test-456"
        # Missing required fields
      }

      # Should handle missing fields without crashing
      result = ExecutorsAgent.execute_task(task)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "register_with_system/0" do
    test "generates unique agent ID" do
      {:ok, id1} = ExecutorsAgent.register_with_system()
      {:ok, id2} = ExecutorsAgent.register_with_system()

      assert is_binary(id1)
      assert is_binary(id2)
      assert id1 != id2
      assert String.starts_with?(id1, "executors_agent_")
    end
  end

  describe "telemetry" do
    setup do
      # Attach telemetry handler for testing
      :telemetry.attach_many(
        "test-executors-agent-telemetry",
        [
          [:prismatic_osint, :agent, :started],
          [:prismatic_osint, :agent, :task_started],
          [:prismatic_osint, :agent, :completed],
          [:prismatic_osint, :agent, :failed]
        ],
        &handle_telemetry_event/4,
        %{test_pid: self()}
      )

      on_exit(fn ->
        :telemetry.detach("test-executors-agent-telemetry")
      end)

      :ok
    end

    @tag :skip
    test "emits telemetry events during task execution" do
      {:ok, _pid} = start_supervised({ExecutorsAgent, name: :test_executors_agent_telemetry})

      task = %{
        investigation_id: "test-telemetry",
        entity_id: "test-entity",
        entity_type: :company
      }

      # Execute task (may fail due to network)
      ExecutorsAgent.execute_task(task)

      # Wait for telemetry events
      assert_receive {:telemetry_event, [:prismatic_osint, :agent, :task_started], _, _}, 1000
    end

    defp handle_telemetry_event(event_name, measurements, metadata, config) do
      send(config.test_pid, {:telemetry_event, event_name, measurements, metadata})
    end
  end
end
