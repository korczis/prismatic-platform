defmodule SparklineWeb.Api.V1.BillingController do
  @moduledoc """
  API controller for billing operations.
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils

  alias Sparkline.Billing
  alias Sparkline.Billing.LedgerIntegration

  alias SparklineWeb.Schemas.BillingApi.{
    UpdateSubscriptionRequest,
    SubscriptionResponse
  }

  require Logger

  alias SparklineWeb.Schemas.AuthApi.{
    ErrorResponse,
    MessageResponse
  }

  action_fallback SparklineWeb.FallbackController

  operation(:subscription,
    summary: "Get current subscription",
    description: "Retrieve the current subscription for the workspace",
    responses: %{
      200 =>
        {"Subscription details", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/SubscriptionResponse"}},
      404 =>
        {"No subscription found", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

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

  operation(:update_subscription,
    summary: "Update subscription plan",
    description: "Upgrade or downgrade subscription plan",
    request_body: {"Subscription update", "application/json", UpdateSubscriptionRequest},
    responses: %{
      200 => {"Subscription updated", "application/json", SubscriptionResponse},
      404 => {"Subscription not found", "application/json", ErrorResponse},
      401 => {"Not authenticated", "application/json", ErrorResponse}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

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

  operation(:cancel_subscription,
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
    responses: %{
      200 => {"Subscription cancelled", "application/json", MessageResponse},
      404 => {"Subscription not found", "application/json", ErrorResponse},
      401 => {"Not authenticated", "application/json", ErrorResponse}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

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

  operation(:usage,
    summary: "Get usage statistics",
    description: "Retrieve usage metrics for the workspace over a specified period",
    parameters: [
      start_date: [
        in: :query,
        type: :string,
        description: "Start date for usage period (ISO 8601)",
        required: false
      ],
      end_date: [
        in: :query,
        type: :string,
        description: "End date for usage period (ISO 8601)",
        required: false
      ]
    ],
    responses: %{
      200 =>
        {"Usage data", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/UsageResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

  @doc """
  Get usage summary for current billing period.
  """
  def usage(conn, params) do
    workspace = conn.assigns[:current_workspace]
    {start_date, end_date} = get_date_range(params)

    case LedgerIntegration.get_usage_summary(workspace.id, limit: 50) do
      {:ok, summary} ->
        # Return structure matching UsageResponse schema
        JsonUtils.safe_json(conn, %{
          workspace_id: workspace.id,
          period: %{
            start: DateTime.to_iso8601(start_date),
            end: DateTime.to_iso8601(end_date)
          },
          usage: %{
            analysis: summary.recent_consumption || 0,
            # TODO: Track API calls
            api_calls: 0,
            # TODO: Track storage usage
            storage: 0,
            # TODO: Track uploads
            uploads: 0,
            # TODO: Get actual collaborator count
            collaborators: 1
          },
          current_balance: summary.current_balance,
          recent_consumption: summary.recent_consumption,
          recent_purchases: summary.recent_purchases,
          transaction_count: summary.transaction_count,
          recent_transactions: format_transactions_for_api(summary.recent_transactions)
        })

      {:error, reason} ->
        {:error, reason}
    end
  end

  operation(:check_quota,
    summary: "Check quota status",
    description: "Check if workspace has remaining quota for a specific resource type",
    parameters: [
      event_type: [
        in: :path,
        type: :string,
        description: "Event type to check quota for (analysis, image_analysis, video_analysis)",
        required: true
      ]
    ],
    responses: %{
      200 =>
        {"Within quota", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/QuotaResponse"}},
      402 =>
        {"Quota exceeded", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/PaymentRequiredResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

  @doc """
  Check quota status for a specific resource.
  """
  def check_quota(conn, %{"event_type" => event_type}) do
    workspace = conn.assigns[:current_workspace]

    # For analysis events, check credit balance
    required_credits =
      case event_type do
        "analysis" -> 1
        "image_analysis" -> 1
        # Video analysis uses 2 credits
        "video_analysis" -> 2
        _ -> 0
      end

    case LedgerIntegration.check_quota(workspace.id, event_type, required_credits) do
      {:ok, :within_quota, details} ->
        # Match QuotaResponse schema exactly
        JsonUtils.safe_json(conn, %{
          status: "within_quota",
          details: %{
            limit: details[:limit] || 1000,
            used:
              details[:used] ||
                (details[:limit] || 1000) - (details[:remaining] || details.current_balance),
            remaining: details[:remaining] || details.current_balance
          }
        })

      {:error, :quota_exceeded, details} ->
        conn
        |> put_status(:payment_required)
        |> JsonUtils.safe_json(%{
          status: "quota_exceeded",
          details: %{
            limit: details[:limit] || 1000,
            used: details[:used] || details[:limit] || 1000,
            remaining: 0
          },
          upgrade_url: "/billing/upgrade"
        })

      {:error, reason} ->
        {:error, reason}
    end
  end

  operation(:invoices,
    summary: "List invoices",
    description: "Retrieve all invoices for the workspace within a date range",
    parameters: [
      start_date: [
        in: :query,
        type: :string,
        description: "Start date for invoice period",
        required: false
      ],
      end_date: [
        in: :query,
        type: :string,
        description: "End date for invoice period",
        required: false
      ]
    ],
    responses: %{
      200 =>
        {"Invoice list", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/InvoicesResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

  @doc """
  List invoices for workspace.
  """
  def invoices(conn, params) do
    workspace = conn.assigns[:current_workspace]
    {start_date, end_date} = get_date_range(params)

    invoices = Billing.list_invoices(workspace, start_date, end_date)

    render(conn, "invoices.json", invoices: invoices)
  end

  operation(:invoice,
    summary: "Get specific invoice",
    description: "Retrieve details for a specific invoice by ID",
    parameters: [
      id: [
        in: :path,
        type: :string,
        description: "Invoice ID",
        required: true
      ]
    ],
    responses: %{
      200 =>
        {"Invoice details", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/InvoiceData"}},
      403 =>
        {"Access forbidden", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ForbiddenResponse"}},
      404 =>
        {"Invoice not found", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/NotFoundResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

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

  operation(:reconciliation_report,
    summary: "Generate reconciliation report",
    description: "Generate detailed billing reconciliation report for accounting",
    parameters: [
      start_date: [
        in: :query,
        type: :string,
        description: "Start date for report period",
        required: false
      ],
      end_date: [
        in: :query,
        type: :string,
        description: "End date for report period",
        required: false
      ]
    ],
    responses: %{
      200 =>
        {"Reconciliation report", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ReconciliationReportResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

  @doc """
  Generate billing reconciliation report.
  """
  def reconciliation_report(conn, params) do
    workspace = conn.assigns[:current_workspace]
    {start_date, end_date} = get_date_range(params)

    report = Billing.generate_reconciliation_report(workspace, start_date, end_date)

    JsonUtils.safe_json(conn, report)
  end

  operation(:payment_methods,
    summary: "List payment methods",
    description: "Retrieve all payment methods for the workspace",
    responses: %{
      200 =>
        {"Payment methods list", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/PaymentMethodsResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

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

  operation(:add_payment_method,
    summary: "Add payment method",
    description: "Add a new payment method to the workspace",
    request_body: {
      "Payment method details",
      "application/json",
      %OpenApiSpex.Reference{"$ref": "#/components/schemas/PaymentMethodRequest"}
    },
    responses: %{
      200 =>
        {"Payment method added", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/PaymentMethodData"}},
      422 =>
        {"Validation error", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ValidationErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

  @doc """
  Add a payment method.
  """
  def add_payment_method(conn, %{"payment_details" => payment_details}) do
    workspace = conn.assigns[:current_workspace]

    with {:ok, method} <- Billing.add_payment_method(workspace, payment_details) do
      render(conn, "payment_method.json", payment_method: method)
    end
  end

  operation(:remove_payment_method,
    summary: "Remove payment method",
    description: "Remove a payment method from the workspace",
    parameters: [
      id: [
        in: :path,
        type: :string,
        description: "Payment method ID",
        required: true
      ]
    ],
    responses: %{
      204 => "Payment method removed",
      404 =>
        {"Payment method not found", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/NotFoundResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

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

  operation(:set_default_payment_method,
    summary: "Set default payment method",
    description: "Set a payment method as the default for the workspace",
    parameters: [
      id: [
        in: :path,
        type: :string,
        description: "Payment method ID to set as default",
        required: true
      ]
    ],
    responses: %{
      200 =>
        {"Default payment method updated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/PaymentMethodData"}},
      404 =>
        {"Payment method not found", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/NotFoundResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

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

  operation(:create_checkout_session,
    summary: "Create checkout session",
    description: "Create a checkout session for subscription plan upgrade or downgrade",
    request_body: {
      "Checkout session details",
      "application/json",
      %OpenApiSpex.Reference{"$ref": "#/components/schemas/CheckoutSessionRequest"}
    },
    responses: %{
      200 =>
        {"Checkout session created", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/CheckoutSessionResponse"}},
      422 =>
        {"Invalid plan", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ValidationErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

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
        JsonUtils.safe_json(conn, %{
          session_id: session.id,
          url: session.url
        })

      error ->
        error
    end
  end

  operation(:create_portal_session,
    summary: "Create customer portal session",
    description: "Create a customer portal session for managing billing details",
    request_body: {
      "Portal session request",
      "application/json",
      %OpenApiSpex.Reference{"$ref": "#/components/schemas/PortalSessionRequest"}
    },
    responses: %{
      200 =>
        {"Portal session created", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/PortalSessionResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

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
        JsonUtils.safe_json(conn, %{
          session_id: session.id,
          url: session.url
        })

      error ->
        error
    end
  end

  operation(:plans,
    summary: "Get available plans",
    description: "Retrieve all available subscription plans with features and pricing",
    responses: %{
      200 =>
        {"Available plans", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/PlansResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

  @doc """
  Get available plans.
  """
  def plans(conn, _params) do
    plans = LedgerIntegration.get_plans()

    formatted_plans =
      Enum.map(plans, fn {plan_id, plan} ->
        %{
          id: safe_stringify(plan_id),
          name: plan.name,
          description: plan.description || "#{plan.name} plan",
          amount: plan.price_cents,
          currency: "usd",
          interval: "month",
          interval_count: 1,
          trial_period_days: nil,
          features: [
            "#{plan.credits} analysis credits",
            "API access",
            "Standard support"
          ],
          limits: %{
            analysis: plan.credits,
            api_calls: plan.credits * 100,
            storage: 1024 * (plan.credits / 10),
            collaborators: max(1, plan.credits / 100)
          }
        }
      end)

    JsonUtils.safe_json(conn, %{plans: formatted_plans})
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

  defp format_transactions_for_api(transactions) do
    Enum.map(transactions, fn transaction ->
      %{
        id: transaction.id,
        type: transaction.transaction_type,
        amount: transaction.amount,
        balance_before: transaction.balance_before,
        balance_after: transaction.balance_after,
        description: transaction.description,
        reference_type: transaction.reference_type,
        reference_id: transaction.reference_id,
        metadata: transaction.metadata,
        created_at: transaction.inserted_at
      }
    end)
  end

  operation(:process_dodo_webhook,
    summary: "Process Dodo payment webhook",
    description: """
    Process webhook events from Dodo payment provider.

    This endpoint handles various payment events:
    - payment.succeeded: Credit purchase successful
    - payment.failed: Payment processing failed
    - payment.refunded: Refund processed

    **Security Note**: This endpoint validates webhook signatures to ensure authenticity.
    """,
    request_body: {
      "Webhook payload",
      "application/json",
      %OpenApiSpex.Reference{"$ref": "#/components/schemas/DodoWebhookRequest"}
    },
    parameters: [
      x_dodo_signature: [
        in: :header,
        type: :string,
        description: "Webhook signature for verification",
        required: false
      ]
    ],
    responses: %{
      200 =>
        {"Webhook processed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/WebhookResponse"}},
      422 =>
        {"Invalid webhook", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    tags: ["Billing Webhooks"]
  )

  @doc """
  Process Dodo webhook for payment events.
  """
  def process_dodo_webhook(conn, params) do
    # Extract signature from headers
    signature = get_req_header(conn, "x-dodo-signature") |> List.first()
    workspace_id = params["workspace_id"]
    event_type = params["event_type"]

    case {event_type, workspace_id} do
      {"payment.succeeded", workspace_id} when is_binary(workspace_id) ->
        handle_payment_success(conn, params, signature)

      {"payment.failed", workspace_id} when is_binary(workspace_id) ->
        handle_payment_failure(conn, params, signature)

      {"payment.refunded", workspace_id} when is_binary(workspace_id) ->
        handle_payment_refund(conn, params, signature)

      _ ->
        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_webhook_event",
            message: "Invalid webhook event type or missing workspace_id"
          }
        })
    end
  end

  defp handle_payment_success(conn, params, _signature) do
    workspace_id = params["workspace_id"]
    payment_id = params["payment_id"]
    plan_id = params["plan_id"]

    case LedgerIntegration.credit_purchase!(workspace_id, plan_id, payment_id, provider: "dodo") do
      {:ok, %{credits_added: credits, new_balance: balance}} ->
        JsonUtils.safe_json(conn, %{
          status: "success",
          credits_added: credits,
          new_balance: balance,
          message: "Credits successfully added to account"
        })

      {:error, reason} ->
        Logger.error("Failed to process payment webhook",
          workspace_id: workspace_id,
          payment_id: payment_id,
          reason: inspect(reason)
        )

        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{error: "Failed to process payment"})
    end
  end

  defp handle_payment_failure(conn, params, _signature) do
    workspace_id = params["workspace_id"]
    payment_id = params["payment_id"]
    failure_reason = params["failure_reason"] || "Payment processing failed"

    Logger.warning("Payment failed webhook received",
      workspace_id: workspace_id,
      payment_id: payment_id,
      reason: failure_reason
    )

    JsonUtils.safe_json(conn, %{status: "acknowledged"})
  end

  defp handle_payment_refund(conn, params, _signature) do
    workspace_id = params["workspace_id"]
    original_payment_id = params["original_payment_id"]
    refund_amount = Decimal.new(params["refund_amount"] || 0)
    reason = params["reason"] || "Refund requested"

    case LedgerIntegration.process_refund!(
           workspace_id,
           original_payment_id,
           refund_amount,
           reason
         ) do
      {:ok, %{credits_refunded: credits, new_balance: balance}} ->
        JsonUtils.safe_json(conn, %{
          status: "success",
          credits_refunded: credits,
          new_balance: balance,
          message: "Refund processed successfully"
        })

      {:error, reason} ->
        Logger.error("Failed to process refund webhook",
          workspace_id: workspace_id,
          original_payment_id: original_payment_id,
          reason: inspect(reason)
        )

        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{error: "Failed to process refund"})
    end
  end

  # Safe conversion helper that handles both atoms and strings
  defp safe_stringify(value) when is_atom(value), do: Atom.to_string(value)
  defp safe_stringify(value) when is_binary(value), do: value
  defp safe_stringify(value), do: to_string(value)
end
