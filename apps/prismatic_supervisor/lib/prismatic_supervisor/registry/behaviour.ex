defmodule PrismaticSupervisor.Registry.Behaviour do
  @moduledoc """
  Behaviour trait for pluggable registry backends.

  Defines the contract that all registry implementations must satisfy.
  This enables swapping between ETS (dev/test) and Horde (production/cluster)
  backends without changing consumer code.

  ## Implementing a Backend

      defmodule MyBackend do
        @behaviour PrismaticSupervisor.Registry.Behaviour

        @impl true
        def init(opts), do: {:ok, opts}

        @impl true
        def register(app_name, metadata), do: :ok

        # ... implement all callbacks
      end
  """

  @typedoc "Application name as an atom"
  @type app_name :: atom()

  @typedoc "Application metadata map"
  @type metadata :: %{
          optional(:domain) => atom(),
          optional(:status) => :running | :stopped | :starting | :failed,
          optional(:started_at) => DateTime.t() | nil,
          optional(:dependencies) => [atom()],
          optional(:description) => String.t(),
          optional(:version) => String.t(),
          optional(:pid) => pid() | nil
        }

  @typedoc "Backend initialization options"
  @type opts :: keyword()

  @doc """
  Initialize the registry backend.

  Called once during application startup. The backend should create
  any necessary state (ETS tables, GenServer state, etc.).

  Returns `{:ok, state}` on success or `{:error, reason}` on failure.
  """
  @callback init(opts()) :: {:ok, term()} | {:error, term()}

  @doc """
  Register an application with its metadata.

  Inserts or updates the entry for `app_name` in the registry.
  If the app is already registered, its metadata is merged/updated.
  """
  @callback register(app_name(), metadata()) :: :ok | {:error, term()}

  @doc """
  Unregister an application from the registry.

  Removes the entry for `app_name`. Returns `:ok` even if the app
  was not previously registered (idempotent).
  """
  @callback unregister(app_name()) :: :ok

  @doc """
  Look up an application by name.

  Returns `{:ok, metadata}` if found, `{:error, :not_found}` otherwise.
  """
  @callback lookup(app_name()) :: {:ok, metadata()} | {:error, :not_found}

  @doc """
  List all registered applications with their metadata.

  Returns a list of `{app_name, metadata}` tuples sorted by app name.
  """
  @callback list_all() :: [{app_name(), metadata()}]

  @doc """
  Filter applications by domain.

  Returns all apps whose metadata contains the given domain.
  """
  @callback by_domain(atom()) :: [{app_name(), metadata()}]

  @doc """
  Update metadata for a registered application.

  Merges `updates` into existing metadata. Returns `{:error, :not_found}`
  if the app is not registered.
  """
  @callback update(app_name(), map()) :: :ok | {:error, :not_found}

  @doc """
  Return the count of registered applications.
  """
  @callback count() :: non_neg_integer()

  @doc """
  Clear all entries from the registry.

  Used primarily in testing. Returns `:ok`.
  """
  @callback clear() :: :ok
end
