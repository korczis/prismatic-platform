# TACH:PROPERTY_OK - LiveView module
defmodule PrismaticWeb.Billing.DashboardLive do
  @moduledoc """
  Billing dashboard LiveView showing subscription overview, usage metrics, and payment history.

  Features:
  - Current subscription details with tier/status
  - Usage analytics with progress bars and overage alerts
  - Invoice history with PDF downloads
  - Payment method management
  - Upgrade/downgrade options
  - Real-time usage updates via PubSub
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.ChartCanvas, only: [chart_canvas: 1]

  alias PrismaticWeb.Billing
  alias PrismaticWeb.Billing.Subscription

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
  def mount(_params, _session, socket) do
    _user = Map.get(socket.assigns, :current_user)
    tenant = Map.get(socket.assigns, :current_tenant)

    if connected?(socket) do
      # Subscribe to billing updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "billing:tenant:#{tenant.id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "usage:tenant:#{tenant.id}")
    end

    socket =
      socket
      |> assign(:page_title, "Billing & Usage")
      |> load_subscription_data(tenant)
      |> load_usage_data(tenant)
      |> load_invoice_data(tenant)
      |> load_payment_methods(tenant)

    {:ok, socket}
  rescue
    e ->
      Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")
      {:ok, assign(socket, :error, true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("upgrade_plan", %{"tier" => tier}, socket) do
    tenant = socket.assigns.current_tenant
    subscription = socket.assigns.subscription

    case Billing.upgrade_subscription(subscription, String.to_existing_atom(tier)) do
      {:ok, _updated_subscription} ->
        {:noreply,
         socket
         |> put_flash(:info, "Plan upgraded successfully!")
         |> load_subscription_data(tenant)}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to upgrade plan. Please try again.")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_subscription", _params, socket) do
    subscription = socket.assigns.subscription

    case Billing.cancel_subscription_at_period_end(subscription) do
      {:ok, _updated_subscription} ->
        {:noreply,
         socket
         |> put_flash(:info, "Subscription will be canceled at period end.")
         |> load_subscription_data(socket.assigns.current_tenant)}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to cancel subscription.")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("download_invoice", %{"invoice_id" => invoice_id}, socket) do
    # Redirect to Stripe hosted invoice PDF
    case find_invoice(socket.assigns.invoices, invoice_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Invoice not found")}

      invoice ->
        {:noreply, redirect(socket, external: invoice.invoice_pdf_url)}
    end
  end

  @impl true
  def handle_info({:usage_updated, usage_data}, socket) do
    {:noreply, assign(socket, :current_usage, usage_data)}
  end

  @impl true
  def handle_info({:subscription_updated, _subscription_data}, socket) do
    {:noreply, load_subscription_data(socket, socket.assigns.current_tenant)}
  end

  # Private functions

  defp load_subscription_data(socket, tenant) do
    case Billing.get_subscription_by_tenant(tenant.id) do
      {:ok, subscription} ->
        tier_config = Subscription.tier_config(subscription.tier)

        socket
        |> assign(:subscription, subscription)
        |> assign(:tier_config, tier_config)
        |> assign(:has_subscription, true)

      {:error, :not_found} ->
        socket
        |> assign(:subscription, nil)
        |> assign(:tier_config, nil)
        |> assign(:has_subscription, false)
    end
  end

  defp load_usage_data(socket, tenant) do
    current_usage = %{
      api_calls: get_current_usage(tenant.id, :api_calls),
      storage_gb: get_current_usage(tenant.id, :storage_bytes) / (1024 * 1024 * 1024),
      investigations: get_current_usage(tenant.id, :investigations_run),
      active_users: get_current_usage(tenant.id, :active_users)
    }

    assign(socket, :current_usage, current_usage)
  end

  defp load_invoice_data(socket, tenant) do
    invoices = Billing.list_invoices_by_tenant(tenant.id, limit: 12)
    assign(socket, :invoices, invoices)
  end

  defp load_payment_methods(socket, tenant) do
    payment_methods = Billing.list_payment_methods(tenant.id)
    assign(socket, :payment_methods, payment_methods)
  end

  defp get_current_usage(_tenant_id, usage_type) do
    # Query usage records for current billing period
    # For now, return mock data
    case usage_type do
      :api_calls -> 450
      :storage_bytes -> 2.3 * 1024 * 1024 * 1024
      :investigations_run -> 23
      :active_users -> 3
    end
  end

  defp find_invoice(invoices, invoice_id) do
    Enum.find(invoices, fn inv -> inv.id == invoice_id end)
  end

  # Template helper functions
  # (Removed unused helpers - will be added back when template needs them)
end
