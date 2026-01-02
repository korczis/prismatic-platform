defmodule PrismaticHawkeye.MultiTenant.Context do
  @moduledoc """
  Tenant context management for thread-safe tenant isolation.

  Provides process-level tenant context storage using process dictionary.
  All database queries automatically scoped to current tenant context.

  ## Architecture

  ```
  ┌─────────────────────────┐
  │  Phoenix.Controller     │
  │  (HTTP Request)         │
  └────────────┬────────────┘
               │
  ┌────────────▼────────────┐
  │  TenantPlug             │
  │  (Extract tenant_id)    │
  └────────────┬────────────┘
               │
  ┌────────────▼────────────┐
  │  Context.set_tenant()   │
  │  (Process Dictionary)   │
  └────────────┬────────────┘
               │
  ┌────────────▼────────────┐
  │  Ecto.Repo queries      │
  │  (Auto-scoped)          │
  └─────────────────────────┘
  ```

  ## Usage

      # In Phoenix controller/plug
      Context.set_tenant(tenant_id)

      # Query automatically scoped
      Repo.all(Domain)  # Only returns current tenant's domains

      # Get current tenant
      {:ok, tenant_id} = Context.get_tenant()

  ## Security

  * Process-isolated (no cross-process contamination)
  * Automatic cleanup on process termination
  * Audit logging of context changes
  * Required for all data access operations
  """

  require Logger

  @context_key :prismatic_hawkeye_tenant_id

  @type tenant_id :: String.t()

  ## Context Management API

  @doc """
  Set tenant context for current process.

  All subsequent database queries will be scoped to this tenant
  until context is cleared or process terminates.

  ## Examples

      :ok = Context.set_tenant("tenant_abc123")

  """
  @spec set_tenant(tenant_id()) :: :ok
  @doc """
  Sets tenant given tenant id.

    iex> PrismaticHawkeye.MultiTenant.Context.set_tenant("id_1")
    result

    iex> PrismaticHawkeye.MultiTenant.Context.set_tenant("id_2")
    result

    iex> PrismaticHawkeye.MultiTenant.Context.set_tenant("id_3")
    result
  """
  def set_tenant(tenant_id) when is_binary(tenant_id) do
    previous = Process.get(@context_key)

    Process.put(@context_key, tenant_id)

    if previous != tenant_id do
      log_context_change(previous, tenant_id)
    end

    :ok
  end

  @doc """
  Get current tenant context.

  Returns error if no tenant context set (security feature).

  ## Examples

      {:ok, tenant_id} = Context.get_tenant()
      # => {:ok, "tenant_abc123"}

      # No context set
      {:error, :no_tenant_context} = Context.get_tenant()

  """
  @spec get_tenant() :: {:ok, tenant_id()} | {:error, :no_tenant_context}
  def get_tenant do
    case Process.get(@context_key) do
      nil -> {:error, :no_tenant_context}
      tenant_id -> {:ok, tenant_id}
    end
  end

  @doc """
  Get current tenant context, raising if not set.

  Use when tenant context is mandatory (most database operations).

  ## Examples

      tenant_id = Context.get_tenant!()
      # => "tenant_abc123"

      # Raises if no context
      Context.get_tenant!()
      # => ** (RuntimeError) No tenant context set

  """
  @spec get_tenant!() :: tenant_id()
  def get_tenant! do
    case get_tenant() do
      {:ok, tenant_id} ->
        tenant_id

      {:error, :no_tenant_context} ->
        raise "No tenant context set. All operations must have tenant context."
    end
  end

  @doc """
  Clear tenant context for current process.

  Used when exiting tenant-scoped operations or for cleanup.

  ## Examples

      :ok = Context.clear_tenant()

  """
  @spec clear_tenant() :: :ok
  def clear_tenant do
    previous = Process.get(@context_key)
    Process.delete(@context_key)

    if previous do
      log_context_clear(previous)
    end

    :ok
  end

  @doc """
  Execute function in specific tenant context.

  Automatically sets context, executes function, and restores previous context.
  Safe for nested tenant switching.

  ## Examples

      result = Context.with_tenant(tenant_id, fn ->
        Repo.all(Domain)
      end)

  """
  @spec with_tenant(tenant_id(), function()) :: any()
  @doc """
  Returns with tenant given tenant id and given fun.

    iex> PrismaticHawkeye.MultiTenant.Context.with_tenant("id_1", fn x -> x end)
    result

    iex> PrismaticHawkeye.MultiTenant.Context.with_tenant("id_2", fn x -> x end)
    result

    iex> PrismaticHawkeye.MultiTenant.Context.with_tenant("id_3", fn x -> x end)
    result
  """
  def with_tenant(tenant_id, fun) when is_binary(tenant_id) and is_function(fun, 0) do
    previous = Process.get(@context_key)

    try do
      set_tenant(tenant_id)
      fun.()
    after
      case previous do
        nil -> clear_tenant()
        prev_id -> set_tenant(prev_id)
      end
    end
  end

  @doc """
  Verify current tenant context matches expected tenant.

  Security check to prevent accidental cross-tenant operations.

  ## Examples

      :ok = Context.verify_tenant(expected_tenant_id)
      {:error, :tenant_mismatch} = Context.verify_tenant(wrong_id)

  """
  @spec verify_tenant(tenant_id()) :: :ok | {:error, :tenant_mismatch | :no_tenant_context}
  @doc """
  Verifies tenant given expected tenant id.

    iex> PrismaticHawkeye.MultiTenant.Context.verify_tenant("id_1")
    result

    iex> PrismaticHawkeye.MultiTenant.Context.verify_tenant("id_2")
    result

    iex> PrismaticHawkeye.MultiTenant.Context.verify_tenant("id_3")
    result
  """
  def verify_tenant(expected_tenant_id) when is_binary(expected_tenant_id) do
    case get_tenant() do
      {:ok, ^expected_tenant_id} ->
        :ok

      {:ok, _other} ->
        {:error, :tenant_mismatch}

      {:error, :no_tenant_context} ->
        {:error, :no_tenant_context}
    end
  end

  @doc """
  Get tenant context for current process (unsafe - returns nil if not set).

  Only use for debugging. Production code should use `get_tenant/0`.

  ## Examples

      tenant_id = Context.current_tenant_unsafe()
      # => "tenant_abc123" or nil

  """
  @spec current_tenant_unsafe() :: tenant_id() | nil
  def current_tenant_unsafe do
    Process.get(@context_key)
  end

  @doc """
  Check if tenant context is set.

  ## Examples

      true = Context.has_tenant_context?()
      false = Context.has_tenant_context?()

  """
  @spec has_tenant_context?() :: boolean()
  def has_tenant_context? do
    Process.get(@context_key) != nil
  end

  ## System API

  @doc """
  Get context statistics for monitoring.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    stats = %{
      current_tenant: current_tenant_unsafe(),
      has_context: has_tenant_context?(),
      process_id: inspect(self()),
      timestamp: DateTime.utc_now()
    }

    {:ok, stats}
  end

  @doc """
  Health check for context management.
  """
  @spec health_check() :: {:ok, :healthy}
  def health_check do
    # Context management is always healthy (process dictionary is failsafe)
    {:ok, :healthy}
  end

  ## Private Helpers

  defp log_context_change(previous, new) do
    Logger.debug("""
    [MultiTenant.Context] Tenant context changed
    Process: #{inspect(self())}
    Previous: #{inspect(previous)}
    New: #{new}
    """)
  end

  defp log_context_clear(previous) do
    Logger.debug("""
    [MultiTenant.Context] Tenant context cleared
    Process: #{inspect(self())}
    Previous: #{previous}
    """)
  end
end
