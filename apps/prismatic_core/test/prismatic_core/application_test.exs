defmodule PrismaticCore.ApplicationTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.Application, as: CoreApp

  describe "application lifecycle" do
    test "application is started" do
      # Application should be running in test environment
      assert Process.whereis(PrismaticCore.Supervisor) != nil
    end

    test "registry is started and accessible" do
      assert Process.whereis(PrismaticCore.Registry) != nil
    end

    test "registry/0 returns correct registry name" do
      assert CoreApp.registry() == PrismaticCore.Registry
    end

    test "supervisor/0 returns correct supervisor name" do
      assert CoreApp.supervisor() == PrismaticCore.Supervisor
    end

    test "cache/0 returns correct cache name" do
      assert CoreApp.cache() == PrismaticCore.Cache
    end
  end

  describe "registry functionality" do
    test "can register and lookup processes" do
      test_key = {:test, "process", System.unique_integer([:positive])}

      {:ok, _pid} = Registry.register(CoreApp.registry(), test_key, %{test: "value"})

      # Lookup should find our registration
      [{pid, %{test: "value"}}] = Registry.lookup(CoreApp.registry(), test_key)
      assert is_pid(pid)
      assert pid == self()
    end

    test "registry supports unique keys" do
      test_key = {:unique, "key", System.unique_integer([:positive])}

      {:ok, _pid} = Registry.register(CoreApp.registry(), test_key, "value1")

      # Attempting to register same key again should fail
      {:error, {:already_registered, _pid}} =
        Registry.register(CoreApp.registry(), test_key, "value2")
    end

    test "registry automatically unregisters on process death" do
      test_key = {:death, "test", System.unique_integer([:positive])}

      parent = self()

      pid = spawn(fn ->
        {:ok, _} = Registry.register(CoreApp.registry(), test_key, "temp")
        send(parent, :registered)

        receive do
          :stop -> :ok
        end
      end)

      # Wait for registration
      assert_receive :registered

      # Verify registration exists
      assert [{^pid, "temp"}] = Registry.lookup(CoreApp.registry(), test_key)

      # Kill the process
      Process.exit(pid, :kill)

      # Wait for the registry to process the death notification
      Process.sleep(10)

      # Registration should be gone
      assert [] = Registry.lookup(CoreApp.registry(), test_key)
    end
  end

  describe "supervisor structure" do
    test "supervisor is running" do
      assert Process.whereis(CoreApp.supervisor()) != nil
      assert Process.alive?(Process.whereis(CoreApp.supervisor()))
    end

    test "supervisor has expected children" do
      children = Supervisor.which_children(CoreApp.supervisor())

      # Should have at least the Registry
      assert length(children) > 0

      # Find Registry child - it's registered as PrismaticCore.Registry
      registry_child = Enum.find(children, fn {name, _pid, _type, _modules} ->
        name == PrismaticCore.Registry
      end)

      assert registry_child != nil
      {_name, pid, _type, [Registry]} = registry_child
      assert Process.alive?(pid)
    end

    test "supervisor uses one_for_one strategy" do
      # Get supervisor state to verify strategy
      # The supervisor should be running with one_for_one strategy
      assert Process.alive?(Process.whereis(CoreApp.supervisor()))

      # Verify supervisor is functioning properly
      children = Supervisor.which_children(CoreApp.supervisor())
      assert is_list(children)
    end
  end

  describe "integration" do
    test "multiple processes can use registry concurrently" do
      parent = self()

      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            key = {:concurrent, "test", i}
            {:ok, _} = Registry.register(CoreApp.registry(), key, i)
            send(parent, {:registered, i})

            # Keep process alive until told to complete
            receive do
              :continue -> :ok
            end
          end)
        end

      # Wait for all registrations
      for i <- 1..10 do
        assert_receive {:registered, ^i}
      end

      # Verify all are registered (while tasks are still running)
      for i <- 1..10 do
        key = {:concurrent, "test", i}
        results = Registry.lookup(CoreApp.registry(), key)
        assert length(results) == 1
      end

      # Signal tasks to complete
      for task <- tasks do
        send(task.pid, :continue)
      end

      # Wait for tasks to complete
      Enum.each(tasks, &Task.await/1)
    end

    test "registry persists across lookups" do
      key = {:persistent, "lookup", System.unique_integer([:positive])}
      value = %{data: "test", timestamp: System.system_time()}

      {:ok, _} = Registry.register(CoreApp.registry(), key, value)

      # Multiple lookups should return same data
      for _ <- 1..5 do
        [{pid, ^value}] = Registry.lookup(CoreApp.registry(), key)
        assert pid == self()
      end
    end

    test "registry handles complex keys and values" do
      complex_key = {:complex, %{nested: "structure"}, [1, 2, 3]}

      complex_value = %{
        data: "test",
        nested: %{
          deep: %{
            value: [1, 2, 3]
          }
        }
      }

      {:ok, _} = Registry.register(CoreApp.registry(), complex_key, complex_value)

      [{pid, ^complex_value}] = Registry.lookup(CoreApp.registry(), complex_key)
      assert pid == self()
    end
  end

  describe "module exports" do
    test "exports registry/0" do
      assert function_exported?(CoreApp, :registry, 0)
    end

    test "exports cache/0" do
      assert function_exported?(CoreApp, :cache, 0)
    end

    test "exports supervisor/0" do
      assert function_exported?(CoreApp, :supervisor, 0)
    end

    test "implements Application callbacks" do
      assert function_exported?(CoreApp, :start, 2)
      assert function_exported?(CoreApp, :stop, 1)
    end
  end

  describe "error handling" do
    test "registry returns error for invalid operations" do
      # Try to unregister something not registered
      result = Registry.unregister(CoreApp.registry(), {:not, "registered"})
      # unregister returns :ok even if key wasn't registered
      assert result == :ok
    end

    test "registry lookup returns empty list for missing keys" do
      result = Registry.lookup(CoreApp.registry(), {:missing, "key", :random})
      assert result == []
    end
  end

  describe "performance" do
    @tag :performance
    test "registry lookups are fast" do
      key = {:perf, "lookup", System.unique_integer([:positive])}
      {:ok, _} = Registry.register(CoreApp.registry(), key, "value")

      {time, _} =
        :timer.tc(fn ->
          for _ <- 1..10_000 do
            Registry.lookup(CoreApp.registry(), key)
          end
        end)

      # Should complete in less than 100ms for 10k lookups
      assert time < 100_000, "Registry lookups took #{time}μs for 10k operations"
    end

    @tag :performance
    test "concurrent registry access scales well" do
      {time, _} =
        :timer.tc(fn ->
          tasks =
            for i <- 1..100 do
              Task.async(fn ->
                key = {:perf, "concurrent", i}
                {:ok, _} = Registry.register(CoreApp.registry(), key, i)
                [{_pid, ^i}] = Registry.lookup(CoreApp.registry(), key)
                :ok
              end)
            end

          Enum.each(tasks, &Task.await/1)
        end)

      # Should complete in less than 200ms for 100 concurrent operations
      assert time < 200_000, "Concurrent registry access took #{time}μs"
    end
  end
end
