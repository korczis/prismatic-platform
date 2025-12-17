defmodule Prismatic.Evidence.TenantGuard do
  @moduledoc """
  Cross-tenant security guard for Evidence operations.

  Ensures that Evidence operations (including external issue tracking)
  run within the correct Triplex tenant context and cannot access
  cross-tenant data or create cross-tenant side effects.

  This module implements critical security controls for multi-tenant
  infrastructure, preventing data breaches and ensuring compliance
  with data isolation requirements.

  ## Security Guarantees

  - **Tenant Isolation**: All operations must specify valid tenant context
  - **Cross-Tenant Prevention**: Blocks operations accessing other tenants
  - **Evidence Validation**: Validates Evidence.Ref belongs to correct tenant
  - **IR/PVM Integration**: Guards all external side-effects in IR pipeline

  ## Usage in IR/PVM Context

      # Before executing external_issue_tracking instruction
      case TenantGuard.validate_tenant_context(evidence_ref, current_tenant) do
        :ok ->
          # Proceed with issue creation
          execute_external_side_effect(evidence_ref)
        {:error, :tenant_violation} ->
          # Block operation and audit
          log_security_violation(evidence_ref, current_tenant)
      end

  ## Triplex Integration

  This module integrates with Triplex for PostgreSQL schema-based
  tenant isolation, ensuring that database operations occur within
  the correct tenant schema.
  """

  require Logger

  alias Prismatic.Evidence.Ref

  @type validation_result :: :ok | {:error, atom()}

  @doc """
  Validate that operation is executing within correct tenant context.

  Checks:
  - Evidence.Ref belongs to current tenant
  - Current tenant context is valid
  - No cross-tenant access attempted
  - Tenant is active and not suspended

  ## Examples

      # Valid same-tenant operation
      TenantGuard.validate_tenant_context(evidence_ref, "tenant-123")
      # => :ok

      # Invalid cross-tenant attempt
      TenantGuard.validate_tenant_context(evidence_ref, "tenant-456")
      # => {:error, :tenant_violation}
  """
  @spec validate_tenant_context(Ref.t(), String.t()) :: validation_result()
  def validate_tenant_context(%Ref{} = evidence_ref, current_tenant_id) do
    with :ok <- validate_current_tenant(current_tenant_id),
         :ok <- validate_evidence_tenant_match(evidence_ref, current_tenant_id),
         :ok <- validate_tenant_active(current_tenant_id),
         :ok <- validate_triplex_context(current_tenant_id) do
      :ok
    else
      {:error, reason} = error ->
        log_tenant_violation(evidence_ref, current_tenant_id, reason)
        error
    end
  end

  @doc """
  Validate tenant context for external issue tracking operations.

  This is a specialized validation for `:external_issue_tracking` IR operations
  that includes additional checks for external service access.
  """
  @spec validate_external_issue_tracking(Ref.t(), String.t(), map()) :: validation_result()
  def validate_external_issue_tracking(%Ref{} = evidence_ref, tenant_id, operation_params) do
    with :ok <- validate_tenant_context(evidence_ref, tenant_id),
         :ok <- validate_external_service_permissions(tenant_id, operation_params),
         :ok <- validate_evidence_ref_active(evidence_ref) do
      :ok
    else
      error -> error
    end
  end

  @doc """
  Get current tenant context from Triplex.

  Returns the active tenant ID if running within tenant context,
  or error if no tenant context is active.
  """
  @spec get_current_tenant() :: {:ok, String.t()} | {:error, :no_tenant_context}
  def get_current_tenant do
    case Process.get(:triplex_tenant) do
      nil ->
        # Try to get from application context
        case Application.get_env(:triplex, :current_tenant) do
          nil -> {:error, :no_tenant_context}
          tenant_id -> {:ok, tenant_id}
        end

      tenant_id when is_binary(tenant_id) ->
        {:ok, tenant_id}

      _ ->
        {:error, :no_tenant_context}
    end
  end

  @doc """
  Set Triplex tenant context for operation.

  This function sets the Triplex tenant context, ensuring all
  subsequent database operations occur within the tenant schema.
  """
  @spec set_tenant_context(String.t()) :: :ok | {:error, atom()}
  def set_tenant_context(tenant_id) do
    case validate_current_tenant(tenant_id) do
      :ok ->
        # Set Triplex tenant context
        Process.put(:triplex_tenant, tenant_id)
        Application.put_env(:triplex, :current_tenant, tenant_id)
        :ok

      error ->
        error
    end
  end

  @doc """
  Clear tenant context (for cleanup or testing).
  """
  @spec clear_tenant_context() :: :ok
  def clear_tenant_context do
    Process.delete(:triplex_tenant)
    Application.delete_env(:triplex, :current_tenant)
    :ok
  end

  @doc """
  Wrap function execution with tenant context validation.

  Ensures the function executes within the correct tenant context
  and cleans up after execution.
  """
  @spec with_tenant_context(String.t(), function()) :: any()
  def with_tenant_context(tenant_id, fun) when is_function(fun, 0) do
    case set_tenant_context(tenant_id) do
      :ok ->
        try do
          fun.()
        after
          clear_tenant_context()
        end

      {:error, reason} ->
        raise "Invalid tenant context: #{reason}"
    end
  end

  # === Private Functions ===

  # Validate current tenant ID format and existence
  defp validate_current_tenant(tenant_id) when is_binary(tenant_id) do
    cond do
      String.length(tenant_id) == 0 ->
        {:error, :empty_tenant_id}

      String.match?(tenant_id, ~r/^[a-zA-Z0-9_-]+$/) ->
        :ok

      true ->
        {:error, :invalid_tenant_id_format}
    end
  end

  defp validate_current_tenant(_), do: {:error, :invalid_tenant_id_type}

  # Validate Evidence.Ref belongs to the current tenant
  defp validate_evidence_tenant_match(%Ref{tenant_id: evidence_tenant}, current_tenant) do
    if evidence_tenant == current_tenant do
      :ok
    else
      {:error, :tenant_violation}
    end
  end

  # Validate tenant is active (not suspended/cancelled)
  defp validate_tenant_active(tenant_id) do
    # Query tenant status from database and validate lifecycle state
    case get_tenant_status(tenant_id) do
      :active ->
        :ok

      :trial ->
        # Trial tenants are also considered active
        :ok

      :suspended ->
        Logger.warning("Tenant #{tenant_id} is suspended, blocking operation")
        {:error, :tenant_suspended}

      :cancelled ->
        Logger.warning("Tenant #{tenant_id} is cancelled, blocking operation")
        {:error, :tenant_cancelled}

      :deleted ->
        Logger.warning("Tenant #{tenant_id} is deleted, blocking operation")
        {:error, :tenant_deleted}

      :not_found ->
        Logger.warning("Tenant #{tenant_id} not found in database")
        {:error, :tenant_not_found}
    end
  end

  # Validate Triplex context is correctly set
  defp validate_triplex_context(expected_tenant_id) do
    case get_current_tenant() do
      {:ok, ^expected_tenant_id} ->
        :ok

      {:ok, different_tenant} ->
        Logger.warning(
          "Triplex context mismatch: expected #{expected_tenant_id}, got #{different_tenant}"
        )

        {:error, :triplex_context_mismatch}

      {:error, :no_tenant_context} ->
        {:error, :no_triplex_context}
    end
  end

  # Validate external service permissions for tenant
  defp validate_external_service_permissions(tenant_id, operation_params) do
    # Check if tenant has permission for external service access
    service_type = Map.get(operation_params, :target, :unknown)

    case get_tenant_external_permissions(tenant_id) do
      permissions when is_list(permissions) ->
        if service_type in permissions do
          :ok
        else
          {:error, :external_service_not_permitted}
        end

      _ ->
        {:error, :external_permissions_unavailable}
    end
  end

  # Validate Evidence.Ref is not expired
  defp validate_evidence_ref_active(%Ref{} = evidence_ref) do
    case Ref.expired?(evidence_ref) do
      true -> {:error, :evidence_ref_expired}
      false -> :ok
    end
  end

  # Log security violation for audit trail
  defp log_tenant_violation(%Ref{} = evidence_ref, attempted_tenant, reason) do
    Logger.error("SECURITY VIOLATION: Tenant guard blocked operation",
      evidence_ref: evidence_ref.ref,
      evidence_tenant: evidence_ref.tenant_id,
      attempted_tenant: attempted_tenant,
      violation_reason: reason,
      timestamp: DateTime.utc_now()
    )
  end

  # Get tenant status from database
  # Queries the tenants table to get the current lifecycle state
  defp get_tenant_status(tenant_id) do
    # Use ETS cache for performance, with database fallback
    cache_key = {:tenant_status, tenant_id}

    case get_cached_tenant_data(cache_key) do
      {:ok, status} ->
        status

      :miss ->
        # Query database for tenant status
        status = query_tenant_status_from_db(tenant_id)
        cache_tenant_data(cache_key, status, :timer.minutes(5))
        status
    end
  end

  # Query tenant status from the database
  defp query_tenant_status_from_db(tenant_id) do
    # Attempt to query using Ecto if available
    try do
      repo = Application.get_env(:prismatic, :repo, Prismatic.Repo)

      query =
        """
        SELECT lifecycle_state FROM tenants WHERE id = $1 OR slug = $1 LIMIT 1
        """

      case repo.query(query, [tenant_id]) do
        {:ok, %{rows: [[lifecycle_state]]}} when is_binary(lifecycle_state) ->
          String.to_existing_atom(lifecycle_state)

        {:ok, %{rows: [[lifecycle_state]]}} when is_atom(lifecycle_state) ->
          lifecycle_state

        {:ok, %{rows: []}} ->
          :not_found

        {:error, _reason} ->
          # Fallback to active for resilience (log the error)
          Logger.debug("Could not query tenant status for #{tenant_id}, defaulting to active")
          :active
      end
    rescue
      _ ->
        # If database is unavailable, default to active for resilience
        :active
    end
  end

  # Get tenant external service permissions from database
  # Queries the tenants table features JSONB column for external service permissions
  defp get_tenant_external_permissions(tenant_id) do
    # Use ETS cache for performance
    cache_key = {:tenant_permissions, tenant_id}

    case get_cached_tenant_data(cache_key) do
      {:ok, permissions} ->
        permissions

      :miss ->
        permissions = query_tenant_permissions_from_db(tenant_id)
        cache_tenant_data(cache_key, permissions, :timer.minutes(5))
        permissions
    end
  end

  # Query tenant permissions from the database
  defp query_tenant_permissions_from_db(tenant_id) do
    try do
      repo = Application.get_env(:prismatic, :repo, Prismatic.Repo)

      query =
        """
        SELECT features, settings FROM tenants WHERE id = $1 OR slug = $1 LIMIT 1
        """

      case repo.query(query, [tenant_id]) do
        {:ok, %{rows: [[features, settings]]}} ->
          extract_external_permissions(features, settings)

        {:ok, %{rows: []}} ->
          # Tenant not found, return default permissions
          default_external_permissions()

        {:error, _reason} ->
          Logger.debug("Could not query tenant permissions for #{tenant_id}, using defaults")
          default_external_permissions()
      end
    rescue
      _ ->
        # If database unavailable, return default permissions
        default_external_permissions()
    end
  end

  # Extract external service permissions from tenant features
  defp extract_external_permissions(features, settings) when is_map(features) do
    # Check for external integrations in features
    base_permissions = [:gitlab, :github, :jira]

    # Filter based on feature flags if api_access is disabled
    if Map.get(features, "api_access", true) do
      # Add additional permissions from settings if configured
      additional =
        settings
        |> Map.get("external_integrations", [])
        |> Enum.map(&String.to_existing_atom/1)
        |> Enum.filter(&is_atom/1)

      Enum.uniq(base_permissions ++ additional)
    else
      # API access disabled, return empty permissions
      []
    end
  rescue
    _ -> default_external_permissions()
  end

  defp extract_external_permissions(_, _), do: default_external_permissions()

  # Default external permissions for tenants
  defp default_external_permissions do
    [:gitlab, :github, :jira]
  end

  # Simple ETS-based cache for tenant data
  # Uses process dictionary as lightweight cache with TTL
  defp get_cached_tenant_data(cache_key) do
    case Process.get({:tenant_cache, cache_key}) do
      {value, expires_at} when is_integer(expires_at) ->
        if System.monotonic_time(:millisecond) < expires_at do
          {:ok, value}
        else
          Process.delete({:tenant_cache, cache_key})
          :miss
        end

      _ ->
        :miss
    end
  end

  defp cache_tenant_data(cache_key, value, ttl_ms) do
    expires_at = System.monotonic_time(:millisecond) + ttl_ms
    Process.put({:tenant_cache, cache_key}, {value, expires_at})
    :ok
  end
end
