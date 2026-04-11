defmodule PrismaticApi.Enterprise.MultiTenant do
  @moduledoc """
  Multi-tenancy support for the Prismatic API.

  Provides tenant isolation for API access:
  - Tenant-scoped data access
  - Tenant-specific rate limits
  - Tenant usage tracking
  - Cross-tenant request prevention

  ## Tenant Identification

  Tenants are identified via:
  1. `X-Tenant-ID` header
  2. Subdomain (e.g., `tenant1.api.prismatic.io`)
  3. API key prefix (e.g., `prism_tenant1_xxx`)

  ## Configuration

      config :prismatic_api, PrismaticApi.Enterprise.MultiTenant,
        enabled: true,
        default_tenant: "default",
        isolation_mode: :strict,
        tenant_header: "x-tenant-id"

  ## Usage

      # Get current tenant from request
      tenant = MultiTenant.current_tenant(conn)

      # Execute in tenant context
      MultiTenant.with_tenant("tenant1", fn ->
        # All operations scoped to tenant1
        Storage.get("key")
      end)

      # Check tenant permissions
      MultiTenant.can_access?(tenant, :storage, :write)
  """

  use GenServer

  require Logger

  @type tenant_id :: String.t()
  @type isolation_mode :: :strict | :permissive | :disabled

  @type tenant :: %{
          id: tenant_id(),
          name: String.t(),
          created_at: DateTime.t(),
          settings: map(),
          limits: tenant_limits(),
          status: :active | :suspended | :trial
        }

  @type tenant_limits :: %{
          rate_limit: pos_integer(),
          daily_quota: pos_integer(),
          max_endpoints: pos_integer(),
          max_storage_mb: pos_integer()
        }

  # Process dictionary key for current tenant
  @tenant_key :prismatic_api_current_tenant

  # ETS table for tenant data
  @ets_table :prismatic_api_tenants

  # Client API

  @doc """
  Starts the MultiTenant GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Extracts tenant ID from a Plug.Conn.

  Checks in order:
  1. X-Tenant-ID header
  2. Subdomain
  3. API key prefix
  4. Defaults to "default"
  """
  @spec current_tenant(Plug.Conn.t()) :: tenant_id()
  def current_tenant(conn) do
    cond do
      tenant_id = get_tenant_from_header(conn) ->
        tenant_id

      tenant_id = get_tenant_from_subdomain(conn) ->
        tenant_id

      tenant_id = get_tenant_from_api_key(conn) ->
        tenant_id

      true ->
        default_tenant()
    end
  end

  @doc """
  Gets the current tenant from the process dictionary.
  """
  @spec get_current_tenant() :: tenant_id() | nil
  def get_current_tenant do
    Process.get(@tenant_key)
  end

  @doc """
  Sets the current tenant in the process dictionary.
  """
  @spec set_current_tenant(tenant_id()) :: :ok
  def set_current_tenant(tenant_id) do
    Process.put(@tenant_key, tenant_id)
    :ok
  end

  @doc """
  Executes a function in the context of a specific tenant.

  The tenant context is set in the process dictionary and cleaned up
  after the function completes.

  ## Examples

      MultiTenant.with_tenant("tenant1", fn ->
        # Operations here are scoped to tenant1
        Storage.get("key")
      end)
  """
  @spec with_tenant(tenant_id(), (-> term())) :: term()
  def with_tenant(tenant_id, fun) when is_function(fun, 0) do
    previous = get_current_tenant()

    try do
      set_current_tenant(tenant_id)
      fun.()
    after
      if previous do
        set_current_tenant(previous)
      else
        Process.delete(@tenant_key)
      end
    end
  end

  @doc """
  Gets a tenant by ID.
  """
  @spec get_tenant(tenant_id()) :: {:ok, tenant()} | {:error, :not_found}
  def get_tenant(tenant_id) do
    GenServer.call(__MODULE__, {:get_tenant, tenant_id}, 15_000)
  end

  @doc """
  Creates a new tenant.
  """
  @spec create_tenant(map()) :: {:ok, tenant()} | {:error, term()}
  def create_tenant(params) do
    GenServer.call(__MODULE__, {:create_tenant, params}, 15_000)
  end

  @doc """
  Updates an existing tenant.
  """
  @spec update_tenant(tenant_id(), map()) :: {:ok, tenant()} | {:error, term()}
  def update_tenant(tenant_id, params) do
    GenServer.call(__MODULE__, {:update_tenant, tenant_id, params}, 15_000)
  end

  @doc """
  Suspends a tenant.
  """
  @spec suspend_tenant(tenant_id(), String.t()) :: :ok | {:error, term()}
  def suspend_tenant(tenant_id, reason) do
    GenServer.call(__MODULE__, {:suspend_tenant, tenant_id, reason}, 15_000)
  end

  @doc """
  Reactivates a suspended tenant.
  """
  @spec activate_tenant(tenant_id()) :: :ok | {:error, term()}
  def activate_tenant(tenant_id) do
    GenServer.call(__MODULE__, {:activate_tenant, tenant_id}, 15_000)
  end

  @doc """
  Lists all tenants.
  """
  @spec list_tenants(keyword()) :: [tenant()]
  def list_tenants(opts \\ []) do
    GenServer.call(__MODULE__, {:list_tenants, opts}, 15_000)
  end

  @doc """
  Checks if a tenant can access a specific resource.
  """
  @spec can_access?(tenant_id(), atom(), atom()) :: boolean()
  def can_access?(tenant_id, resource, action) do
    GenServer.call(__MODULE__, {:can_access?, tenant_id, resource, action}, 15_000)
  end

  @doc """
  Gets the limits for a tenant.
  """
  @spec get_limits(tenant_id()) :: tenant_limits()
  def get_limits(tenant_id) do
    GenServer.call(__MODULE__, {:get_limits, tenant_id}, 15_000)
  end

  @doc """
  Records usage for a tenant.
  """
  @spec record_usage(tenant_id(), atom(), pos_integer()) :: :ok
  def record_usage(tenant_id, metric, amount \\ 1) do
    GenServer.cast(__MODULE__, {:record_usage, tenant_id, metric, amount})
  end

  @doc """
  Gets usage stats for a tenant.
  """
  @spec get_usage(tenant_id()) :: map()
  def get_usage(tenant_id) do
    GenServer.call(__MODULE__, {:get_usage, tenant_id}, 15_000)
  end

  @doc """
  Returns the default tenant ID.
  """
  @spec default_tenant() :: tenant_id()
  def default_tenant do
    Application.get_env(:prismatic_api, :default_tenant, "default")
  end

  # Server callbacks

  @impl true
  def init(opts) do
    # Create ETS table for tenants
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Initialize default tenant
    default = default_tenant_record()
    :ets.insert(@ets_table, {default.id, default})

    config = Keyword.get(opts, :config, %{})

    state = %{
      enabled: Map.get(config, :enabled, true),
      isolation_mode: Map.get(config, :isolation_mode, :strict),
      usage: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:get_tenant, tenant_id}, _from, state) do
    result =
      case :ets.lookup(@ets_table, tenant_id) do
        [{^tenant_id, tenant}] -> {:ok, tenant}
        [] -> {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:create_tenant, params}, _from, state) do
    tenant_id = Map.get(params, :id) || generate_tenant_id()

    case :ets.lookup(@ets_table, tenant_id) do
      [{^tenant_id, _}] ->
        {:reply, {:error, :already_exists}, state}

      [] ->
        tenant = %{
          id: tenant_id,
          name: Map.get(params, :name, tenant_id),
          created_at: DateTime.utc_now(),
          settings: Map.get(params, :settings, %{}),
          limits: Map.get(params, :limits, default_limits()),
          status: :active
        }

        :ets.insert(@ets_table, {tenant_id, tenant})
        Logger.info("Tenant created: #{tenant_id}")
        {:reply, {:ok, tenant}, state}
    end
  end

  @impl true
  def handle_call({:update_tenant, tenant_id, params}, _from, state) do
    case :ets.lookup(@ets_table, tenant_id) do
      [{^tenant_id, tenant}] ->
        updated =
          tenant
          |> Map.merge(Map.take(params, [:name, :settings, :limits]))
          |> Map.put(:updated_at, DateTime.utc_now())

        :ets.insert(@ets_table, {tenant_id, updated})
        {:reply, {:ok, updated}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:suspend_tenant, tenant_id, reason}, _from, state) do
    case :ets.lookup(@ets_table, tenant_id) do
      [{^tenant_id, tenant}] ->
        updated = %{
          tenant
          | status: :suspended,
            settings: Map.put(tenant.settings, :suspension_reason, reason)
        }

        :ets.insert(@ets_table, {tenant_id, updated})
        Logger.warning("Tenant suspended: #{tenant_id}, reason: #{reason}")
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:activate_tenant, tenant_id}, _from, state) do
    case :ets.lookup(@ets_table, tenant_id) do
      [{^tenant_id, tenant}] ->
        updated = %{
          tenant
          | status: :active,
            settings: Map.delete(tenant.settings, :suspension_reason)
        }

        :ets.insert(@ets_table, {tenant_id, updated})
        Logger.info("Tenant activated: #{tenant_id}")
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_tenants, opts}, _from, state) do
    status_filter = Keyword.get(opts, :status)

    tenants =
      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_id, tenant} -> tenant end)
      |> maybe_filter_by_status(status_filter)
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

    {:reply, tenants, state}
  end

  @impl true
  def handle_call({:can_access?, tenant_id, resource, action}, _from, state) do
    result =
      case :ets.lookup(@ets_table, tenant_id) do
        [{^tenant_id, tenant}] ->
          tenant.status == :active && check_permissions(tenant, resource, action)

        [] ->
          # Unknown tenant - depends on isolation mode
          state.isolation_mode != :strict
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_limits, tenant_id}, _from, state) do
    limits =
      case :ets.lookup(@ets_table, tenant_id) do
        [{^tenant_id, tenant}] -> tenant.limits
        [] -> default_limits()
      end

    {:reply, limits, state}
  end

  @impl true
  def handle_call({:get_usage, tenant_id}, _from, state) do
    usage = Map.get(state.usage, tenant_id, %{requests: 0, storage_bytes: 0})
    {:reply, usage, state}
  end

  @impl true
  def handle_cast({:record_usage, tenant_id, metric, amount}, state) do
    tenant_usage = Map.get(state.usage, tenant_id, %{})

    updated_usage =
      Map.update(tenant_usage, metric, amount, &(&1 + amount))

    state = put_in(state.usage[tenant_id], updated_usage)
    {:noreply, state}
  end

  # Private functions

  defp get_tenant_from_header(conn) do
    header_name = Application.get_env(:prismatic_api, :tenant_header, "x-tenant-id")

    case Plug.Conn.get_req_header(conn, header_name) do
      [tenant_id | _] when tenant_id != "" -> tenant_id
      _ -> nil
    end
  end

  defp get_tenant_from_subdomain(conn) do
    case conn.host do
      host when is_binary(host) ->
        case String.split(host, ".") do
          [subdomain | _rest] when subdomain not in ["api", "www", "localhost"] ->
            subdomain

          _ ->
            nil
        end

      _ ->
        nil
    end
  end

  defp get_tenant_from_api_key(conn) do
    case Plug.Conn.get_req_header(conn, "authorization") do
      ["Bearer " <> token | _] ->
        # Check for tenant-prefixed token: prism_<tenant>_xxx
        case Regex.run(~r/^prism_([a-z0-9]+)_/, token) do
          [_, tenant_id] -> tenant_id
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp default_tenant_record do
    %{
      id: default_tenant(),
      name: "Default Tenant",
      created_at: DateTime.utc_now(),
      settings: %{},
      limits: default_limits(),
      status: :active
    }
  end

  defp default_limits do
    %{
      rate_limit: 1000,
      daily_quota: 100_000,
      max_endpoints: 1000,
      max_storage_mb: 1000
    }
  end

  defp generate_tenant_id do
    "tenant_" <> (:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false))
  end

  defp maybe_filter_by_status(tenants, nil), do: tenants
  defp maybe_filter_by_status(tenants, status), do: Enum.filter(tenants, &(&1.status == status))

  defp check_permissions(_tenant, _resource, _action) do
    # Default: all active tenants have full access
    # In production, this would check against a permission system
    true
  end
end
