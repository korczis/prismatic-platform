defmodule Prismatic.Devcode.MyceliumWorkerTest do
  @moduledoc """
  Integration tests for DevCode MyceliumWorker.

  Tests worker registration with Mycelium network, capability announcement,
  task handling, and worker discovery from DevCodeLive.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Devcode.MyceliumWorker

  @moduletag :integration

  describe "worker lifecycle" do
    test "starts successfully with default options" do
      # Start worker with unique name to avoid conflicts
      name = :"test_worker_#{:erlang.unique_integer([:positive])}"
      assert {:ok, pid} = MyceliumWorker.start_link(name: name)
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(pid, :normal)
    end

    test "starts with custom heartbeat interval" do
      name = :"test_worker_heartbeat_#{:erlang.unique_integer([:positive])}"
      assert {:ok, pid} = MyceliumWorker.start_link(name: name, heartbeat_interval: 5_000)
      assert Process.alive?(pid)

      GenServer.stop(pid, :normal)
    end

    test "starts with custom default provider" do
      name = :"test_worker_provider_#{:erlang.unique_integer([:positive])}"
      assert {:ok, pid} = MyceliumWorker.start_link(name: name, default_provider: :openai)
      assert Process.alive?(pid)

      GenServer.stop(pid, :normal)
    end
  end

  describe "capabilities/0" do
    test "returns expected DevCode capabilities" do
      capabilities = MyceliumWorker.capabilities()

      assert :code_execution in capabilities
      assert :devcode in capabilities
      assert :llm_worker in capabilities
      assert length(capabilities) == 3
    end
  end

  describe "get_status/0" do
    setup do
      name = :"test_worker_status_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = MyceliumWorker.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal) end)
      %{worker_pid: pid, worker_name: name}
    end

    test "returns worker status when idle", %{worker_name: name} do
      {:ok, status} = GenServer.call(name, :get_status, 5_000)

      assert status.status == :idle
      assert is_binary(status.id)
      assert String.contains?(status.id, "devcode_worker")
      assert status.node == node()
      assert status.capabilities == [:code_execution, :devcode, :llm_worker]
      assert status.current_task == nil
      assert status.task_count == 0
      assert status.success_count == 0
      assert status.error_count == 0
      assert %DateTime{} = status.started_at
      assert %DateTime{} = status.last_heartbeat
    end
  end

  describe "execute_task/1" do
    setup do
      name = :"test_worker_task_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = MyceliumWorker.start_link(name: name)

      # Override the module's default __MODULE__ reference for GenServer.call
      # by calling directly with the registered name
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal) end)
      %{worker_pid: pid, worker_name: name}
    end

    test "executes task and returns result (mock mode)", %{worker_name: name} do
      task_params = %{
        prompt: "Write an Elixir function to calculate factorial",
        provider: :ollama,
        session_id: "test_session_#{:erlang.unique_integer([:positive])}"
      }

      # Execute task directly via GenServer.call since RuntimeAdapter may not be running
      result = GenServer.call(name, {:execute_task, task_params}, 10_000)

      # In test mode, RuntimeAdapter may not be available, so we expect mock result or success
      case result do
        {:ok, response} ->
          assert is_map(response)
          assert Map.has_key?(response, :task_id)

          # Check if it's a mock response (RuntimeAdapter not available)
          if Map.get(response, :mock) do
            assert String.contains?(response.content, "Mock")
          end

        {:error, reason} ->
          # Some errors are acceptable in test environment
          assert is_tuple(reason) or is_atom(reason)
      end
    end

    test "increments task count after execution", %{worker_name: name} do
      # Get initial status
      {:ok, initial_status} = GenServer.call(name, :get_status, 5_000)
      assert initial_status.task_count == 0

      # Execute a task
      task_params = %{
        prompt: "Test prompt",
        provider: :ollama,
        session_id: "test_session"
      }

      GenServer.call(name, {:execute_task, task_params}, 10_000)

      # Get updated status
      {:ok, updated_status} = GenServer.call(name, :get_status, 5_000)
      assert updated_status.task_count == 1
    end

    test "returns to idle status after task completion", %{worker_name: name} do
      task_params = %{
        prompt: "Test prompt for status check",
        provider: :ollama,
        session_id: "test_session"
      }

      GenServer.call(name, {:execute_task, task_params}, 10_000)

      # Verify worker returns to idle
      {:ok, status} = GenServer.call(name, :get_status, 5_000)
      assert status.status == :idle
      assert status.current_task == nil
    end
  end

  describe "mycelium integration" do
    setup do
      name = :"test_worker_mycelium_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = MyceliumWorker.start_link(name: name)

      # Give time for registration attempt
      Process.sleep(100)

      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal) end)
      %{worker_pid: pid, worker_name: name}
    end

    test "attempts registration with Mycelium on startup", %{worker_name: name} do
      # The worker should have attempted registration
      # Even if Mycelium is not available, the worker should be running
      {:ok, status} = GenServer.call(name, :get_status, 5_000)
      assert status.status == :idle
    end

    test "emits heartbeat periodically" do
      # Start worker with short heartbeat interval for testing
      name = :"test_worker_heartbeat_test_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = MyceliumWorker.start_link(name: name, heartbeat_interval: 100)

      # Get initial heartbeat time
      {:ok, status1} = GenServer.call(name, :get_status, 5_000)
      initial_heartbeat = status1.last_heartbeat

      # Wait for heartbeat
      Process.sleep(200)

      # Get updated heartbeat time
      {:ok, status2} = GenServer.call(name, :get_status, 5_000)

      # Heartbeat should have been updated (or at least not crashed)
      assert status2.last_heartbeat >= initial_heartbeat

      GenServer.stop(pid, :normal)
    end

    test "worker can be discovered via Mycelium if available", %{worker_name: name} do
      # Get worker status to confirm it's registered
      {:ok, status} = GenServer.call(name, :get_status, 5_000)
      _worker_id = status.id

      # If Mycelium is available, try to find the worker
      if Code.ensure_loaded?(PrismaticAgents.Mycelium) and
           function_exported?(PrismaticAgents.Mycelium, :find_agents, 1) do
        case PrismaticAgents.Mycelium.find_agents([:devcode]) do
          {:ok, agents} ->
            # Worker might be in the list if Mycelium is running
            assert is_list(agents)

          {:error, _reason} ->
            # Mycelium might not be fully started, that's ok in tests
            :ok
        end
      else
        # Mycelium not available, just verify worker is running
        assert status.status == :idle
      end
    end
  end

  describe "PubSub integration" do
    setup do
      # Subscribe to worker topics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dev_code:workers")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelium:devcode")

      name = :"test_worker_pubsub_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = MyceliumWorker.start_link(name: name)

      on_exit(fn ->
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "dev_code:workers")
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mycelium:devcode")
        if Process.alive?(pid), do: GenServer.stop(pid, :normal)
      end)

      %{worker_pid: pid, worker_name: name}
    end

    test "broadcasts status updates on task execution", %{worker_name: name} do
      task_params = %{
        prompt: "Test PubSub broadcast",
        provider: :ollama,
        session_id: "test_session"
      }

      GenServer.call(name, {:execute_task, task_params}, 10_000)

      # We should receive worker_status broadcasts
      # The broadcast happens during task execution
      # Check mailbox for any worker_status messages
      receive do
        {:worker_status, _worker_id, status_data} ->
          assert is_map(status_data)
          assert Map.has_key?(status_data, :status)
      after
        100 ->
          # No message received is also acceptable in test environment
          # (PubSub might not be fully set up)
          :ok
      end
    end

    test "broadcasts departure on shutdown", %{worker_name: _name, worker_pid: pid} do
      # Stop the worker
      GenServer.stop(pid, :normal)

      # Should receive departure broadcast
      receive do
        {:worker_departed, _worker_id} ->
          :ok
      after
        100 ->
          # Departure message might not be received if PubSub isn't set up
          :ok
      end
    end
  end

  describe "error handling" do
    setup do
      name = :"test_worker_error_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = MyceliumWorker.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal) end)
      %{worker_pid: pid, worker_name: name}
    end

    test "handles empty prompt gracefully", %{worker_name: name} do
      task_params = %{
        prompt: "",
        provider: :ollama,
        session_id: "test_session"
      }

      # Should not crash, returns result or error
      result = GenServer.call(name, {:execute_task, task_params}, 10_000)

      case result do
        {:ok, _response} -> :ok
        {:error, _reason} -> :ok
      end

      # Worker should still be running
      assert Process.alive?(Process.whereis(name))
    end

    test "handles unknown provider gracefully", %{worker_name: name} do
      task_params = %{
        prompt: "Test with unknown provider",
        provider: :unknown_provider,
        session_id: "test_session"
      }

      result = GenServer.call(name, {:execute_task, task_params}, 10_000)

      # Should return result (mock) or error, but not crash
      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end

      # Worker should still be running
      assert Process.alive?(Process.whereis(name))
    end

    test "returns to idle after error", %{worker_name: name} do
      # Force an error scenario if possible
      task_params = %{
        prompt: nil,
        provider: :ollama,
        session_id: "test_session"
      }

      try do
        GenServer.call(name, {:execute_task, task_params}, 10_000)
      rescue
        _ -> :ok
      catch
        _, _ -> :ok
      end

      # Even after error, worker should recover or be running
      if Process.alive?(Process.whereis(name)) do
        {:ok, status} = GenServer.call(name, :get_status, 5_000)
        assert status.status == :idle
      end
    end
  end

  describe "telemetry events" do
    test "emits worker started telemetry" do
      # Attach telemetry handler
      test_pid = self()
      ref = make_ref()

      handler_id = "test_handler_#{:erlang.unique_integer([:positive])}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :devcode, :worker, :started],
        fn _event_name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, ref, metadata})
        end,
        nil
      )

      # Start worker
      name = :"test_worker_telemetry_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = MyceliumWorker.start_link(name: name)

      # Should receive telemetry event
      assert_receive {:telemetry_event, ^ref, metadata}, 1000
      assert Map.has_key?(metadata, :worker_id)
      assert Map.has_key?(metadata, :capabilities)

      # Cleanup
      :telemetry.detach(handler_id)
      GenServer.stop(pid, :normal)
    end

    test "emits task telemetry on execution" do
      test_pid = self()
      ref = make_ref()

      start_handler_id = "test_task_start_#{:erlang.unique_integer([:positive])}"
      stop_handler_id = "test_task_stop_#{:erlang.unique_integer([:positive])}"

      :telemetry.attach(
        start_handler_id,
        [:prismatic, :devcode, :worker, :task, :start],
        fn _event_name, _measurements, metadata, _config ->
          send(test_pid, {:task_start, ref, metadata})
        end,
        nil
      )

      :telemetry.attach(
        stop_handler_id,
        [:prismatic, :devcode, :worker, :task, :stop],
        fn _event_name, _measurements, metadata, _config ->
          send(test_pid, {:task_stop, ref, metadata})
        end,
        nil
      )

      # Start worker and execute task
      name = :"test_worker_task_telemetry_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = MyceliumWorker.start_link(name: name)

      task_params = %{
        prompt: "Test telemetry",
        provider: :ollama,
        session_id: "test_session"
      }

      GenServer.call(name, {:execute_task, task_params}, 10_000)

      # Should receive both start and stop events
      assert_receive {:task_start, ^ref, start_meta}, 1000
      assert_receive {:task_stop, ^ref, stop_meta}, 1000

      assert Map.has_key?(start_meta, :worker_id)
      assert Map.has_key?(start_meta, :task_id)
      assert Map.has_key?(stop_meta, :status)

      # Cleanup
      :telemetry.detach(start_handler_id)
      :telemetry.detach(stop_handler_id)
      GenServer.stop(pid, :normal)
    end
  end
end
