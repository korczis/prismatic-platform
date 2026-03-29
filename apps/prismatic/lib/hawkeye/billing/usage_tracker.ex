defmodule Hawkeye.Billing.UsageTracker do
  @moduledoc """
  Provider-agnostic usage tracking API for monthly unique visitor billing.

  Implements strict idempotent tracking with database-enforced uniqueness
  to ensure billing correctness. Designed for safety over speed.

  ## Core API

  - `track_unique_visitor/3` - Idempotent visitor tracking
  - `monthly_usage/2` - Get current month usage
  - `remaining_visitors/2` - Calculate remaining quota

  ## Design Principles

  1. **Billing Safety**: DB uniqueness constraints prevent double-counting
  2. **Idempotence**: Concurrent calls are safe and consistent
  3. **No ETS Caching**: Correctness over speed (as per requirements)
  4. **Month Rollover**: Automatic handling of month boundaries
  5. **Provider Agnostic**: Works regardless of payment provider

  ## Visitor Key (CRITICAL BILLING DECISION)

  Canonical visitor key: `visitor_id` from VisitorSession
  - Source: Prismatic.VisitorIntelligence.VisitorSession.visitor_id
  - Type: Binary UUID (stable, not IP-based)
  - Persistence: SHA256 hashed for privacy
  - Guarantee: Same visitor + same month = counted once

  ## Usage Examples

      # Track visitor (idempotent)
      {:ok, usage} = UsageTracker.track_unique_visitor(
        workspace_id,
        visitor_id,
        DateTime.utc_now()
      )

      # Get current usage
      {:ok, count} = UsageTracker.monthly_usage(workspace_id)

      # Check remaining quota
      {:ok, %{used: 1500, limit: 2000, remaining: 500}} =
        UsageTracker.remaining_visitors(workspace_id)

  """

  alias Hawkeye.Billing.MonthlyUniqueVisitor
  alias Prismatic.Repo

  import Ecto.Query
  require Logger

  @type workspace_id :: binary()
  @type visitor_id :: binary() | String.t()
  @type year_month :: String.t()
  @type usage_result :: {:ok, non_neg_integer()} | {:error, term()}
  @type tracking_result :: {:ok, :tracked | :already_tracked} | {:error, term()}
  @type remaining_result :: {:ok, map()} | {:error, term()}

  @doc """
  Tracks a unique visitor for billing purposes.

  This function is fully idempotent and concurrent-safe:
  - Same visitor in same month will only be counted once
  - Concurrent calls will not cause double-counting
  - Database uniqueness constraint provides final safety

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace (tenant)
  - visitor_id: Binary UUID from VisitorSession.visitor_id
  - datetime: When the visitor was seen (defaults to now)

  ## Returns

  - `{:ok, :tracked}` - Visitor newly tracked
  - `{:ok, :already_tracked}` - Visitor already counted this month
  - `{:error, reason}` - Database or validation error

  ## Examples

      {:ok, :tracked} = UsageTracker.track_unique_visitor(
        "workspace-123",
        "visitor-456",
        ~U[2025-12-24 15:30:00Z]
      )

      # Second call is idempotent
      {:ok, :already_tracked} = UsageTracker.track_unique_visitor(
        "workspace-123",
        "visitor-456",
        ~U[2025-12-24 16:00:00Z]
      )

  """
  @spec track_unique_visitor(workspace_id(), visitor_id(), DateTime.t()) :: tracking_result()
  def track_unique_visitor(workspace_id, visitor_id, datetime \\ DateTime.utc_now()) do
    Logger.debug("[UsageTracker] Tracking unique visitor",
      workspace_id: workspace_id,
      visitor_hash: hash_for_logging(visitor_id),
      year_month: MonthlyUniqueVisitor.format_year_month(datetime)
    )

    year_month = MonthlyUniqueVisitor.format_year_month(datetime)
    visitor_hash = MonthlyUniqueVisitor.hash_visitor_id(visitor_id)

    attrs = %{
      workspace_id: workspace_id,
      year_month: year_month,
      visitor_hash: visitor_hash,
      first_seen_at: datetime,
      last_seen_at: datetime
    }

    case Repo.insert(%MonthlyUniqueVisitor{}, attrs) do
      {:ok, _record} ->
        Logger.info("[UsageTracker] New unique visitor tracked",
          workspace_id: workspace_id,
          year_month: year_month
        )

        {:ok, :tracked}

      {:error, %Ecto.Changeset{errors: errors}} ->
        case has_uniqueness_violation?(errors) do
          true ->
            # Visitor already exists - update last_seen_at
            update_last_seen(workspace_id, year_month, visitor_hash, datetime)

            Logger.debug("[UsageTracker] Visitor already tracked this month",
              workspace_id: workspace_id,
              year_month: year_month
            )

            {:ok, :already_tracked}

          false ->
            Logger.error("[UsageTracker] Validation error tracking visitor",
              errors: errors,
              workspace_id: workspace_id
            )

            {:error, {:validation_failed, errors}}
        end

      {:error, reason} ->
        Logger.error("[UsageTracker] Database error tracking visitor",
          error: inspect(reason),
          workspace_id: workspace_id
        )

        {:error, reason}
    end
  end

  @doc """
  Gets monthly usage count for a workspace.

  Returns the number of unique visitors tracked in the specified month.
  If no year_month is provided, uses current month.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace
  - year_month: Optional YYYY-MM string (defaults to current month)

  ## Returns

  - `{:ok, count}` - Number of unique visitors this month
  - `{:error, reason}` - Database error

  ## Examples

      # Current month usage
      {:ok, 1500} = UsageTracker.monthly_usage("workspace-123")

      # Specific month usage
      {:ok, 2000} = UsageTracker.monthly_usage("workspace-123", "2025-11")

  """
  @spec monthly_usage(workspace_id(), year_month() | nil) :: usage_result()
  def monthly_usage(workspace_id, year_month \\ nil) do
    year_month = year_month || MonthlyUniqueVisitor.current_year_month()

    Logger.debug("[UsageTracker] Getting monthly usage",
      workspace_id: workspace_id,
      year_month: year_month
    )

    try do
      count =
        from(muv in MonthlyUniqueVisitor,
          where: muv.workspace_id == ^workspace_id and muv.year_month == ^year_month,
          select: count(muv.id)
        )
        |> Repo.one()

      Logger.debug("[UsageTracker] Monthly usage retrieved",
        workspace_id: workspace_id,
        year_month: year_month,
        count: count
      )

      {:ok, count}
    rescue
      error in [RuntimeError, ArgumentError, Ecto.QueryError, DBConnection.ConnectionError] ->
        Logger.error("[UsageTracker] Error getting monthly usage",
          error: inspect(error),
          workspace_id: workspace_id,
          year_month: year_month
        )

        {:error, error}
    end
  end

  @doc """
  Calculates remaining visitor quota for a workspace.

  Requires integration with entitlements system to determine limits.
  For now, returns usage info and relies on external limit calculation.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace
  - year_month: Optional YYYY-MM string (defaults to current month)

  ## Returns

  - `{:ok, %{used: count, limit: limit, remaining: remaining}}` - Quota info
  - `{:error, reason}` - Database or entitlements error

  ## Examples

      {:ok, %{used: 1500, limit: 2000, remaining: 500}} =
        UsageTracker.remaining_visitors("workspace-123")

  Note: This function will integrate with entitlements engine in TASK D.4
  """
  @spec remaining_visitors(workspace_id(), year_month() | nil) :: remaining_result()
  def remaining_visitors(workspace_id, year_month \\ nil) do
    year_month = year_month || MonthlyUniqueVisitor.current_year_month()

    with {:ok, used} <- monthly_usage(workspace_id, year_month),
         {:ok, limit} <- get_workspace_visitor_limit(workspace_id) do
      remaining = max(0, limit - used)

      result = %{
        used: used,
        limit: limit,
        remaining: remaining,
        year_month: year_month,
        workspace_id: workspace_id
      }

      Logger.debug("[UsageTracker] Visitor quota calculated",
        workspace_id: workspace_id,
        year_month: year_month,
        used: used,
        limit: limit,
        remaining: remaining
      )

      {:ok, result}
    end
  end

  # Private helper functions

  defp has_uniqueness_violation?(errors) do
    Enum.any?(errors, fn
      {_field,
       {_message, [constraint: :unique, constraint_name: "unique_visitor_per_workspace_month"]}} ->
        true

      _ ->
        false
    end)
  end

  defp update_last_seen(workspace_id, year_month, visitor_hash, datetime) do
    from(muv in MonthlyUniqueVisitor,
      where:
        muv.workspace_id == ^workspace_id and
          muv.year_month == ^year_month and
          muv.visitor_hash == ^visitor_hash
    )
    |> Repo.update_all(set: [last_seen_at: datetime, updated_at: DateTime.utc_now()])
  end

  defp get_workspace_visitor_limit(_workspace_id) do
    # Entitlements integration: awaiting TASK D.4 for subscription tier-based limits
    # Returns default limit until entitlements engine is available

    Logger.debug("[UsageTracker] Using default visitor limit (entitlements not yet integrated)")

    # Default starter plan limit
    {:ok, 2000}
  end

  defp hash_for_logging(visitor_id) do
    # Return first 8 chars of hash for logging (privacy-preserving debugging)
    visitor_id
    |> MonthlyUniqueVisitor.hash_visitor_id()
    |> String.slice(0, 8)
  end
end
