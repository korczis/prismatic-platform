defmodule PrismaticAgents.TestHelpers do
  @moduledoc """
  Test helpers for Prismatic Agents tests.

  Provides utilities for:
  - Starting and stopping agent registry
  - Starting agent supervision infrastructure
  - Cleaning up between tests
  - Creating test agents
  """

  require Logger

  @doc """
  Starts the agent registry and core infrastructure needed for tests.

  Returns `{:ok, registry_pid}` or `{:error, reason}`.
  """
  def start_agent_infrastructure do
    # Start Registry if not already started
    registry_result = case Registry.start_link(keys: :unique, name: PrismaticAgents.Registry) do
      {:ok, pid} -> {:ok, pid}
      {:error, {:already_started, pid}} -> {:ok, pid}
      error -> error
    end

    # Start DynamicSupervisor if not already started
    supervisor_result = case DynamicSupervisor.start_link(
      name: PrismaticAgents.DynamicSupervisor,
      strategy: :one_for_one
    ) do
      {:ok, pid} -> {:ok, pid}
      {:error, {:already_started, pid}} -> {:ok, pid}
      error -> error
    end

    # Start PubSub if needed
    pubsub_result = case Phoenix.PubSub.start_link(name: PrismaticAgents.PubSub) do
      {:ok, pid} -> {:ok, pid}
      {:error, {:already_started, pid}} -> {:ok, pid}
      error -> error
    end

    with {:ok, _registry} <- registry_result,
         {:ok, _supervisor} <- supervisor_result,
         {:ok, _pubsub} <- pubsub_result do
      {:ok, :infrastructure_started}
    else
      error ->
        Logger.error("Failed to start agent infrastructure: #{inspect(error)}")
        error
    end
  end

  @doc """
  Stops the agent registry and cleans up ETS tables.

  Should be called in `on_exit` callbacks to ensure clean test isolation.
  """
  def stop_agent_infrastructure do
    # Stop all running agents first
    stop_all_agents()

    # Clean up ETS tables
    cleanup_ets_tables()

    # Stop PubSub
    case Process.whereis(PrismaticAgents.PubSub) do
      nil -> :ok
      pid ->
        Process.exit(pid, :normal)
        :ok
    end

    # Stop DynamicSupervisor
    case Process.whereis(PrismaticAgents.DynamicSupervisor) do
      nil -> :ok
      pid ->
        Supervisor.stop(pid, :normal)
        :ok
    end

    # Stop Registry
    case Process.whereis(PrismaticAgents.Registry) do
      nil -> :ok
      pid ->
        Supervisor.stop(pid, :normal)
        :ok
    end

    :ok
  end

  @doc """
  Stops all running agent processes.
  """
  def stop_all_agents do
    case Process.whereis(PrismaticAgents.DynamicSupervisor) do
      nil -> :ok
      _pid ->
        DynamicSupervisor.which_children(PrismaticAgents.DynamicSupervisor)
        |> Enum.each(fn {_id, pid, _type, _modules} ->
          if is_pid(pid) and Process.alive?(pid) do
            DynamicSupervisor.terminate_child(PrismaticAgents.DynamicSupervisor, pid)
          end
        end)
    end
  end

  @doc """
  Cleans up agent-related ETS tables.
  """
  def cleanup_ets_tables do
    # Clean up agent metadata table if it exists
    case :ets.whereis(:agent_metadata) do
      :undefined -> :ok
      _table ->
        :ets.delete_all_objects(:agent_metadata)
        :ok
    end

    # Clean up any other agent-related tables
    :ets.all()
    |> Enum.filter(fn table ->
      name = :ets.info(table, :name)
      is_atom(name) and String.starts_with?(Atom.to_string(name), "agent_")
    end)
    |> Enum.each(fn table ->
      try do
        :ets.delete_all_objects(table)
      rescue
        _ -> :ok
      end
    end)

    :ok
  end

  @doc """
  Creates a test agent with the given specification.

  Returns `{:ok, pid}` or `{:error, reason}`.
  """
  def create_test_agent(spec) do
    PrismaticAgents.Runtime.Agent.start_link(spec)
  end

  @doc """
  Creates multiple test agents and returns their PIDs.

  ## Examples

      test_agents = [
        %{id: "test-1", type: :test, capabilities: []},
        %{id: "test-2", type: :test, capabilities: []}
      ]

      agents = create_test_agents(test_agents)
      assert length(agents) == 2
  """
  def create_test_agents(agent_specs) when is_list(agent_specs) do
    Enum.map(agent_specs, fn spec ->
      case create_test_agent(spec) do
        {:ok, pid} -> {spec.id, pid}
        {:error, reason} ->
          Logger.error("Failed to create test agent #{spec.id}: #{inspect(reason)}")
          {spec.id, nil}
      end
    end)
    |> Enum.reject(fn {_id, pid} -> is_nil(pid) end)
  end

  @doc """
  Waits for a condition to be true with a timeout.

  ## Examples

      wait_until(fn -> Process.alive?(pid) end, timeout: 1000)
  """
  def wait_until(condition_fn, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    interval = Keyword.get(opts, :interval, 100)
    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_until(condition_fn, deadline, interval)
  end

  defp do_wait_until(condition_fn, deadline, interval) do
    cond do
      condition_fn.() ->
        :ok

      System.monotonic_time(:millisecond) >= deadline ->
        {:error, :timeout}

      true ->
        Process.sleep(interval)
        do_wait_until(condition_fn, deadline, interval)
    end
  end

  @doc """
  Ensures an agent is registered in the registry.

  Waits up to 1 second for the agent to appear in the registry.
  """
  def ensure_agent_registered(agent_id, timeout \\ 1000) do
    wait_until(
      fn ->
        case Registry.lookup(PrismaticAgents.Registry, agent_id) do
          [{_pid, _value}] -> true
          [] -> false
        end
      end,
      timeout: timeout
    )
  end

  @doc """
  Gets the PID of a registered agent by ID.

  Returns `{:ok, pid}` or `{:error, :not_found}`.
  """
  def get_agent_pid(agent_id) do
    case Registry.lookup(PrismaticAgents.Registry, agent_id) do
      [{pid, _value}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end
end
