defmodule PrismaticWeb.Billing.AnalyticsLive do
  @moduledoc """
  LiveView for billing analytics dashboard.

  Displays comprehensive billing metrics including:
  - Revenue metrics (MRR, ARR, growth)
  - Subscription analytics
  - Customer metrics
  - Usage trends
  - Export functionality
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Billing.Analytics

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to billing updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "billing:analytics")

      # Schedule periodic refresh every 5 minutes
      Process.send_after(self(), :refresh_analytics, to_timeout(minute: 5))
    end

    socket =
      socket
      |> assign(:page_title, "Billing Analytics")
      |> assign(:loading, true)
      |> load_analytics()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply, load_analytics(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_csv", _params, socket) do
    case Analytics.export_to_csv(days: 30) do
      {:ok, csv_content} ->
        # Trigger download via JavaScript
        {:noreply,
         push_event(socket, "download", %{
           filename: "billing_export_#{Date.utc_today()}.csv",
           content: csv_content,
           mime_type: "text/csv"
         })}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Export failed: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_json", _params, socket) do
    case Analytics.export_to_json() do
      {:ok, json_content} ->
        {:noreply,
         push_event(socket, "download", %{
           filename: "billing_analytics_#{Date.utc_today()}.json",
           content: json_content,
           mime_type: "application/json"
         })}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Export failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_info(:refresh_analytics, socket) do
    # Schedule next refresh
    Process.send_after(self(), :refresh_analytics, to_timeout(minute: 5))

    {:noreply, load_analytics(socket)}
  end

  @impl true
  def handle_info({:analytics_updated, _data}, socket) do
    {:noreply, load_analytics(socket)}
  end

  # Private Functions

  defp load_analytics(socket) do
    analytics = Analytics.get_dashboard_analytics()

    socket
    |> assign(:loading, false)
    |> assign(:analytics, analytics)
    |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp format_currency(cents) when is_integer(cents) do
    dollars = cents / 100
    "$#{:erlang.float_to_binary(dollars, decimals: 2)}"
  end

  defp format_currency(_), do: "$0.00"

  defp format_percentage(value) when is_float(value) or is_integer(value) do
    "#{:erlang.float_to_binary(value * 1.0, decimals: 2)}%"
  end

  defp format_percentage(_), do: "0.00%"
end
