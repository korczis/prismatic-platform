defmodule Sparkline.BusinessMetrics do
  @moduledoc """
  Business Dashboard metrics implementation for Phase 1.

  Provides purchase-based business metrics as specified in the Phase 1 Lock document.
  All queries respect UTC timezone and focus exclusively on Phase 1 metrics.

  Phase 1 Metrics:
  - Registrations: Today's, Yesterday's, 7-Day Count
  - Packages: Distribution by subscription_plan, Workspaces with First Paid Purchase Today
  - Workspace Usage: Daily Active, Weekly Active, Zero-Usage (7d)
  - Risk Signal: Paid Workspaces with Credit Balance > 5 and Zero Usage (7d)
  """

  import Ecto.Query
  alias Sparkline.Analysis.Analysis
  alias Sparkline.Auth.User
  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace

  @doc """
  Returns all Phase 1 business metrics.

  ## Returns
    A map containing:
    - registration_metrics: Today's, Yesterday's, 7-Day registrations
    - package_metrics: Package distribution and first paid purchase today
    - usage_metrics: Daily active, weekly active, zero-usage workspaces
    - risk_metrics: Paid workspaces with balance > 5 and no usage
  """
  @spec get_dashboard_metrics() :: map()
  def get_dashboard_metrics do
    %{
      registration_metrics: get_registration_metrics(),
      package_metrics: get_package_metrics(),
      usage_metrics: get_usage_metrics(),
      risk_metrics: get_risk_metrics()
    }
  end

  # ========================================
  # Registration Metrics
  # ========================================

  @doc """
  Returns registration metrics: today, yesterday, and 7-day count.
  """
  @spec get_registration_metrics() :: map()
  def get_registration_metrics do
    now = DateTime.utc_now()
    today_start = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000], "Etc/UTC")
    yesterday_start = DateTime.add(today_start, -1, :day)
    seven_days_ago = DateTime.add(today_start, -7, :day)

    %{
      todays_registrations: count_registrations(today_start, now),
      yesterdays_registrations: count_registrations(yesterday_start, today_start),
      seven_day_registration_count: count_registrations(seven_days_ago, now)
    }
  end

  @doc """
  Counts registrations (user insertions) within a time range.
  """
  @spec count_registrations(DateTime.t(), DateTime.t()) :: non_neg_integer()
  def count_registrations(from_datetime, to_datetime) do
    User
    |> where([u], u.inserted_at >= ^from_datetime and u.inserted_at < ^to_datetime)
    |> Repo.aggregate(:count, :id)
  end

  # ========================================
  # Package Metrics
  # ========================================

  @doc """
  Returns package metrics: distribution and first paid purchase today.
  """
  @spec get_package_metrics() :: map()
  def get_package_metrics do
    %{
      package_distribution: get_package_distribution(),
      workspaces_with_first_paid_purchase_today: count_first_paid_purchase_today()
    }
  end

  @doc """
  Returns distribution of workspaces by subscription_plan.
  """
  @spec get_package_distribution() :: list(map())
  def get_package_distribution do
    Workspace
    |> where([w], is_nil(w.archived_at))
    |> group_by([w], w.subscription_plan)
    |> select([w], %{
      subscription_plan: w.subscription_plan,
      count: count(w.id)
    })
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Counts workspaces with their first paid purchase today.
  A paid purchase is a PaymentIntent with status "credited".
  """
  @spec count_first_paid_purchase_today() :: non_neg_integer()
  def count_first_paid_purchase_today do
    today_start = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000], "Etc/UTC")
    tomorrow_start = DateTime.add(today_start, 1, :day)

    # Find workspaces that had their FIRST credited payment intent today
    subquery =
      PaymentIntent
      |> where([pi], pi.status == "credited")
      |> group_by([pi], pi.workspace_id)
      |> having(
        [pi],
        min(pi.inserted_at) >= ^today_start and min(pi.inserted_at) < ^tomorrow_start
      )
      |> select([pi], pi.workspace_id)

    subquery
    |> limit(10_000)
    |> Repo.all()
    |> length()
  end

  # ========================================
  # Workspace Usage Metrics
  # ========================================

  @doc """
  Returns workspace usage metrics.
  """
  @spec get_usage_metrics() :: map()
  def get_usage_metrics do
    %{
      daily_active_workspaces: count_daily_active_workspaces(),
      weekly_active_workspaces: count_weekly_active_workspaces(),
      zero_usage_workspaces_7d: count_zero_usage_workspaces()
    }
  end

  @doc """
  Counts workspaces with at least one analysis today.
  """
  @spec count_daily_active_workspaces() :: non_neg_integer()
  def count_daily_active_workspaces do
    today_start = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000], "Etc/UTC")

    Analysis
    |> where([a], a.inserted_at >= ^today_start)
    |> distinct([a], a.workspace_id)
    |> Repo.aggregate(:count, :workspace_id)
  end

  @doc """
  Counts workspaces with at least one analysis in the past 7 days.
  """
  @spec count_weekly_active_workspaces() :: non_neg_integer()
  def count_weekly_active_workspaces do
    seven_days_ago = DateTime.add(DateTime.utc_now(), -7, :day)

    Analysis
    |> where([a], a.inserted_at >= ^seven_days_ago)
    |> distinct([a], a.workspace_id)
    |> Repo.aggregate(:count, :workspace_id)
  end

  @doc """
  Counts workspaces with zero analyses in the past 7 days.
  """
  @spec count_zero_usage_workspaces() :: non_neg_integer()
  def count_zero_usage_workspaces do
    seven_days_ago = DateTime.add(DateTime.utc_now(), -7, :day)

    # Workspaces WITH activity in past 7 days
    active_workspace_ids =
      Analysis
      |> where([a], a.inserted_at >= ^seven_days_ago)
      |> distinct([a], a.workspace_id)
      |> select([a], a.workspace_id)
      |> limit(10_000)
      |> Repo.all()

    # Total non-archived workspaces MINUS active ones
    Workspace
    |> where([w], is_nil(w.archived_at))
    |> where([w], w.id not in ^active_workspace_ids)
    |> Repo.aggregate(:count, :id)
  end

  # ========================================
  # Risk Metrics
  # ========================================

  @doc """
  Returns risk metrics for paid workspaces.
  """
  @spec get_risk_metrics() :: map()
  def get_risk_metrics do
    %{
      paid_workspaces_with_balance_and_no_usage: count_risky_paid_workspaces()
    }
  end

  @doc """
  Counts paid workspaces with credit balance > 5 and zero usage in past 7 days.

  A paid workspace is one with at least one credited PaymentIntent.
  Credit balance is calculated as sum of credited payments.
  """
  @spec count_risky_paid_workspaces() :: non_neg_integer()
  def count_risky_paid_workspaces do
    seven_days_ago = DateTime.add(DateTime.utc_now(), -7, :day)

    # Step 1: Find workspaces with activity in past 7 days
    active_workspace_ids =
      Analysis
      |> where([a], a.inserted_at >= ^seven_days_ago)
      |> distinct([a], a.workspace_id)
      |> select([a], a.workspace_id)
      |> limit(10_000)
      |> Repo.all()

    # Step 2: Find paid workspaces with balance > 5 and NO activity
    PaymentIntent
    |> where([pi], pi.status == "credited")
    |> where([pi], pi.workspace_id not in ^active_workspace_ids)
    |> group_by([pi], pi.workspace_id)
    |> having([pi], sum(pi.credits) > 5)
    |> select([pi], pi.workspace_id)
    |> Repo.all()
    |> length()
  end
end
