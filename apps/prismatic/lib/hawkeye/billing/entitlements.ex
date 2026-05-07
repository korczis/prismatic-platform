defmodule Hawkeye.Billing.Entitlements do
  @moduledoc """
  Provider-agnostic entitlements engine for HAWKEYE billing limits.

  Implements soft-limit checking based on subscription tiers with the following guarantees:
  - NEVER blocks ingestion or tracking
  - NEVER drops events
  - NEVER mutates billing state automatically
  - Billing integrity > monetization pressure

  ## Subscription Tiers

  - **Starter**: 2,000 visitors / month
  - **Pro**: 20,000 visitors / month
  - **Business**: 80,000 visitors / month

  ## Entitlement Status

  - `{:ok, :within_limit, metadata}` - Usage within allowed limits
  - `{:warn, :limit_exceeded, metadata}` - Soft limit exceeded, tracking continues
  - `{:error, reason}` - System error (billing queries, etc.)

  ## Design Philosophy

  This engine is advisory only - it provides usage information and emits
  warnings but NEVER interferes with core visitor tracking functionality.
  Business logic for handling limits (upgrade prompts, feature flags) is
  handled elsewhere.

  ## Integration Points

  - Subscription tiers from existing billing infrastructure
  - Usage data from UsageTracker
  - PubSub events for UI notifications (TASK D.5)
  - Feature flags for optional enrichment disabling

  ## Examples

      # Check current entitlement status
      {:ok, :within_limit, %{used: 1500, limit: 2000}} =
        Entitlements.entitlement_status(workspace_id)

      # Exceeded but tracking continues
      {:warn, :limit_exceeded, %{used: 2100, limit: 2000}} =
        Entitlements.entitlement_status(workspace_id)

  """

  alias Hawkeye.Billing.LimitEvents
  alias Hawkeye.Billing.UsageTracker

  # Optional billing dependency - module may not exist
  # Use string-based module name to avoid compile-time warning
  @billing_module :"Elixir.PrismaticWeb.Billing"

  require Logger

  @type workspace_id :: binary()
  @type year_month :: String.t()
  @type entitlement_status :: :within_limit | :limit_exceeded
  @type status_result ::
          {:ok, entitlement_status(), map()}
          | {:warn, entitlement_status(), map()}
          | {:error, term()}

  # Subscription tier limits (visitors per month)
  @tier_limits %{
    "starter" => 2_000,
    "pro" => 20_000,
    "business" => 80_000,
    # Future-proofing
    "enterprise" => 100_000,
    # Default fallback
    nil => 2_000
  }

  @doc """
  Gets entitlement status for a workspace in the specified month.

  Returns usage information and limit status without affecting any
  core functionality. This is purely advisory information.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace
  - year_month: Optional YYYY-MM string (defaults to current month)

  ## Returns

  - `{:ok, :within_limit, metadata}` - Under the limit, all good
  - `{:warn, :limit_exceeded, metadata}` - Over limit, but tracking continues
  - `{:error, reason}` - System error retrieving data

  ## Metadata Structure

      %{
        used: 1500,           # Current unique visitors this month
        limit: 2000,          # Monthly limit based on subscription
        remaining: 500,       # Visitors remaining (0 if exceeded)
        tier: "starter",      # Subscription tier
        year_month: "2025-12", # Billing period
        workspace_id: "...",  # Workspace UUID
        percentage_used: 75.0, # Percentage of limit used
        exceeded_by: 0        # How much over limit (0 if under)
      }

  ## Examples

      # Within limits
      {:ok, :within_limit, %{used: 1500, limit: 2000, remaining: 500}} =
        Entitlements.entitlement_status(workspace_id)

      # Exceeded but tracking continues
      {:warn, :limit_exceeded, %{used: 2100, limit: 2000, exceeded_by: 100}} =
        Entitlements.entitlement_status(workspace_id)

  """
  @spec entitlement_status(workspace_id(), year_month() | nil) :: status_result()
  def entitlement_status(workspace_id, year_month \\ nil) do
    year_month = year_month || Hawkeye.Billing.MonthlyUniqueVisitor.current_year_month()

    Logger.debug("[Entitlements] Checking entitlement status",
      workspace_id: workspace_id,
      year_month: year_month
    )

    with {:ok, usage_data} <- UsageTracker.remaining_visitors(workspace_id, year_month),
         {:ok, tier} <- get_subscription_tier(workspace_id) do
      limit = get_tier_limit(tier)
      used = usage_data.used
      remaining = max(0, limit - used)
      exceeded_by = max(0, used - limit)
      percentage_used = if limit > 0, do: (used / limit * 100) |> Float.round(1), else: 0.0

      metadata = %{
        used: used,
        limit: limit,
        remaining: remaining,
        tier: tier,
        year_month: year_month,
        workspace_id: workspace_id,
        percentage_used: percentage_used,
        exceeded_by: exceeded_by
      }

      if used > limit do
        Logger.warning("[Entitlements] Soft limit exceeded",
          workspace_id: workspace_id,
          tier: tier,
          used: used,
          limit: limit,
          exceeded_by: exceeded_by
        )

        # Emit PubSub event for limit exceeded
        LimitEvents.emit_limit_exceeded(workspace_id, :visitors, metadata)

        {:warn, :limit_exceeded, metadata}
      else
        Logger.debug("[Entitlements] Within entitlement limits",
          workspace_id: workspace_id,
          tier: tier,
          used: used,
          limit: limit,
          remaining: remaining
        )

        {:ok, :within_limit, metadata}
      end
    else
      {:error, reason} = error ->
        Logger.error("[Entitlements] Error checking entitlement status",
          error: inspect(reason),
          workspace_id: workspace_id,
          year_month: year_month
        )

        error
    end
  end

  @doc """
  Gets the tier limit for visitor tracking.

  Maps subscription tiers to monthly visitor limits based on business rules.
  Returns sensible defaults for unknown or missing tiers.

  ## Parameters

  - tier: String subscription tier name

  ## Returns

  - Integer monthly visitor limit

  ## Examples

      iex> Entitlements.get_tier_limit("starter")
      2000

      iex> Entitlements.get_tier_limit("pro")
      20000

      iex> Entitlements.get_tier_limit(nil)
      2000

  """
  @spec get_tier_limit(String.t() | nil) :: non_neg_integer()
  def get_tier_limit(tier) do
    Map.get(@tier_limits, tier, @tier_limits[nil])
  end

  @doc """
  Lists all available subscription tiers and their limits.

  Useful for upgrade prompts and billing configuration.

  ## Returns

  - Map of tier names to visitor limits

  ## Examples

      iex> Entitlements.list_tier_limits()
      %{
        "starter" => 2000,
        "pro" => 20000,
        "business" => 80000
      }

  """
  @spec list_tier_limits() :: map()
  def list_tier_limits do
    @tier_limits
    # Remove default fallback from public API
    |> Map.delete(nil)
  end

  @doc """
  Checks if a workspace is approaching their visitor limit.

  Useful for proactive upgrade prompts before limits are exceeded.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace
  - threshold_percentage: Warning threshold (default 80%)
  - year_month: Optional YYYY-MM string (defaults to current month)

  ## Returns

  - `{:ok, :approaching_limit, metadata}` - Near the limit
  - `{:ok, :within_safe_range, metadata}` - Plenty of capacity
  - `{:ok, :limit_exceeded, metadata}` - Already over limit
  - `{:error, reason}` - System error

  ## Examples

      # 80% of limit reached
      {:ok, :approaching_limit, %{percentage_used: 85.0}} =
        Entitlements.approaching_limit?(workspace_id)

      # Well under limit
      {:ok, :within_safe_range, %{percentage_used: 45.0}} =
        Entitlements.approaching_limit?(workspace_id)

  """
  @spec approaching_limit?(workspace_id(), float(), year_month() | nil) :: status_result()
  def approaching_limit?(workspace_id, threshold_percentage \\ 80.0, year_month \\ nil) do
    case entitlement_status(workspace_id, year_month) do
      {:warn, :limit_exceeded, metadata} ->
        # Already exceeded - propagate the status
        {:ok, :limit_exceeded, metadata}

      {:ok, :within_limit, metadata} ->
        percentage = metadata.percentage_used

        if percentage >= threshold_percentage do
          Logger.info("[Entitlements] Workspace approaching visitor limit",
            workspace_id: workspace_id,
            percentage_used: percentage,
            threshold: threshold_percentage
          )

          # Emit PubSub event for approaching limit
          LimitEvents.emit_approaching_limit(workspace_id, :visitors, metadata)

          {:ok, :approaching_limit, metadata}
        else
          {:ok, :within_safe_range, metadata}
        end

      {:error, _reason} = error ->
        error
    end
  end

  # Private helper functions

  defp get_subscription_tier(workspace_id) do
    # In the current system, workspace_id maps to tenant_id in subscriptions
    # We need to find the active subscription for this tenant

    Logger.debug("[Entitlements] Looking up subscription tier",
      workspace_id: workspace_id
    )

    billing_result =
      if Code.ensure_loaded?(@billing_module) do
        apply(@billing_module, :get_active_subscription_by_tenant_id, [workspace_id])
      else
        # Fallback when billing module is not available
        {:ok, %{subscription: :stub, active: true, tier: :free}}
      end

    case billing_result do
      {:ok, subscription} ->
        # Handle stub format safely
        tier = Map.get(subscription, :tier, :free)

        Logger.debug("[Entitlements] Found subscription tier",
          workspace_id: workspace_id,
          tier: tier
        )

        {:ok, tier}

        # Note: Billing.get_active_subscription_by_tenant_id/1 always returns {:ok, subscription} - error clauses removed
    end
  rescue
    error in [RuntimeError, ArgumentError, Ecto.QueryError, DBConnection.ConnectionError] ->
      Logger.error("[Entitlements] Exception retrieving subscription tier",
        error: inspect(error),
        workspace_id: workspace_id
      )

      # Graceful fallback to default tier
      {:ok, nil}
  end
end
