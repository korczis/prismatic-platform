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
    # TODO: Implement tenant status check from database
    # For now, assume all tenants are active
    # In production, this would query the tenants table and handle all status types
    case get_tenant_status(tenant_id) do
      :active ->
        :ok

        # TODO: Add clauses for :suspended, :cancelled, :not_found when database query is implemented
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

  # Get tenant status (mock implementation)
  # TODO: Replace with actual database query
  defp get_tenant_status(_tenant_id) do
    :active
  end

  # Get tenant external service permissions (mock implementation)
  # TODO: Replace with actual database query
  defp get_tenant_external_permissions(_tenant_id) do
    # Default permissions
    [:gitlab, :github, :jira]
  end
end
