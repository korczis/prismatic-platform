defmodule PrismaticAuth.Enforcer.Supervisor do
  @moduledoc """
  DynamicSupervisor for managing multiple enforcer processes.

  Allows starting, stopping, and managing multiple named enforcers
  for different authorization domains (tenants, modules, etc.).
  """
  use DynamicSupervisor

  alias PrismaticAuth.Enforcer.Server

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(init_arg) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  @spec init(term()) :: {:ok, term()} | {:error, term()}
  def init(_init_arg) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end

  def start_enforcer(name, opts \\ []) when is_atom(name) do
    child_spec = %{
      id: name,
      start: {Server, :start_link, [[{:name, {:via, Registry, {PrismaticAuth.EnforcerRegistry, name}}} | opts]]},
      restart: :permanent,
      type: :worker
    }

    DynamicSupervisor.start_child(__MODULE__, child_spec)
  end

  @doc """
  Stops enforcer given name.

    iex> PrismaticAuth.Enforcer.Supervisor.stop_enforcer("name_1")
    result

    iex> PrismaticAuth.Enforcer.Supervisor.stop_enforcer("name_2")
    result

    iex> PrismaticAuth.Enforcer.Supervisor.stop_enforcer("name_3")
    result
  """
  def stop_enforcer(name) when is_atom(name) do
    case Registry.lookup(PrismaticAuth.EnforcerRegistry, name) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Gets enforcer given name.

    iex> PrismaticAuth.Enforcer.Supervisor.get_enforcer("name_1")
    {:ok, result}

    iex> PrismaticAuth.Enforcer.Supervisor.get_enforcer("name_2")
    {:ok, result}

    iex> PrismaticAuth.Enforcer.Supervisor.get_enforcer("name_3")
    {:ok, result}
  """
  def get_enforcer(name) when is_atom(name) do
    case Registry.lookup(PrismaticAuth.EnforcerRegistry, name) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List all running enforcers.
  """
  @spec list_enforcers() :: [{atom(), pid()}]
  def list_enforcers do
    Registry.select(PrismaticAuth.EnforcerRegistry, [{{:"$1", :"$2", :_}, [], [{{:"$1", :"$2"}}]}])
  end
end
