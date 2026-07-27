defmodule PrismaticWeb.Billing.Analytics do
  @moduledoc """
  Billing analytics and reporting module.

  Provides comprehensive analytics for:
  - Revenue metrics (MRR, ARR, growth rate)
  - Subscription analytics (tier distribution, churn)
  - Usage analytics (API calls, storage, investigations)
  - Customer cohort analysis
  - Retention metrics

  All analytics are cached for performance and updated periodically.
  """

  import Ecto.Query

  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Repo

  require Logger

  @doc """
  Calculate Monthly Recurring Revenue (MRR).

  Returns MRR in cents from all active and trialing subscriptions.
  """
  @spec calculate_mrr() :: term()
  def calculate_mrr do
    query =
      from(s in Subscription,
        where: s.status in ["active", "trialing"],
        select: s.tier,
        limit: 10_000
      )

    subscriptions = Repo.all(query)

    total_mrr =
      subscriptions
      |> Enum.map(&tier_monthly_revenue/1)
      |> Enum.sum()

    {:ok, total_mrr}
  rescue
    e in [Postgrex.Error] ->
      if match?(%{postgres: %{code: :undefined_table}}, e) do
        Logger.debug("MRR skipped: subscriptions table not created")
        {:ok, 0}
      else
        Logger.error("Failed to calculate MRR: #{inspect(e)}")
        {:error, e}
      end

    error ->
      Logger.error("Failed to calculate MRR: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Calculate Annual Recurring Revenue (ARR).

  Returns ARR in cents (MRR * 12).
  """
  @spec calculate_arr() :: term()
  def calculate_arr do
    case calculate_mrr() do
      {:ok, mrr} -> {:ok, mrr * 12}
      error -> error
    end
  end

  @doc """
  Calculate MRR growth rate.

  Compares current month MRR to previous month.
  Returns percentage change.
  """
  @spec calculate_mrr_growth_rate() :: term()
  def calculate_mrr_growth_rate do
    with {:ok, current_mrr} <- calculate_mrr(),
         {:ok, previous_mrr} <- calculate_previous_month_mrr() do
      growth_rate =
        if previous_mrr > 0 do
          Float.round((current_mrr - previous_mrr) / previous_mrr * 100, 2)
        else
          0.0
        end

      {:ok, growth_rate}
    end

    # ZERO:RESCUE_OK - calculate_mrr/0 and calculate_previous_month_mrr/0 already
    # rescue+convert their own exceptions to {:error, _} tuples, so no known
    # exception type reliably reaches this boundary; kept as defense-in-depth.
  rescue
    error ->
      Logger.error("Failed to calculate MRR growth rate: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Calculate monthly churn rate.

  Returns percentage of subscriptions canceled in the last 30 days.
  """
  @spec calculate_churn_rate() :: term()
  def calculate_churn_rate do
    thirty_days_ago = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-30, :day)

    total_query =
      from(s in Subscription,
        where: s.inserted_at < ^thirty_days_ago,
        select: count(s.id)
      )

    churned_query =
      from(s in Subscription,
        where: s.status == "canceled",
        where: s.updated_at >= ^thirty_days_ago,
        select: count(s.id)
      )

    total = Repo.one(total_query) || 0
    churned = Repo.one(churned_query) || 0

    churn_rate =
      if total > 0 do
        Float.round(churned / total * 100, 2)
      else
        0.0
      end

    {:ok, churn_rate}
    # Repo.one/1 checkout+execution can raise the adapter's connection/query errors.
  rescue
    error in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.error("Failed to calculate churn rate: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Get subscription distribution by tier.

  Returns map of tier => count for all active subscriptions.
  """
  @spec subscription_distribution_by_tier() :: term()
  def subscription_distribution_by_tier do
    query =
      from(s in Subscription,
        where: s.status in ["active", "trialing"],
        group_by: s.tier,
        select: {s.tier, count(s.id)}
      )

    distribution = query |> limit(1000) |> Repo.all() |> Map.new()

    {:ok, distribution}
    # Repo.all/1 checkout+execution can raise the adapter's connection/query errors.
  rescue
    error in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.error("Failed to get subscription distribution: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Get subscription growth over time.

  Returns list of {date, count} tuples for the last N days.
  """
  @spec subscription_growth(term()) :: term()
  def subscription_growth(days \\ 30) do
    start_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days, :day)

    query =
      from(s in Subscription,
        where: s.inserted_at >= ^start_date,
        where: s.status in ["active", "trialing"],
        select: %{
          date: fragment("DATE(?)", s.inserted_at),
          count: count(s.id)
        },
        group_by: fragment("DATE(?)", s.inserted_at),
        order_by: [asc: fragment("DATE(?)", s.inserted_at)]
      )

    growth_data = query |> limit(1000) |> Repo.all()

    {:ok, growth_data}
    # Repo.all/1 checkout+execution can raise the adapter's connection/query errors.
  rescue
    error in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.error("Failed to get subscription growth: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Get customer lifetime value (LTV) estimate.

  Calculates average LTV based on average subscription duration and MRR.
  """
  @spec calculate_customer_ltv() :: term()
  def calculate_customer_ltv do
    with {:ok, avg_mrr_per_customer} <- calculate_average_mrr_per_customer(),
         {:ok, avg_customer_lifetime_months} <- calculate_average_customer_lifetime() do
      ltv = avg_mrr_per_customer * avg_customer_lifetime_months

      {:ok, Float.round(ltv, 2)}
    end

    # calculate_average_mrr_per_customer/0 issues its own Repo.one/1 (adapter
    # errors) and can divide by a zero customer_count (ArithmeticError) when
    # there are no active/trialing subscriptions; neither is rescued locally.
  rescue
    error in [Postgrex.Error, DBConnection.ConnectionError, ArithmeticError] ->
      Logger.error("Failed to calculate customer LTV: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Get comprehensive analytics dashboard data.

  Returns all key metrics in a single call for dashboard rendering.
  """
  @spec get_dashboard_analytics() :: {:ok, term()} | {:error, term()}
  def get_dashboard_analytics do
    %{
      revenue: %{
        mrr: get_metric(:mrr),
        arr: get_metric(:arr),
        growth_rate: get_metric(:mrr_growth_rate)
      },
      subscriptions: %{
        total_active: count_active_subscriptions(),
        total_trialing: count_trialing_subscriptions(),
        distribution: get_metric(:tier_distribution),
        growth: get_metric(:subscription_growth)
      },
      customer_metrics: %{
        churn_rate: get_metric(:churn_rate),
        ltv: get_metric(:customer_ltv)
      },
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  @doc """
  Export billing data to CSV format.

  Returns CSV string with subscription data.
  """
  @spec export_to_csv(term()) :: term()
  def export_to_csv(opts \\ []) do
    days = Keyword.get(opts, :days, 30)
    start_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days, :day)

    query =
      from(s in Subscription,
        where: s.inserted_at >= ^start_date,
        order_by: [desc: s.inserted_at],
        limit: 10_000
      )

    subscriptions = Repo.all(query)

    headers = [
      "ID",
      "Tier",
      "Status",
      "Billing Interval",
      "Stripe Customer ID",
      "Current Period Start",
      "Current Period End",
      "Investigations Limit",
      "Users Limit",
      "API Enabled",
      "Created At"
    ]

    rows =
      Enum.map(subscriptions, fn sub ->
        [
          sub.id,
          sub.tier,
          sub.status,
          sub.billing_interval,
          sub.stripe_customer_id,
          format_datetime(sub.current_period_start),
          format_datetime(sub.current_period_end),
          sub.investigations_limit,
          sub.users_limit,
          sub.api_enabled,
          format_datetime(sub.inserted_at)
        ]
      end)

    csv_content = Enum.map_join([headers | rows], "\n", &Enum.join(&1, ","))

    {:ok, csv_content}
    # Repo.all/1 checkout+execution can raise the adapter's connection/query errors.
  rescue
    error in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.error("Failed to export to CSV: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Export billing analytics to JSON format.
  """
  @spec export_to_json() :: term()
  def export_to_json do
    analytics = get_dashboard_analytics()

    case Jason.encode(analytics, pretty: true) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, reason}
    end

    # ZERO:RESCUE_OK - get_dashboard_analytics/0 metrics already swallow their
    # own exceptions into {:error, _}/safe defaults, and Jason.encode/2 (non-bang)
    # never raises; no known exception type reaches this boundary reliably.
  rescue
    error ->
      Logger.error("Failed to export to JSON: #{inspect(error)}")
      {:error, error}
  end

  # Private Functions

  defp tier_monthly_revenue(tier) do
    case tier do
      "starter" -> 2900
      "professional" -> 9900
      "enterprise" -> 29_900
      _ -> 0
    end
  end

  defp calculate_previous_month_mrr do
    # Calculate MRR from 30 days ago by querying historical subscriptions
    thirty_days_ago = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-30, :day)

    query =
      from(s in Subscription,
        where: s.inserted_at <= ^thirty_days_ago,
        where: s.status in ["active", "trialing"],
        select: s.tier,
        limit: 10_000
      )

    subscriptions = Repo.all(query)

    total_mrr =
      subscriptions
      |> Enum.map(&tier_monthly_revenue/1)
      |> Enum.sum()

    {:ok, total_mrr}
    # Repo.all/1 checkout+execution can raise the adapter's connection/query errors.
  rescue
    error in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.error("Failed to calculate previous month MRR: #{inspect(error)}")
      {:error, error}
  end

  defp calculate_average_mrr_per_customer do
    query =
      from(s in Subscription,
        where: s.status in ["active", "trialing"],
        select: count(s.id)
      )

    customer_count = Repo.one(query) || 1

    case calculate_mrr() do
      {:ok, total_mrr} -> {:ok, total_mrr / customer_count}
      error -> error
    end
  end

  defp calculate_average_customer_lifetime do
    # Calculate average customer lifetime from actual subscription data
    query =
      from(s in Subscription,
        where: s.status == "canceled",
        where: not is_nil(s.inserted_at),
        where: not is_nil(s.updated_at),
        select: fragment("EXTRACT(EPOCH FROM (? - ?))", s.updated_at, s.inserted_at)
      )

    lifetimes_seconds = query |> limit(10_000) |> Repo.all()

    if Enum.empty?(lifetimes_seconds) do
      # Fallback to industry average if no canceled subscriptions yet
      {:ok, 12.0}
    else
      # Calculate average lifetime in months
      avg_lifetime_seconds = Enum.sum(lifetimes_seconds) / length(lifetimes_seconds)
      avg_lifetime_months = avg_lifetime_seconds / (30 * 24 * 60 * 60)
      {:ok, Float.round(avg_lifetime_months, 1)}
    end

    # Repo.all/1 checkout+execution can raise the adapter's connection/query errors.
  rescue
    error in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.error("Failed to calculate average customer lifetime: #{inspect(error)}")
      {:ok, 12.0}
  end

  defp count_active_subscriptions do
    query =
      from(s in Subscription,
        where: s.status == "active",
        select: count(s.id)
      )

    Repo.one(query) || 0
    # Repo.one/1 checkout+execution can raise the adapter's connection/query errors.
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.warning("#{__MODULE__}.count_active_subscriptions/0 failed: #{Exception.message(e)}")
      0
  end

  defp count_trialing_subscriptions do
    query =
      from(s in Subscription,
        where: s.status == "trialing",
        select: count(s.id)
      )

    Repo.one(query) || 0
    # Repo.one/1 checkout+execution can raise the adapter's connection/query errors.
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.warning("#{__MODULE__}.count_trialing_subscriptions/0 failed: #{Exception.message(e)}")
      0
  end

  defp get_metric(metric_name) do
    case metric_name do
      :mrr ->
        case calculate_mrr() do
          {:ok, value} -> value
          _error -> 0
        end

      :arr ->
        case calculate_arr() do
          {:ok, value} -> value
          _error -> 0
        end

      :mrr_growth_rate ->
        case calculate_mrr_growth_rate() do
          {:ok, value} -> value
          _error -> 0.0
        end

      :churn_rate ->
        case calculate_churn_rate() do
          {:ok, value} -> value
          _error -> 0.0
        end

      :customer_ltv ->
        case calculate_customer_ltv() do
          {:ok, value} -> value
          _error -> 0.0
        end

      :tier_distribution ->
        case subscription_distribution_by_tier() do
          {:ok, value} -> value
          _error -> %{}
        end

      :subscription_growth ->
        case subscription_growth(30) do
          {:ok, value} -> value
          _error -> []
        end

      _ ->
        nil
    end
  end

  defp format_datetime(nil), do: ""

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_datetime(_), do: ""
end
