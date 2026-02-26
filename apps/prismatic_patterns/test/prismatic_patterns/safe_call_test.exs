defmodule PrismaticPatterns.SafeCallTest do
  use ExUnit.Case, async: true

  alias PrismaticPatterns.SafeCall

  defmodule TestService do
    def quick_success, do: :ok
    def quick_success(arg), do: {:ok, arg}
    def quick_success(arg1, arg2), do: {:ok, {arg1, arg2}}
    def slow_success, do: (Process.sleep(100); :ok)
    def always_fails, do: raise("Service error")
    def timeout_test, do: (Process.sleep(10_000); :ok)
  end

  defmodule TestGenServer do
    use GenServer

    def start_link(opts \\ []) do
      GenServer.start_link(__MODULE__, :ok, opts)
    end

    def init(_), do: {:ok, %{}}

    def handle_call(:get_state, _from, state), do: {:reply, state, state}
    def handle_call(:slow_call, _from, state) do
      Process.sleep(100)
      {:reply, :slow_ok, state}
    end
    def handle_call(:timeout_call, _from, state) do
      Process.sleep(10_000)
      {:reply, :never_reached, state}
    end
  end

  describe "call_if_alive/4" do
    test "calls function when service is alive" do
      {:ok, pid} = start_supervised({TestService, []})
      Process.register(pid, TestService)

      assert {:ok, :ok} = SafeCall.call_if_alive(TestService, :quick_success, [])
    end

    test "calls function with arguments" do
      {:ok, pid} = start_supervised({TestService, []})
      Process.register(pid, TestService)

      assert {:ok, {:ok, :arg}} = SafeCall.call_if_alive(TestService, :quick_success, [:arg])
      assert {:ok, {:ok, {:a, :b}}} = SafeCall.call_if_alive(TestService, :quick_success, [:a, :b])
    end

    test "returns error when service not running" do
      assert {:error, :not_running} = SafeCall.call_if_alive(NonExistentService, :test, [])
    end

    test "handles timeout" do
      {:ok, pid} = start_supervised({TestService, []})
      Process.register(pid, TestService)

      assert {:error, :timeout} = SafeCall.call_if_alive(TestService, :timeout_test, [], 50)
    end

    test "handles function errors" do
      {:ok, pid} = start_supervised({TestService, []})
      Process.register(pid, TestService)

      assert {:error, %RuntimeError{}} = SafeCall.call_if_alive(TestService, :always_fails, [])
    end

    test "works with direct pid" do
      {:ok, pid} = start_supervised({TestService, []})

      assert {:ok, :ok} = SafeCall.call_if_alive(pid, :quick_success, [])
    end

    test "returns error when pid not alive" do
      pid = spawn(fn -> :ok end)
      Process.sleep(10)  # Ensure process dies

      assert {:error, :not_running} = SafeCall.call_if_alive(pid, :test, [])
    end
  end

  describe "call_genserver_if_alive/4" do
    test "calls GenServer when alive" do
      {:ok, pid} = start_supervised({TestGenServer, name: :test_genserver})

      assert {:ok, %{}} = SafeCall.call_genserver_if_alive(:test_genserver, :get_state)
    end

    test "returns error when GenServer not running" do
      assert {:error, :not_running} = SafeCall.call_genserver_if_alive(:missing_server, :get_state)
    end

    test "handles GenServer timeout" do
      {:ok, pid} = start_supervised({TestGenServer, name: :timeout_server})

      assert {:error, :timeout} = SafeCall.call_genserver_if_alive(:timeout_server, :timeout_call, [], 50)
    end
  end

  describe "call_multiple_if_alive/2" do
    test "calls multiple services concurrently" do
      {:ok, pid1} = start_supervised({TestService, []}, id: :service1)
      {:ok, pid2} = start_supervised({TestService, []}, id: :service2)
      Process.register(pid1, :service1)
      Process.register(pid2, :service2)

      calls = [
        {:service1, :quick_success, []},
        {:service2, :quick_success, [:arg]}
      ]

      results = SafeCall.call_multiple_if_alive(calls, 1000)

      assert Map.has_key?(results, :service1)
      assert Map.has_key?(results, :service2)
      assert {:ok, :ok} = Map.get(results, :service1)
      assert {:ok, {:ok, :arg}} = Map.get(results, :service2)
    end

    test "includes failures in results" do
      {:ok, pid} = start_supervised({TestService, []})
      Process.register(pid, TestService)

      calls = [
        {TestService, :quick_success, []},
        {:missing_service, :test, []},
        {TestService, :always_fails, []}
      ]

      results = SafeCall.call_multiple_if_alive(calls, 1000)

      assert {:ok, :ok} = Map.get(results, TestService)
      assert {:error, :not_running} = Map.get(results, :missing_service)
      # Note: always_fails will have an error result
    end
  end
end