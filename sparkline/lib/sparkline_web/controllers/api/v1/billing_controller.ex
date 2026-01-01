defmodule SparklineWeb.Api.V1.BillingController do
  @moduledoc """
  API controller for billing operations.
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Sparkline.Billing

  alias SparklineWeb.Schemas.BillingApi.{
    UpdateSubscriptionRequest,
    SubscriptionResponse
  }

  alias SparklineWeb.Schemas.AuthApi.{
    ErrorResponse,
    MessageResponse
  }

  action_fallback SparklineWeb.FallbackController

  operation :subscription,
    summary: "Get current subscription",
    description: "Retrieve the current subscription for the workspace",
    responses: [
      ok: {"Subscription details", "application/json", SubscriptionResponse},
      not_found: {"No subscription found", "application/json", ErrorResponse},
      unauthorized: {"Not authenticated", "application/json", ErrorResponse}
    ],
    security: [%{"JwtAuth" => []}],
    tags: ["Billing"]

  @doc """
  Get current subscription for workspace.
  """
  def subscription(conn, _params) do
    workspace = conn.assigns[:current_workspace]

    case Billing.get_or_create_subscription(workspace) do
      {:ok, subscription} ->
        render(conn, "subscription.json", subscription: subscription)

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  operation :update_subscription,
    summary: "Update subscription plan",
    description: "Upgrade or downgrade subscription plan",
    request_body: {"Subscription update", "application/json", UpdateSubscriptionRequest},
    responses: [
      ok: {"Subscription updated", "application/json", SubscriptionResponse},
      not_found: {"Subscription not found", "application/json", ErrorResponse},
      unauthorized: {"Not authenticated", "application/json", ErrorResponse}
    ],
    security: [%{"JwtAuth" => []}],
    tags: ["Billing"]

  @doc """
  Upgrade or downgrade subscription plan.
  """
  def update_subscription(conn, %{"plan_id" => plan_id}) do
    workspace = conn.assigns[:current_workspace]

    with subscription when not is_nil(subscription) <- Billing.get_active_subscription(workspace),
         {:ok, updated} <- Billing.update_subscription(subscription, plan_id) do
      render(conn, "subscription.json", subscription: updated)
    else
      nil -> {:error, :not_found}
      error -> error
    end
  end

  operation :cancel_subscription,
    summary: "Cancel subscription",
    description: "Cancel the current subscription",
    parameters: [
      immediate: [
        in: :query,
        type: :boolean,
        description: "Cancel immediately or at end of period",
        required: false
      ],
      reason: [
        in: :query,
        type: :string,
        description: "Cancellation reason",
        required: false
      ]
    ],
    responses: [
      ok: {"Subscription cancelled", "application/json", MessageResponse},
      not_found: {"Subscription not found", "application/json", ErrorResponse},
      unauthorized: {"Not authenticated", "application/json", ErrorResponse}
    ],
    security: [%{"JwtAuth" => []}],
    tags: ["Billing"]

  @doc """
  Cancel subscription.
  """
  def cancel_subscription(conn, params) do
    workspace = conn.assigns[:current_workspace]
    immediate = params["immediate"] == "true"
    reason = params["reason"]

    with subscription when not is_nil(subscription) <- Billing.get_active_subscription(workspace),
         {:ok, canceled} <-
           Billing.cancel_subscription(subscription,
             immediate: immediate,
             reason: reason
           ) do
      render(conn, "subscription.json", subscription: canceled)
    else
      nil -> {:error, :not_found}
      error -> error
    end
  end

  @doc """
  Get usage summary for current billing period.
  """
  def usage(conn, params) do
    workspace = conn.assigns[:current_workspace]

    {start_date, end_date} = get_date_range(params)

    summary = Billing.get_usage_summary(workspace, start_date, end_date)

    json(conn, %{
      workspace_id: workspace.id,
      period: %{
        start: start_date,
        end: end_date
      },
      usage: summary
    })
  end

  @doc """
  Check quota status for a specific resource.
  """
  def check_quota(conn, %{"event_type" => event_type}) do
    workspace = conn.assigns[:current_workspace]

    case Billing.check_usage_quota(workspace, event_type) do
      {:ok, :within_quota, details} ->
        json(conn, %{
          status: "within_quota",
          details: details
        })

      {:error, :quota_exceeded, details} ->
        conn
        |> put_status(:payment_required)
        |> json(%{
          status: "quota_exceeded",
          details: details,
          upgrade_url: "/billing/upgrade"
        })

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List invoices for workspace.
  """
  def invoices(conn, params) do
    workspace = conn.assigns[:current_workspace]
    {start_date, end_date} = get_date_range(params)

    invoices = Billing.list_invoices(workspace, start_date, end_date)

    render(conn, "invoices.json", invoices: invoices)
  end

  @doc """
  Get specific invoice.
  """
  def invoice(conn, %{"id" => invoice_id}) do
    workspace = conn.assigns[:current_workspace]

    with {:ok, invoice} <- Sparkline.Billing.retrieve_invoice(invoice_id),
         true <- invoice.workspace_id == workspace.id do
      render(conn, "invoice.json", invoice: invoice)
    else
      false -> {:error, :forbidden}
      error -> error
    end
  end

  @doc """
  Generate billing reconciliation report.
  """
  def reconciliation_report(conn, params) do
    workspace = conn.assigns[:current_workspace]
    {start_date, end_date} = get_date_range(params)

    report = Billing.generate_reconciliation_report(workspace, start_date, end_date)

    json(conn, report)
  end

  @doc """
  List payment methods.
  """
  def payment_methods(conn, _params) do
    workspace = conn.assigns[:current_workspace]

    case Billing.list_payment_methods(workspace) do
      {:ok, methods} ->
        render(conn, "payment_methods.json", payment_methods: methods)

      error ->
        error
    end
  end

  @doc """
  Add a payment method.
  """
  def add_payment_method(conn, %{"payment_details" => payment_details}) do
    workspace = conn.assigns[:current_workspace]

    with {:ok, method} <- Billing.add_payment_method(workspace, payment_details) do
      render(conn, "payment_method.json", payment_method: method)
    end
  end

  @doc """
  Remove a payment method.
  """
  def remove_payment_method(conn, %{"id" => method_id}) do
    workspace = conn.assigns[:current_workspace]

    with method when not is_nil(method) <- get_workspace_payment_method(workspace, method_id),
         {:ok, _} <- Billing.remove_payment_method(method) do
      send_resp(conn, :no_content, "")
    else
      nil -> {:error, :not_found}
      error -> error
    end
  end

  @doc """
  Set default payment method.
  """
  def set_default_payment_method(conn, %{"id" => method_id}) do
    workspace = conn.assigns[:current_workspace]

    with method when not is_nil(method) <- get_workspace_payment_method(workspace, method_id),
         {:ok, updated} <- Billing.set_default_payment_method(workspace, method) do
      render(conn, "payment_method.json", payment_method: updated)
    else
      nil -> {:error, :not_found}
      error -> error
    end
  end

  @doc """
  Create checkout session for plan upgrade.
  """
  def create_checkout_session(conn, %{"plan_id" => plan_id} = params) do
    workspace = conn.assigns[:current_workspace]
    success_url = params["success_url"] || "#{base_url()}/billing/success"
    cancel_url = params["cancel_url"] || "#{base_url()}/billing/cancel"

    provider =
      Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

    case provider.create_checkout_session(workspace, plan_id, success_url, cancel_url) do
      {:ok, session} ->
        json(conn, %{
          session_id: session.id,
          url: session.url
        })

      error ->
        error
    end
  end

  @doc """
  Create customer portal session.
  """
  def create_portal_session(conn, params) do
    workspace = conn.assigns[:current_workspace]
    return_url = params["return_url"] || "#{base_url()}/dashboard"

    provider =
      Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

    case provider.create_portal_session(workspace, return_url) do
      {:ok, session} ->
        json(conn, %{
          session_id: session.id,
          url: session.url
        })

      error ->
        error
    end
  end

  @doc """
  Get available plans.
  """
  def plans(conn, _params) do
    provider =
      Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

    case provider.list_plans() do
      {:ok, plans} ->
        json(conn, %{plans: plans})

      error ->
        error
    end
  end

  # Private functions

  defp get_date_range(params) do
    end_date =
      case params["end_date"] do
        nil ->
          DateTime.utc_now()

        date_str ->
          case DateTime.from_iso8601(date_str) do
            {:ok, dt, _} -> dt
            _ -> DateTime.utc_now()
          end
      end

    start_date =
      case params["start_date"] do
        nil ->
          DateTime.add(end_date, -30, :day)

        date_str ->
          case DateTime.from_iso8601(date_str) do
            {:ok, dt, _} -> dt
            _ -> DateTime.add(end_date, -30, :day)
          end
      end

    {start_date, end_date}
  end

  defp get_workspace_payment_method(workspace, method_id) do
    Sparkline.Repo.get_by(
      Sparkline.Billing.PaymentMethod,
      id: method_id,
      workspace_id: workspace.id
    )
  end

  defp base_url do
    Application.get_env(:sparkline, SparklineWeb.Endpoint)[:url][:host]
  end
end
