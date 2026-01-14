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
    tags: ["Invoices"]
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
    tags: ["Invoices"]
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
    tags: ["Payments"]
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
    tags: ["Payments"]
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
    tags: ["Payments"]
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
    tags: ["Payments"]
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
    tags: ["Payments"]
  )

  @doc """
  Create checkout session for plan upgrade.
  """
  def create_checkout_session(conn, %{"package_id" => package_id} = params) do
    workspace = conn.assigns[:current_workspace]
    success_url = params["success_url"] || "#{base_url()}/billing/success"
    cancel_url = params["cancel_url"] || "#{base_url()}/billing/cancel"

    # Validate package_id using ProductMapping
    alias Sparkline.Billing.Providers.Dodo.ProductMapping

    case ProductMapping.get_package_details(package_id) do
      nil ->
        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_package",
            message: "Invalid package identifier",
            details: %{
              available_packages: ["starter", "pro"],
              requested_package: package_id
            }
          }
        })

      package_details ->
        provider =
          Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

        case provider.create_checkout_session(workspace, package_id, success_url, cancel_url) do
          {:ok, session} ->
            # CRITICAL: Pass through checkout URL exactly as returned by Dodo API
            # Never construct URLs manually - use verbatim from provider response
            checkout_url = session["checkout_url"] || session["url"] || session.url
            session_id = session["id"] || session.id

            JsonUtils.safe_json(conn, %{
              checkout_url: checkout_url,
              session_id: session_id,
              product_id: package_details.product_id,
              package_id: package_id,
              credits: package_details.credits,
              price_cents: decimal_to_integer(Decimal.mult(package_details.price, 100))
            })

          error ->
            error
        end
    end
  end

  # Handle old parameter name for backward compatibility
  def create_checkout_session(conn, %{"plan_id" => plan_id} = params) do
    # Forward to the new parameter name
    create_checkout_session(conn, Map.put(params, "package_id", plan_id))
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
    tags: ["Payments"]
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
    tags: ["Webhooks"]
  )

  @doc """
  Process Dodo webhook for payment events.
  """
  def process_dodo_webhook(conn, params) do
    # Get raw body for signature verification
    raw_body = conn.assigns[:raw_body]


    # If raw body is missing, try to reconstruct it (FALLBACK ONLY)
    raw_body = if is_nil(raw_body) do
      Jason.encode!(params)
    else
      raw_body
    end

    # Collect all webhook-related headers
    headers = extract_webhook_headers(conn)

    # Use the Dodo provider's webhook verification which follows official spec
    provider = Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

    # Verify webhook signature before processing
    with :ok <- provider.verify_webhook_signature(raw_body, headers),
         :ok <- validate_webhook_payload(params) do
      process_verified_webhook(conn, params)
    else
      {:error, reason} when reason in [:invalid_signature, :timestamp_too_old, :timestamp_from_future] ->
        Logger.warning("Dodo webhook signature verification failed",
          reason: reason,
          webhook_id: headers["webhook-id"],
          event_type: params["event_type"]
        )

        conn
        |> put_status(:unauthorized)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_signature",
            message: "Webhook signature verification failed: #{reason}"
          }
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_webhook",
            message: "Invalid webhook payload: #{reason}"
          }
        })
    end
  end

  # Extract all webhook-related headers from connection
  defp extract_webhook_headers(conn) do
    # Get all headers and convert to a map with lowercase keys
    conn.req_headers
    |> Enum.reduce(%{}, fn {key, value}, acc ->
      Map.put(acc, String.downcase(key), value)
    end)
  end


  defp validate_webhook_payload(params) do
    # Real Dodo webhook structure has "type" as event_type
    # and "payment_id" nested in "data"
    event_type = params["type"] || params["event_type"]  # Support both formats
    data = params["data"] || %{}
    payment_id = data["payment_id"] || params["payment_id"]  # Check nested or flat structure

    cond do
      is_nil(event_type) ->
        {:error, "missing required field: type (event type)"}

      is_nil(payment_id) ->
        {:error, "missing required field: data.payment_id"}

      true ->
        :ok
    end
  end

  defp process_verified_webhook(conn, params) do
    # Map Dodo webhook structure to our expected format
    event_type = params["type"] || params["event_type"]
    data = params["data"] || %{}
    payment_id = data["payment_id"] || params["payment_id"]

    # Normalize params to include mapped fields for handlers
    normalized_params = Map.merge(params, %{
      "event_type" => event_type,
      "payment_id" => payment_id
    })

    case event_type do
      "payment.succeeded" ->
        handle_payment_success(conn, normalized_params)

      "payment.failed" ->
        handle_payment_failure(conn, normalized_params)

      "payment.refunded" ->
        handle_payment_refund(conn, normalized_params)

      _ ->
        # Log unknown event types but return success to acknowledge receipt
        Logger.info("Received unknown Dodo webhook event",
          event_type: event_type,
          payment_id: payment_id
        )

        JsonUtils.safe_json(conn, %{
          status: "acknowledged",
          message: "Event type not handled: #{event_type}"
        })
    end
  end

  defp handle_payment_success(conn, params) do
    # Extract from both normalized params and nested data structure
    data = params["data"] || %{}

    # Support both test format (direct fields) and production format (nested in data)
    payment_id = params["payment_id"] || data["payment_id"]

    # Extract product_id - try multiple locations for compatibility
    # 1. Direct product_id (test format)
    # 2. From product_cart in data (production Dodo format)
    # 3. From data.product_id (fallback)
    product_cart = data["product_cart"] || []
    product_id = cond do
      # Test format: direct product_id field
      params["product_id"] && params["product_id"] != "" ->
        params["product_id"]

      # Production format: product_cart array
      match?([%{"product_id" => pid} | _] when not is_nil(pid) and pid != "", product_cart) ->
        hd(product_cart)["product_id"]

      # Fallback: check data.product_id
      data["product_id"] && data["product_id"] != "" ->
        data["product_id"]

      true ->
        nil
    end

    # Early return if critical fields are missing
    cond do
      is_nil(payment_id) ->
        Logger.info("Dodo webhook missing payment_id")
        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "missing_payment_id",
            message: "payment_id is required"
          }
        })

      is_nil(product_id) or product_id == "" ->
        Logger.info("Dodo webhook missing or invalid product_id",
          payment_id_present: not is_nil(payment_id),
          product_cart_empty: Enum.empty?(product_cart)
        )
        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "missing_product_id",
            message: "product_id is required"
          }
        })

      true ->
        # Continue with normal processing
        customer_id = data["customer_id"] || params["customer_id"] || params["workspace_id"]
        metadata = data["metadata"] || params["metadata"] || %{}

        Logger.info("Processing Dodo webhook",
          event_type: "payment.succeeded",
          payment_id_present: not is_nil(payment_id),
          product_id_present: not is_nil(product_id)
        )

        # Use product_id to look up package_id and credits using database
        provider = get_webhook_provider()
        environment = get_webhook_environment()
        alias Sparkline.Billing.ProviderProductMapping

        with mapping when not is_nil(mapping) <-
               ProviderProductMapping.get_by_product_id(product_id, provider, environment),
             package_id <- mapping.internal_package_id,
             package_details <- %{
               package_id: package_id,
               credits: mapping.credits,
               price_cents: mapping.price_cents,
               currency: mapping.currency
             },
             workspace_id when not is_nil(workspace_id) <-
               metadata["workspace_id"] || customer_id,
             {:ok, result} <-
               apply_credits_with_idempotency(workspace_id, package_id, payment_id, package_details) do

          Logger.info("Dodo payment webhook processed successfully",
            workspace_id: workspace_id,
            payment_id: payment_id,
            package_id: package_id,
            credits_added: result.credits_added
          )

          JsonUtils.safe_json(conn, %{
            status: "success",
            credits_added: decimal_to_integer(result.credits_added),
            new_balance: decimal_to_integer(result.new_balance),
            message: "Credits successfully added to account"
          })
        else
          nil ->
            Logger.error("Failed to process payment webhook - invalid product mapping",
              product_id: product_id,
              payment_id: payment_id
            )

            conn
            |> put_status(:unprocessable_entity)
            |> JsonUtils.safe_json(%{
              error: %{
                code: "invalid_product",
                message: "Unknown product_id: #{product_id}"
              }
            })

          {:error, :already_processed} ->
            # Payment already processed (idempotency check)
            Logger.info("Duplicate webhook ignored (idempotency check)",
              payment_id: payment_id
            )

            JsonUtils.safe_json(conn, %{
              status: "already_processed",
              message: "Payment already credited"
            })

          {:error, reason} ->
            Logger.error("Failed to process payment webhook",
              payment_id: payment_id,
              reason: inspect(reason)
            )

            conn
            |> put_status(:unprocessable_entity)
            |> JsonUtils.safe_json(%{
              error: %{
                code: "processing_failed",
                message: "Failed to process payment"
              }
            })
        end
    end
  end

  defp apply_credits_with_idempotency(workspace_id, package_id, payment_id, _package_details) do
    # Check if this payment has already been processed
    case check_payment_processed(payment_id) do
      true ->
        {:error, :already_processed}

      false ->
        # Apply credits using the ledger system with idempotency key
        result = LedgerIntegration.credit_purchase!(
          workspace_id,
          package_id,  # LedgerIntegration now handles string conversion
          payment_id,
          provider: "dodo"
        )

        # Record payment as processed (handled by LedgerIntegration via idempotency_key)
        # The payment_id is recorded in the metadata.reference_id field

        result
    end
  end

  defp check_payment_processed(payment_id) do
    # Check if payment_id exists in credit transactions
    import Ecto.Query

    query = from ct in Sparkline.Billing.Schemas.CreditTransaction,
            where: ct.reference_id == ^payment_id and ct.transaction_type == "credit",
            limit: 1

    case Sparkline.Repo.one(query) do
      nil -> false
      _ -> true
    end
  end

  defp handle_payment_failure(conn, params) do
    data = params["data"] || %{}
    payment_id = params["payment_id"] || data["payment_id"]
    workspace_id = data["workspace_id"] || data["customer_id"] || params["workspace_id"] || params["customer_id"]
    failure_reason = data["failure_reason"] || params["failure_reason"] || "Payment processing failed"

    Logger.warning("Payment failed webhook received",
      workspace_id: workspace_id,
      payment_id: payment_id,
      reason: failure_reason
    )

    # Record the failure in audit log if workspace is known
    if workspace_id do
      case Sparkline.Repo.get(Sparkline.Workspace.Workspace, workspace_id) do
        nil -> :ok
        workspace ->
          Billing.create_audit_log(workspace, "payment.failed", %{
            payment_id: payment_id,
            reason: failure_reason
          })
      end
    end

    JsonUtils.safe_json(conn, %{
      status: "acknowledged",
      message: "Payment failure recorded"
    })
  end

  defp handle_payment_refund(conn, params) do
    data = params["data"] || %{}
    payment_id = params["payment_id"] || data["payment_id"]
    original_payment_id = data["original_payment_id"] || params["original_payment_id"] || payment_id
    workspace_id = data["workspace_id"] || data["customer_id"] || params["workspace_id"] || params["customer_id"]
    refund_amount_cents = data["amount_cents"] || data["refund_amount_cents"] || params["amount_cents"] || params["refund_amount_cents"]
    metadata = data["metadata"] || params["metadata"] || %{}

    # Convert cents to credits based on original purchase
    # Look up the original payment to determine the credit amount
    credits_to_refund = calculate_refund_credits(original_payment_id, refund_amount_cents)

    if workspace_id && credits_to_refund > 0 do
      reason = params["reason"] || metadata["reason"] || "Refund requested"

      case LedgerIntegration.process_refund!(
             workspace_id,
             original_payment_id,
             Decimal.new(credits_to_refund),
             reason
           ) do
        {:ok, %{credits_refunded: credits, new_balance: balance}} ->
          Logger.info("Refund processed successfully",
            workspace_id: workspace_id,
            original_payment_id: original_payment_id,
            credits_refunded: credits
          )

          JsonUtils.safe_json(conn, %{
            status: "success",
            credits_refunded: decimal_to_integer(credits),
            new_balance: decimal_to_integer(balance),
            message: "Refund processed successfully"
          })

        {:error, error_reason} ->
          Logger.error("Failed to process refund webhook: #{inspect(error_reason)}",
            workspace_id: workspace_id,
            original_payment_id: original_payment_id,
            reason: inspect(error_reason)
          )

          conn
          |> put_status(:unprocessable_entity)
          |> JsonUtils.safe_json(%{
            error: %{
              code: "refund_failed",
              message: "Failed to process refund"
            }
          })
      end
    else
      Logger.warning("Refund webhook missing required data",
        workspace_id: workspace_id,
        original_payment_id: original_payment_id,
        credits_to_refund: credits_to_refund
      )

      JsonUtils.safe_json(conn, %{
        status: "acknowledged",
        message: "Refund acknowledged but not processed (missing data)"
      })
    end
  end

  defp calculate_refund_credits(original_payment_id, refund_amount_cents) do
    # Look up the original transaction to determine credit ratio
    import Ecto.Query

    query = from ct in Sparkline.Billing.Schemas.CreditTransaction,
            where: ct.reference_id == ^original_payment_id,
            where: ct.transaction_type == "credit",
            limit: 1

    case Sparkline.Repo.one(query) do
      nil ->
        # Can't find original payment, calculate based on standard rates
        # Assuming $10 = 6 credits (starter), use that ratio as fallback
        if refund_amount_cents do
          div(refund_amount_cents * 6, 1000)  # 1000 cents = 6 credits
        else
          0
        end

      transaction ->
        # Found original transaction, use the same credit amount
        # This assumes full refund; for partial refunds we'd need the original amount
        Decimal.to_integer(transaction.amount)
    end
  end

  # Safe conversion helper that handles both atoms and strings
  defp safe_stringify(value) when is_atom(value), do: Atom.to_string(value)
  defp safe_stringify(value) when is_binary(value), do: value
  defp safe_stringify(value), do: to_string(value)

  # Helper to convert Decimal to integer safely
  defp decimal_to_integer(%Decimal{} = decimal) do
    decimal |> Decimal.round(0) |> Decimal.to_integer()
  end

  defp decimal_to_integer(value) when is_integer(value), do: value

  defp decimal_to_integer(value) when is_float(value), do: round(value)

  defp decimal_to_integer(_), do: 0

  # Helper functions for webhook processing
  defp get_webhook_provider do
    Application.get_env(:sparkline, :billing_provider_name, "dodo")
  end

  defp get_webhook_environment do
    config = Application.get_env(:sparkline, :dodo, [])
    case config[:environment] do
      :production -> "production"
      :sandbox -> "sandbox"
      _ -> "test"
    end
  end
end
