defmodule PrismaticSupervisor.AppRegistry do
  @moduledoc """
  Central registry of all umbrella applications with metadata.

  Provides a unified interface for registering, querying, and managing
  application metadata. Delegates to the configured backend
  (ETS for dev/test, Horde for production clusters).

  ## Usage

      # Register an app
      AppRegistry.register(:prismatic_web, %{domain: :web, status: :running})

      # Look up
      {:ok, meta} = AppRegistry.lookup(:prismatic_web)

      # Filter by domain
      web_apps = AppRegistry.by_domain(:web)

  ## Configuration

      config :prismatic_supervisor, :registry_backend, PrismaticSupervisor.Registry.ETS
  """

  use GenServer

  alias PrismaticSupervisor.Registry.ETS, as: ETSBackend

  require Logger

  @type app_entry :: {atom(), map()}

  # --- Client API ---

  @doc """
  Starts the AppRegistry GenServer.

  Options are passed to the configured backend's `init/1`.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register an application with metadata.

  ## Examples

      iex> AppRegistry.register(:prismatic_web, %{domain: :web, status: :running})
      :ok
  """
  @spec register(atom(), map()) :: :ok | {:error, term()}
  def register(app_name, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:register, app_name, metadata}, 15_000)
  end

  @doc """
  Unregister an application. Idempotent.
  """
  @spec unregister(atom()) :: :ok
  def unregister(app_name) do
    GenServer.call(__MODULE__, {:unregister, app_name}, 15_000)
  end

  @doc """
  Look up an application by name.

  Returns `{:ok, metadata}` or `{:error, :not_found}`.
  """
  @spec lookup(atom()) :: {:ok, map()} | {:error, :not_found}
  def lookup(app_name) do
    backend().lookup(app_name)
  end

  @doc """
  List all registered applications sorted by name.

  Returns a list of `{app_name, metadata}` tuples.
  """
  @spec list_all() :: [app_entry()]
  def list_all do
    backend().list_all()
  end

  @doc """
  Filter registered applications by domain.

  ## Examples

      iex> AppRegistry.by_domain(:storage)
      [{:prismatic_storage_ets, %{domain: :storage, ...}}, ...]
  """
  @spec by_domain(atom()) :: [app_entry()]
  def by_domain(domain) do
    backend().by_domain(domain)
  end

  @doc """
  Update metadata for a registered application.

  Merges the updates map into existing metadata.
  """
  @spec update(atom(), map()) :: :ok | {:error, :not_found}
  def update(app_name, updates) do
    GenServer.call(__MODULE__, {:update, app_name, updates}, 15_000)
  end

  @doc """
  Return the count of registered applications.
  """
  @spec count() :: non_neg_integer()
  def count do
    backend().count()
  end

  @doc """
  Clear all entries. Primarily for testing.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 15_000)
  end

  # --- Server Callbacks ---

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(opts) do
    b = backend()

    case b.init(opts) do
      {:ok, _table} ->
        Logger.info("[AppRegistry] Initialized with backend #{inspect(b)}")
        {:ok, %{backend: b, started_at: DateTime.utc_now()}}

      {:error, reason} ->
        Logger.error("[AppRegistry] Failed to initialize backend: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call({:register, app_name, metadata}, _from, state) do
    result = state.backend.register(app_name, metadata)
    {:reply, result, state}
  end

  def handle_call({:unregister, app_name}, _from, state) do
    result = state.backend.unregister(app_name)
    {:reply, result, state}
  end

  def handle_call({:update, app_name, updates}, _from, state) do
    result = state.backend.update(app_name, updates)
    {:reply, result, state}
  end

  def handle_call(:clear, _from, state) do
    result = state.backend.clear()
    {:reply, result, state}
  end

  # --- Private ---

  @spec backend() :: module()
  defp backend do
    Application.get_env(:prismatic_supervisor, :registry_backend, ETSBackend)
  end
end
