defmodule PrismaticWeb.Billing.TelemetryReporter do
  @moduledoc """
  Telemetry reporter for billing metrics.

  Emits telemetry events for:
  - Webhook processing (success/failure, latency)
  - Email notifications (sent/failed)
  - Subscription state changes
  - Usage metering events
  - Revenue metrics

  Integrates with Phoenix.Telemetry for monitoring dashboards.
  """

  use GenServer

  require Logger

  @report_interval to_timeout(minute: 5)

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Report a billing event to telemetry.
  """
  @spec report_event(term(), term(), term()) :: term()
  def report_event(event_name, measurements, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic_web, :billing | event_name],
      measurements,
      metadata
    )
  end

  # Server Callbacks

  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("Starting Billing TelemetryReporter")

    # Attach telemetry handlers
    attach_handlers()

    # Schedule periodic metric reporting
    Process.send_after(self(), :report_metrics, @report_interval)

    {:ok, %{last_report: nil, event_count: 0}}
  end

  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:report_metrics, state) do
    Logger.debug("Reporting billing metrics")

    # Emit aggregate metrics
    emit_aggregate_metrics()

    # Schedule next report
    Process.send_after(self(), :report_metrics, @report_interval)

    {:noreply, %{state | last_report: DateTime.truncate(DateTime.utc_now(), :second)}}
  end

  # Private Functions

  defp attach_handlers do
    # Stripe webhook telemetry
    :telemetry.attach(
      "billing-webhook-handler",
      [:prismatic_web, :billing, :webhook, :processed],
      &__MODULE__.handle_webhook_event/4,
      nil
    )

    # Email notification telemetry
    :telemetry.attach(
      "billing-email-handler",
      [:prismatic_web, :billing, :email, :sent],
      &__MODULE__.handle_email_event/4,
      nil
    )

    # Subscription telemetry
    :telemetry.attach(
      "billing-subscription-handler",
      [:prismatic_web, :billing, :subscription, :updated],
      &__MODULE__.handle_subscription_event/4,
      nil
    )

    Logger.info("Billing telemetry handlers attached")
  end

  @doc false
  def handle_webhook_event(event_name, measurements, metadata, _config) do
    Logger.debug("Webhook event",
      event: event_name,
      duration_ms: measurements.duration,
      stripe_event_type: Map.get(metadata, :stripe_event_type)
    )

    # Increment counters for Prometheus/StatsD
    # Future: Send to monitoring system
  end

  @doc false
  def handle_email_event(event_name, _measurements, metadata, _config) do
    Logger.debug("Email event",
      event: event_name,
      email_type: Map.get(metadata, :email_type),
      recipient: Map.get(metadata, :recipient)
    )
  end

  @doc false
  def handle_subscription_event(event_name, _measurements, metadata, _config) do
    Logger.debug("Subscription event",
      event: event_name,
      subscription_id: Map.get(metadata, :subscription_id),
      status: Map.get(metadata, :status)
    )
  end

  defp emit_aggregate_metrics do
    # Emit revenue metrics
    report_event(
      [:revenue, :mrr],
      %{value: calculate_mrr()},
      %{currency: "USD"}
    )

    # Emit subscription counts by tier
    subscription_counts = count_subscriptions_by_tier()

    Enum.each(subscription_counts, fn {tier, count} ->
      report_event(
        [:subscriptions, :count],
        %{value: count},
        %{tier: tier}
      )
    end)

    # Emit churn rate
    report_event(
      [:churn, :rate],
      %{value: calculate_churn_rate()},
      %{period: "monthly"}
    )
  end

  defp calculate_mrr do
    # Calculate Monthly Recurring Revenue
    # For now, return mock value
    # Future: Query subscriptions and sum monthly amounts
    0.0
  end

  defp count_subscriptions_by_tier do
    import Ecto.Query

    alias PrismaticWeb.Billing
    alias PrismaticWeb.Repo

    query =
      from(s in Billing.Subscription,
        where: s.status in ["active", "trialing"],
        group_by: s.tier,
        select: {s.tier, count(s.id)}
      )

    query |> limit(1000) |> Repo.all() |> Map.new()
  rescue
    _error ->
      %{}
  end

  defp calculate_churn_rate do
    # Calculate monthly churn rate
    # For now, return mock value
    # Future: Track cancellations vs active subscriptions
    0.0
  end
end
