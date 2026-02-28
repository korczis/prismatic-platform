defmodule PVM.RuntimeRegistryTest do
  @moduledoc """
  Test suite for PVM.RuntimeRegistry.

  Verifies process registry functionality including:
  - Process registration and lookup
  - Metadata storage and retrieval
  - Concurrent access patterns
  - Health monitoring
  - ETS table management
  - Telemetry emission

  Uses isolated registry instances to prevent test interference.
  """

  use ExUnit.Case, async: true

  alias PVM.RuntimeRegistry

  require Logger

  describe "registry lifecycle" do
    test "starts and stops successfully" do
      registry_name = :"test_registry_#{System.unique_integer()}"

      assert {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)
      assert Process.alive?(registry_pid)

      # Verify health
      health = RuntimeRegistry.health_check()
      assert health.status == :healthy

      # Stop
      GenServer.stop(registry_pid)
      refute Process.alive?(registry_pid)
    end

    test "creates ETS table during initialization" do
      registry_name = :"test_registry_#{System.unique_integer()}"
      {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)

      # Verify ETS table exists and is accessible
      health = RuntimeRegistry.health_check()
      assert health.ets_size >= 0

      GenServer.stop(registry_pid)
    end

    test "emits telemetry events on startup" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-registry-start",
        [:pvm, :runtime_registry, :start],
        fn name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, ref, name, measurements, metadata})
        end,
        nil
      )

      registry_name = :"test_registry_#{System.unique_integer()}"
      {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)

      assert_receive {:telemetry, ^ref, [:pvm, :runtime_registry, :start], _measurements, _metadata}, 1000

      :telemetry.detach("test-registry-start")
      GenServer.stop(registry_pid)
    end
  end

  describe "process registration" do
    setup do
      registry_name = :"test_registry_#{System.unique_integer()}"
      {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)

      on_exit(fn -> GenServer.stop(registry_pid) end)

      {:ok, registry_pid: registry_pid}
    end

    test "registers process successfully" do
      execution_id = "exec-#{System.unique_integer()}"

      assert :ok = RuntimeRegistry.register(execution_id, %{test: true})

      # Verify lookup
      assert {:ok, pid} = RuntimeRegistry.lookup(execution_id)
      assert pid == self()

      # Verify count
      assert RuntimeRegistry.count() == 1
    end

    test "registers with metadata" do
      execution_id = "exec-#{System.unique_integer()}"
      metadata = %{
        program_id: "test-program",
        started_at: DateTime.utc_now(),
        priority: :high
      }

      assert :ok = RuntimeRegistry.register(execution_id, metadata)

      # Verify metadata retrieval
      assert {:ok, retrieved_metadata} = RuntimeRegistry.get_metadata(execution_id)
      assert retrieved_metadata.program_id == "test-program"
      assert retrieved_metadata.priority == :high
    end

    test "prevents duplicate registration" do
      execution_id = "exec-#{System.unique_integer()}"

      assert :ok = RuntimeRegistry.register(execution_id)
      assert {:error, {:already_registered, _pid}} = RuntimeRegistry.register(execution_id)
    end

    test "emits telemetry on registration" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-register",
        [:pvm, :runtime_registry, :register],
        fn name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, ref, name, measurements, metadata})
        end,
        nil
      )

      execution_id = "exec-#{System.unique_integer()}"
      assert :ok = RuntimeRegistry.register(execution_id, %{test: true})

      assert_receive {:telemetry, ^ref, [:pvm, :runtime_registry, :register], %{count: 1}, metadata}, 1000
      assert metadata.execution_id == execution_id

      :telemetry.detach("test-register")
    end
  end

  describe "process lookup" do
    setup do
      registry_name = :"test_registry_#{System.unique_integer()}"
      {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)

      on_exit(fn -> GenServer.stop(registry_pid) end)

      {:ok, registry_pid: registry_pid}
    end

    test "finds registered processes" do
      execution_id = "exec-#{System.unique_integer()}"
      RuntimeRegistry.register(execution_id)

      assert {:ok, pid} = RuntimeRegistry.lookup(execution_id)
      assert pid == self()
    end

    test "returns error for nonexistent processes" do
      assert {:error, :not_found} = RuntimeRegistry.lookup("nonexistent")
    end

    test "emits telemetry on lookup" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-lookup",
        [:pvm, :runtime_registry, :lookup],
        fn name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, ref, name, measurements, metadata})
        end,
        nil
      )

      execution_id = "exec-#{System.unique_integer()}"
      RuntimeRegistry.lookup(execution_id)

      assert_receive {:telemetry, ^ref, [:pvm, :runtime_registry, :lookup], %{count: 1}, metadata}, 1000
      assert metadata.execution_id == execution_id

      :telemetry.detach("test-lookup")
    end
  end

  describe "process unregistration" do
    setup do
      registry_name = :"test_registry_#{System.unique_integer()}"
      {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)

      on_exit(fn -> GenServer.stop(registry_pid) end)

      {:ok, registry_pid: registry_pid}
    end

    test "unregisters process successfully" do
      execution_id = "exec-#{System.unique_integer()}"

      RuntimeRegistry.register(execution_id)
      assert RuntimeRegistry.count() == 1

      assert :ok = RuntimeRegistry.unregister(execution_id)
      assert RuntimeRegistry.count() == 0
      assert {:error, :not_found} = RuntimeRegistry.lookup(execution_id)
    end

    test "removes metadata on unregistration" do
      execution_id = "exec-#{System.unique_integer()}"

      RuntimeRegistry.register(execution_id, %{test: true})
      assert {:ok, _metadata} = RuntimeRegistry.get_metadata(execution_id)

      RuntimeRegistry.unregister(execution_id)
      assert {:error, :not_found} = RuntimeRegistry.get_metadata(execution_id)
    end

    test "emits telemetry on unregistration" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-unregister",
        [:pvm, :runtime_registry, :unregister],
        fn name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, ref, name, measurements, metadata})
        end,
        nil
      )

      execution_id = "exec-#{System.unique_integer()}"
      RuntimeRegistry.register(execution_id)
      RuntimeRegistry.unregister(execution_id)

      assert_receive {:telemetry, ^ref, [:pvm, :runtime_registry, :unregister], %{count: 1}, metadata}, 1000
      assert metadata.execution_id == execution_id

      :telemetry.detach("test-unregister")
    end
  end

  describe "metadata management" do
    setup do
      registry_name = :"test_registry_#{System.unique_integer()}"
      {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)

      on_exit(fn -> GenServer.stop(registry_pid) end)

      {:ok, registry_pid: registry_pid}
    end

    test "stores and retrieves complex metadata" do
      execution_id = "exec-#{System.unique_integer()}"
      metadata = %{
        program_id: "complex-investigation",
        started_at: DateTime.utc_now(),
        configuration: %{
          timeout: 30_000,
          retry_count: 3,
          parallel_limit: 5
        },
        tags: ["osint", "email", "investigation"],
        priority: :high
      }

      RuntimeRegistry.register(execution_id, metadata)

      {:ok, retrieved} = RuntimeRegistry.get_metadata(execution_id)
      assert retrieved.program_id == "complex-investigation"
      assert retrieved.priority == :high
      assert retrieved.tags == ["osint", "email", "investigation"]
      assert retrieved.configuration.timeout == 30_000
    end

    test "handles empty metadata" do
      execution_id = "exec-#{System.unique_integer()}"

      RuntimeRegistry.register(execution_id, %{})

      {:ok, metadata} = RuntimeRegistry.get_metadata(execution_id)
      assert metadata == %{}
    end

    test "returns error for metadata of nonexistent process" do
      assert {:error, :not_found} = RuntimeRegistry.get_metadata("nonexistent")
    end
  end

  describe "execution listing" do
    setup do
      registry_name = :"test_registry_#{System.unique_integer()}"
      {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)

      on_exit(fn -> GenServer.stop(registry_pid) end)

      {:ok, registry_pid: registry_pid}
    end

    test "lists all registered executions" do
      exec1 = "exec-#{System.unique_integer()}"
      exec2 = "exec-#{System.unique_integer()}"

      RuntimeRegistry.register(exec1, %{type: "type1"})
      RuntimeRegistry.register(exec2, %{type: "type2"})

      executions = RuntimeRegistry.list_executions()
      assert length(executions) == 2

      exec1_entry = Enum.find(executions, & &1.id == exec1)
      exec2_entry = Enum.find(executions, & &1.id == exec2)

      assert exec1_entry.pid == self()
      assert exec1_entry.metadata.type == "type1"

      assert exec2_entry.pid == self()
      assert exec2_entry.metadata.type == "type2"
    end

    test "returns empty list when no executions" do
      executions = RuntimeRegistry.list_executions()
      assert executions == []
    end

    test "counting works correctly" do
      assert RuntimeRegistry.count() == 0

      exec1 = "exec-#{System.unique_integer()}"
      exec2 = "exec-#{System.unique_integer()}"

      RuntimeRegistry.register(exec1)
      assert RuntimeRegistry.count() == 1

      RuntimeRegistry.register(exec2)
      assert RuntimeRegistry.count() == 2

      RuntimeRegistry.unregister(exec1)
      assert RuntimeRegistry.count() == 1
    end
  end

  describe "health monitoring" do
    setup do
      registry_name = :"test_registry_#{System.unique_integer()}"
      {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)

      on_exit(fn -> GenServer.stop(registry_pid) end)

      {:ok, registry_pid: registry_pid}
    end

    test "reports healthy status when operational" do
      health = RuntimeRegistry.health_check()

      assert health.status == :healthy
      assert is_pid(health.registry_pid)
      assert health.executions >= 0
      assert health.ets_size >= 0
    end

    test "tracks execution count in health status" do
      health_before = RuntimeRegistry.health_check()
      initial_count = health_before.executions

      exec_id = "exec-#{System.unique_integer()}"
      RuntimeRegistry.register(exec_id)

      health_after = RuntimeRegistry.health_check()
      assert health_after.executions == initial_count + 1
    end

    test "health check works with multiple registrations" do
      exec_ids = Enum.map(1..5, fn i -> "exec-#{System.unique_integer()}-#{i}" end)
      Enum.each(exec_ids, &RuntimeRegistry.register/1)

      health = RuntimeRegistry.health_check()
      assert health.status == :healthy
      assert health.executions == 5
    end
  end

  describe "concurrent access" do
    setup do
      registry_name = :"test_registry_#{System.unique_integer()}"
      {:ok, registry_pid} = RuntimeRegistry.start_link(name: registry_name)

      on_exit(fn -> GenServer.stop(registry_pid) end)

      {:ok, registry_pid: registry_pid}
    end

    test "handles concurrent registrations" do
      test_pid = self()

      # Spawn multiple processes that register concurrently
      tasks = Enum.map(1..10, fn i ->
        Task.async(fn ->
          Process.register(self(), :"test_process_#{i}")
          exec_id = "concurrent-exec-#{i}"
          result = RuntimeRegistry.register(exec_id, %{process_id: i})
          send(test_pid, {:registered, i, result})
          result
        end)
      end)

      # Wait for all registrations to complete
      results = Enum.map(tasks, &Task.await/1)

      # All should succeed
      assert Enum.all?(results, & &1 == :ok)

      # Verify count
      assert RuntimeRegistry.count() == 10

      # Verify all can be looked up
      Enum.each(1..10, fn i ->
        exec_id = "concurrent-exec-#{i}"
        assert {:ok, _pid} = RuntimeRegistry.lookup(exec_id)
      end)
    end

    test "handles concurrent lookups" do
      # Register some executions first
      Enum.each(1..5, fn i ->
        RuntimeRegistry.register("lookup-test-#{i}", %{index: i})
      end)

      # Spawn concurrent lookup tasks
      tasks = Enum.map(1..20, fn i ->
        Task.async(fn ->
          exec_id = "lookup-test-#{rem(i, 5) + 1}"
          RuntimeRegistry.lookup(exec_id)
        end)
      end)

      results = Enum.map(tasks, &Task.await/1)

      # All lookups should succeed
      assert Enum.all?(results, fn
        {:ok, _pid} -> true
        _ -> false
      end)
    end
  end
end
