defmodule PrismaticAuth.Enforcer.Supervisor do
  @moduledoc """
  DynamicSupervisor for managing multiple enforcer processes.

  Allows starting, stopping, and managing multiple named enforcers
  for different authorization domains (tenants, modules, etc.).
  """
  use DynamicSupervisor

  alias PrismaticAuth.Enforcer.Server

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given init arg.

iex> PrismaticAuth.Enforcer.Supervisor.start_link(arg_1)
    result

iex> PrismaticAuth.Enforcer.Supervisor.start_link(arg_2)
    result

iex> PrismaticAuth.Enforcer.Supervisor.start_link(arg_3)
    result
  """
  def start_link(init_arg) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  @spec init(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  init arg.

iex> PrismaticAuth.Enforcer.Supervisor.init(arg_1)
    result

iex> PrismaticAuth.Enforcer.Supervisor.init(arg_2)
    result

iex> PrismaticAuth.Enforcer.Supervisor.init(arg_3)
    result
  """
  def init(_init_arg) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end

  @doc """
  Start a new enforcer with the given name and options.

  ## Options

  - `:adapter` - Storage adapter (:ets, :ecto) - default :ets
  - `:model` - Model struct or configuration string
  - `:policies` - Initial policies to load

  ## Examples

      {:ok, pid} = Supervisor.start_enforcer(:tenant_acme, adapter: :ets)

  """
  @spec start_enforcer(atom(), keyword()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts enforcer given name.

iex> PrismaticAuth.Enforcer.Supervisor.start_enforcer("name_1", arg_1)
    result

iex> PrismaticAuth.Enforcer.Supervisor.start_enforcer("name_2", arg_2)
    result

iex> PrismaticAuth.Enforcer.Supervisor.start_enforcer("name_3", arg_3)
    result
  """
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
  Stop an enforcer by name.
  """
  @spec stop_enforcer(atom()) :: :ok | {:error, :not_found}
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
  Get a pid for a named enforcer.
  """
  @spec get_enforcer(atom()) :: {:ok, pid()} | {:error, :not_found}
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
