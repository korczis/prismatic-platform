defmodule PrismaticTestUtils.Stabilizers do
  @moduledoc """
  Test stabilization utilities for the Prismatic Platform.

  Provides helpers to eliminate test flakiness, particularly around:
  - GenServer availability and readiness
  - Async test synchronization
  - Application startup/shutdown coordination
  - Resource cleanup and isolation

  Based on analysis of 7 test infrastructure fix commits, this module
  addresses the most common sources of test instability.

  ## Usage

      use PrismaticTestUtils.Stabilizers

      test "my async test" do
        await_genserver(MyApp.Server)
        # Test logic here - server is guaranteed ready
      end

      test "isolated app test" do
        with_isolated_application(:my_test_app, fn ->
          # Test with isolated app instance
        end)
      end

  """

  @default_timeout 5_000
  @default_retry_interval 50

  @doc """
  Waits for a GenServer to be registered and ready to handle requests.

  This addresses the common issue where tests fail because they try to
  interact with GenServers that haven't fully started yet.

  ## Examples

      # Wait for named GenServer
      await_genserver(MyApp.Server)

      # Wait with custom timeout
      await_genserver(MyApp.Server, 10_000)

      # Wait for GenServer via PID
      {:ok, pid} = GenServer.start_link(MyApp.Server, [])
      await_genserver(pid)

  """
  @spec await_genserver(GenServer.server(), non_neg_integer()) :: :ok | {:error, :timeout}
  def await_genserver(server, timeout \\ @default_timeout) do
    end_time = System.monotonic_time(:millisecond) + timeout

    wait_loop(server, end_time)
  end

  @doc """
  Waits for multiple GenServers to be ready simultaneously.

  ## Examples

      await_genservers([MyApp.Server1, MyApp.Server2, MyApp.Server3])

  """
  @spec await_genservers([GenServer.server()], non_neg_integer()) :: :ok | {:error, {:timeout, [GenServer.server()]}}
  def await_genservers(servers, timeout \\ @default_timeout) when is_list(servers) do
    end_time = System.monotonic_time(:millisecond) + timeout

    wait_for_all_servers(servers, end_time)
  end

  @doc """
  Executes a test function with an isolated application instance.

  Starts the application in isolation, runs the test, then cleans up.
  Prevents tests from interfering with each other.

  ## Examples

      with_isolated_application(:my_app, fn ->
        # Application started in isolation
        assert Process.whereis(MyApp.Supervisor) != nil
      end)
      # Application automatically stopped and cleaned up

  """
  @spec with_isolated_application(atom(), function()) :: any()
  def with_isolated_application(app_name, test_function) do
    # Store original application state
    original_state = Application.get_all_env(app_name)

    try do
      # Stop application if running
      Application.stop(app_name)

      # Start application in isolation
      {:ok, _started} = Application.ensure_all_started(app_name)

      # Wait for application to be fully started
      await_application_ready(app_name)

      # Execute test function
      test_function.()
    after
      # Cleanup: stop application and restore state
      Application.stop(app_name)

      # Restore original environment
      Application.delete_env(app_name, :all)
      Enum.each(original_state, fn {key, value} ->
        Application.put_env(app_name, key, value)
      end)
    end
  end

  @doc """
  Waits for application supervisors to be ready.

  Useful when starting applications that have complex supervision trees.
  """
  @spec await_application_ready(atom(), non_neg_integer()) :: :ok | {:error, :timeout}
  def await_application_ready(app_name, timeout \\ @default_timeout) do
    end_time = System.monotonic_time(:millisecond) + timeout

    wait_for_application(app_name, end_time)
  end

  @doc """
  Synchronizes async operations in tests.

  Waits for a condition to become true with configurable polling.

  ## Examples

      # Wait for a condition
      await_condition(fn ->
        GenServer.call(MyServer, :get_state) == :ready
      end)

      # Wait with custom timeout and interval
      await_condition(fn -> some_condition() end, 10_000, 100)

  """
  @spec await_condition(function(), non_neg_integer(), non_neg_integer()) :: :ok | {:error, :timeout}
  def await_condition(condition_function, timeout \\ @default_timeout, retry_interval \\ @default_retry_interval) do
    end_time = System.monotonic_time(:millisecond) + timeout

    condition_loop(condition_function, end_time, retry_interval)
  end

  @doc """
  Ensures clean test environment by cleaning up ETS tables, processes, etc.

  ## Examples

      test "my test" do
        cleanup_test_environment()
        # Test runs with clean slate
      end

  """
  @spec cleanup_test_environment() :: :ok
  def cleanup_test_environment do
    # Clean up test ETS tables (those starting with test_)
    :ets.all()
    |> Enum.filter(fn table ->
      case :ets.info(table, :name) do
        name when is_atom(name) ->
          name |> Atom.to_string() |> String.starts_with?("test_")
        _ ->
          false
      end
    end)
    |> Enum.each(fn table ->
      try do
        :ets.delete(table)
      rescue
        ArgumentError -> :ok  # Table already deleted
      end
    end)

    # Clean up test processes (those registered with test_ prefix)
    Process.registered()
    |> Enum.filter(fn name ->
      name |> Atom.to_string() |> String.starts_with?("test_")
    end)
    |> Enum.each(fn name ->
      case Process.whereis(name) do
        pid when is_pid(pid) ->
          Process.exit(pid, :kill)
        nil ->
          :ok
      end
    end)

    :ok
  end

  @doc """
  Creates a temporary application for testing purposes.

  Useful for testing components that require a full application context.
  """
  @spec with_test_application(keyword(), function()) :: any()
  def with_test_application(config, test_function) do
    app_name = Keyword.get(config, :name, :"test_app_#{:rand.uniform(999999)}")

    # Create minimal application definition
    app_def = %{
      id: app_name,
      start: {__MODULE__, :start_test_app, [config]},
      type: :temporary
    }

    try do
      # Start application
      {:ok, _pid} = Supervisor.start_child(PrismaticTestUtils.TestSupervisor, app_def)

      # Wait for readiness
      await_application_ready(app_name)

      # Execute test
      test_function.()
    after
      # Cleanup
      Supervisor.terminate_child(PrismaticTestUtils.TestSupervisor, app_name)
      Supervisor.delete_child(PrismaticTestUtils.TestSupervisor, app_name)
    end
  end

  @doc """
  Macro to simplify using stabilizers in test modules.
  """
  defmacro __using__(_opts) do
    quote do
      import PrismaticTestUtils.Stabilizers

      setup do
        # Cleanup before each test
        cleanup_test_environment()
        :ok
      end
    end
  end

  # Private helper functions

  @spec wait_loop(GenServer.server(), non_neg_integer()) :: :ok | {:error, :timeout}
  defp wait_loop(server, end_time) do
    if System.monotonic_time(:millisecond) > end_time do
      {:error, :timeout}
    else
      case server_ready?(server) do
        true -> :ok
        false ->
          Process.sleep(@default_retry_interval)
          wait_loop(server, end_time)
      end
    end
  end

  @spec wait_for_all_servers([GenServer.server()], non_neg_integer()) :: :ok | {:error, {:timeout, [GenServer.server()]}}
  defp wait_for_all_servers(servers, end_time) do
    if System.monotonic_time(:millisecond) > end_time do
      not_ready = Enum.reject(servers, &server_ready?/1)
      {:error, {:timeout, not_ready}}
    else
      case Enum.all?(servers, &server_ready?/1) do
        true -> :ok
        false ->
          Process.sleep(@default_retry_interval)
          wait_for_all_servers(servers, end_time)
      end
    end
  end

  @spec server_ready?(GenServer.server()) :: boolean()
  defp server_ready?(server) do
    case server do
      pid when is_pid(pid) ->
        Process.alive?(pid) and can_call_server?(pid)

      name when is_atom(name) ->
        case Process.whereis(name) do
          nil -> false
          pid -> server_ready?(pid)
        end

      {name, node} ->
        case :rpc.call(node, Process, :whereis, [name]) do
          pid when is_pid(pid) -> can_call_server?({pid, node})
          _ -> false
        end

      _ ->
        false
    end
  end

  @spec can_call_server?(GenServer.server()) :: boolean()
  defp can_call_server?(server) do
    try do
      # Try a non-invasive call to check if server is responding
      GenServer.call(server, :__test_ping__, 100)
      true
    catch
      # Server might not implement :__test_ping__, that's ok
      :exit, {:noproc, _} -> false
      :exit, {:timeout, _} -> false
      _, _ -> true  # Server exists and responded (even if with error)
    end
  end

  @spec wait_for_application(atom(), non_neg_integer()) :: :ok | {:error, :timeout}
  defp wait_for_application(app_name, end_time) do
    if System.monotonic_time(:millisecond) > end_time do
      {:error, :timeout}
    else
      case Application.started_applications() do
        apps when is_list(apps) ->
          app_started? = Enum.any?(apps, fn {name, _, _} -> name == app_name end)

          if app_started? do
            :ok
          else
            Process.sleep(@default_retry_interval)
            wait_for_application(app_name, end_time)
          end

        _ ->
          Process.sleep(@default_retry_interval)
          wait_for_application(app_name, end_time)
      end
    end
  end

  @spec condition_loop(function(), non_neg_integer(), non_neg_integer()) :: :ok | {:error, :timeout}
  defp condition_loop(condition_function, end_time, retry_interval) do
    if System.monotonic_time(:millisecond) > end_time do
      {:error, :timeout}
    else
      try do
        case condition_function.() do
          true -> :ok
          truthy when truthy -> :ok  # Any truthy value
          _ ->
            Process.sleep(retry_interval)
            condition_loop(condition_function, end_time, retry_interval)
        end
      rescue
        _ ->
          # Condition function raised an exception, keep waiting
          Process.sleep(retry_interval)
          condition_loop(condition_function, end_time, retry_interval)
      end
    end
  end

  @doc false
  def start_test_app(config) do
    # Minimal application implementation for testing
    children = Keyword.get(config, :children, [])

    Supervisor.start_link(children, strategy: :one_for_one)
  end
end