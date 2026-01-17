defmodule Hawkeye.Billing.EntitlementEnforcer do
  @moduledoc """
  Runtime entitlement enforcement for API calls.

  Provides strict pre-call authorization checking for enrichment services.
  Enforces hard limits with no grace periods - binary allow/deny decisions.

  ## Enforcement Strategy
  - Check subscription status via Dodo
  - Verify usage against plan limits
  - Return 402 Payment Required for non-subscribers
  - Return 403 Forbidden for over-limit users
  - No enrichment without valid entitlement

  ## Integration Points
  - Dodo Payments for subscription status
  - Usage Tracker for current consumption
  - IPInfo enrichment service protection
  """

  require Logger
  # alias Hawkeye.Billing.Entitlements  # Unused
  # Reserved for future billing integration:
  # alias Hawkeye.Billing.{DodoClient, UsageTracker}

  @type workspace_id :: String.t()
  @type enrichment_type :: :ip_info | :email | :domain | :social
  @type enforcement_result :: :allowed | {:denied, reason :: atom(), http_status :: integer()}

  @doc """
  Check entitlements before enrichment API call.

  Returns :allowed if the call is authorized, or {:denied, reason, http_status} if not.

  ## Denial Reasons
  - :no_subscription - 402 Payment Required
  - :subscription_expired - 402 Payment Required
  - :limit_exceeded - 403 Forbidden
  - :subscription_suspended - 403 Forbidden

  ## Examples

      iex> EntitlementEnforcer.check_enrichment_entitlement("workspace_123", :ip_info)
      :allowed

      iex> EntitlementEnforcer.check_enrichment_entitlement("workspace_expired", :ip_info)
      {:denied, :subscription_expired, 402}

      iex> EntitlementEnforcer.check_enrichment_entitlement("workspace_overlimit", :ip_info)
      {:denied, :limit_exceeded, 403}
  """
  @spec check_enrichment_entitlement(workspace_id(), enrichment_type()) :: enforcement_result()
  def check_enrichment_entitlement(workspace_id, enrichment_type) do
    Logger.debug("[EntitlementEnforcer] Checking entitlement",
      workspace_id: workspace_id,
      enrichment_type: enrichment_type
    )

    with :ok <- check_subscription_status(workspace_id),
         :ok <- check_usage_limits(workspace_id, enrichment_type) do
      Logger.info("[EntitlementEnforcer] Entitlement check passed",
        workspace_id: workspace_id,
        enrichment_type: enrichment_type
      )

      :allowed
    else
      {:error, reason, http_status} ->
        Logger.warning("[EntitlementEnforcer] Entitlement check failed",
          workspace_id: workspace_id,
          enrichment_type: enrichment_type,
          reason: reason,
          http_status: http_status
        )

        {:denied, reason, http_status}
    end
  end

  @doc """
  Enforce entitlements with automatic response generation.

  Returns {:ok, :proceed} if allowed, or {:error, response_map} if denied.
  Response map includes proper HTTP status and error message for API response.

  ## Examples

      iex> EntitlementEnforcer.enforce_with_response("workspace_123", :ip_info)
      {:ok, :proceed}

      iex> EntitlementEnforcer.enforce_with_response("workspace_expired", :ip_info)
      {:error, %{
        status: 402,
        error: "payment_required",
        message: "Active subscription required for enrichment services",
        details: %{
          reason: :subscription_expired,
          upgrade_url: "https://app.hawkeye.io/billing/upgrade"
        }
      }}
  """
  @spec enforce_with_response(workspace_id(), enrichment_type()) ::
          {:ok, :proceed} | {:error, map()}
  def enforce_with_response(workspace_id, enrichment_type) do
    case check_enrichment_entitlement(workspace_id, enrichment_type) do
      :allowed ->
        {:ok, :proceed}

      {:denied, reason, http_status} ->
        {:error, build_error_response(reason, http_status, workspace_id)}
    end
  end

  # Private Functions

  defp check_subscription_status(workspace_id) do
    # Check subscription status via Dodo
    # In production, this would make an API call to Dodo to verify subscription
    # For now, we'll use a simplified check based on workspace configuration

    case get_subscription_status(workspace_id) do
      {:ok, %{status: :active}} ->
        :ok

      {:ok, %{status: :trial}} ->
        # Trials are allowed
        :ok

      {:ok, %{status: :expired}} ->
        {:error, :subscription_expired, 402}

      {:ok, %{status: :suspended}} ->
        {:error, :subscription_suspended, 403}

      {:ok, %{status: :cancelled}} ->
        {:error, :subscription_cancelled, 402}

      {:error, :not_found} ->
        {:error, :no_subscription, 402}

      {:error, _reason} ->
        # On error checking subscription, deny by default (fail closed)
        Logger.error("[EntitlementEnforcer] Failed to verify subscription status",
          workspace_id: workspace_id
        )

        {:error, :subscription_check_failed, 503}
    end
  end

  defp check_usage_limits(workspace_id, _enrichment_type) do
    # Check current usage against plan limits
    year_month = Hawkeye.Billing.MonthlyUniqueVisitor.current_year_month()

    case Hawkeye.Billing.Entitlements.entitlement_status(workspace_id, year_month) do
      {:ok, :within_limit, _metadata} ->
        :ok

      {:warn, :limit_exceeded, metadata} ->
        # Hard enforcement - no grace period
        Logger.warning("[EntitlementEnforcer] Usage limit exceeded",
          workspace_id: workspace_id,
          used: metadata.used,
          limit: metadata.limit,
          exceeded_by: metadata.exceeded_by
        )

        {:error, :limit_exceeded, 403}

      {:error, reason} ->
        # On error checking limits, deny by default (fail closed)
        Logger.error("[EntitlementEnforcer] Failed to check usage limits",
          workspace_id: workspace_id,
          error: inspect(reason)
        )

        {:error, :usage_check_failed, 503}
    end
  end

  defp get_subscription_status(workspace_id) do
    # In production, this would call Dodo API to get real-time subscription status
    # For now, we'll check if there's any subscription data

    billing_module = :"Elixir.PrismaticWeb.Billing"

    if Code.ensure_loaded?(billing_module) do
      case apply(billing_module, :get_active_subscription_by_tenant_id, [workspace_id]) do
        {:ok, subscription} when not is_nil(subscription) ->
          # Determine status from subscription data
          status = determine_subscription_status(subscription)
          {:ok, %{status: status, subscription: subscription}}

        _ ->
          {:error, :not_found}
      end
    else
      # No billing module available - check for test/development mode
      if Application.get_env(:hawkeye, :allow_free_enrichment, false) do
        {:ok, %{status: :trial}}
      else
        {:error, :not_found}
      end
    end
  end

  defp determine_subscription_status(subscription) do
    cond do
      Map.get(subscription, :active, false) == true ->
        :active

      Map.get(subscription, :status) == "active" ->
        :active

      Map.get(subscription, :status) == "trialing" ->
        :trial

      Map.get(subscription, :status) == "cancelled" ->
        :cancelled

      Map.get(subscription, :status) == "past_due" ->
        :suspended

      true ->
        :expired
    end
  end

  defp build_error_response(reason, http_status, workspace_id) do
    base_response = %{
      status: http_status,
      error: error_code(reason),
      message: error_message(reason),
      details: %{
        reason: reason,
        workspace_id: workspace_id,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }

    # Add context-specific details
    case reason do
      :limit_exceeded ->
        Map.put(
          base_response,
          :details,
          Map.merge(base_response.details, %{
            upgrade_url: "#{base_url()}/billing/upgrade",
            support_email: "support@hawkeye.io"
          })
        )

      reason when reason in [:no_subscription, :subscription_expired, :subscription_cancelled] ->
        Map.put(
          base_response,
          :details,
          Map.merge(base_response.details, %{
            subscribe_url: "#{base_url()}/billing/subscribe",
            plans_url: "#{base_url()}/pricing"
          })
        )

      :subscription_suspended ->
        Map.put(
          base_response,
          :details,
          Map.merge(base_response.details, %{
            billing_url: "#{base_url()}/billing",
            support_email: "billing@hawkeye.io"
          })
        )

      _ ->
        base_response
    end
  end

  defp error_code(:no_subscription), do: "payment_required"
  defp error_code(:subscription_expired), do: "payment_required"
  defp error_code(:subscription_cancelled), do: "payment_required"
  defp error_code(:limit_exceeded), do: "forbidden"
  defp error_code(:subscription_suspended), do: "forbidden"
  defp error_code(:subscription_check_failed), do: "service_unavailable"
  defp error_code(:usage_check_failed), do: "service_unavailable"
  defp error_code(_), do: "error"

  defp error_message(:no_subscription), do: "Active subscription required for enrichment services"
  defp error_message(:subscription_expired), do: "Subscription expired - please renew to continue"
  defp error_message(:subscription_cancelled), do: "Subscription cancelled - please resubscribe"

  defp error_message(:limit_exceeded),
    do: "Monthly usage limit exceeded - please upgrade your plan"

  defp error_message(:subscription_suspended),
    do: "Subscription suspended - please update payment method"

  defp error_message(:subscription_check_failed), do: "Unable to verify subscription status"
  defp error_message(:usage_check_failed), do: "Unable to verify usage limits"
  defp error_message(_), do: "Entitlement check failed"

  defp base_url do
    Application.get_env(:hawkeye, :app_base_url, "https://app.hawkeye.io")
  end
end
