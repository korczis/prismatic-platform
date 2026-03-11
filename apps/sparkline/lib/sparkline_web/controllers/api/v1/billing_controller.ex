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
            # Usage tracking: awaiting usage aggregation service integration
            api_calls: 0,
            storage: 0,
            uploads: 0,
            # Collaborator count: awaiting workspace membership query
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

  operation(:purchases,
    summary: "Get recent purchases",
    description: "Retrieve recent credit purchases for the workspace",
    parameters: [
      limit: [
        in: :query,
        type: :integer,
        description: "Maximum number of purchases to return (1-100, default: 10)",
        example: 10,
        required: false
      ],
      cursor: [
        in: :query,
        type: :string,
        description: "Cursor for pagination (opaque string)",
        required: false
      ]
    ],
    responses: %{
      200 =>
        {"Purchase history", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/PurchasesResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}},
      422 =>
        {"Invalid parameters", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing"]
  )

  @doc """
  Get recent credit purchases for the workspace.

  Returns purchases from PaymentIntent, ordered by most recent first.
  Supports cursor-based pagination for large result sets.
  """
  def purchases(conn, params) do
    workspace = conn.assigns[:current_workspace]

    # Guard against missing workspace
    if is_nil(workspace) do
      {:error, :unauthorized, "Workspace not found or not authorized"}
    else
      with {:ok, validated_params} <- validate_purchases_params(params),
           {:ok, purchases, next_cursor} <- get_workspace_purchases(workspace, validated_params) do
        JsonUtils.safe_json(conn, %{
          workspace_id: workspace.id,
          purchases: purchases,
          pagination: %{
            has_more: next_cursor != nil,
            next_cursor: next_cursor
          }
        })
      else
        {:error, :invalid_limit} ->
          {:error, :bad_request, "limit must be between 1 and 100"}

        {:error, :invalid_cursor} ->
          {:error, :bad_request, "invalid cursor format"}

        {:error, reason} ->
          {:error, reason}
      end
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
            limit: Map.get(details, :limit, 1000),
            used:
              details[:used] ||
                (Map.get(details, :limit, 1000)) - (details[:remaining] || details.current_balance),
            remaining: details[:remaining] || details.current_balance
          }
        })

      {:error, :quota_exceeded, details} ->
        conn
        |> put_status(:payment_required)
        |> JsonUtils.safe_json(%{
          status: "quota_exceeded",
          details: %{
            limit: Map.get(details, :limit, 1000),
            used: details[:used] || Map.get(details, :limit, 1000),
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
    alias Sparkline.Billing.PaymentIntent
    alias Sparkline.Auth.Guardian

    case ProductMapping.get_package_details(package_id) do
      {:error, :product_mapping_not_found} ->
        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "product_mapping_not_found",
            message:
              "No product mapping found for package '#{package_id}' in current environment",
            details: %{package_id: package_id}
          }
        })

      {:error, :database_unavailable} ->
        conn
        |> put_status(:service_unavailable)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "database_unavailable",
            message: "Product mapping database is not available",
            details: %{package_id: package_id}
          }
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_product_configuration",
            message: "Invalid product configuration: #{reason}",
            details: %{package_id: package_id, reason: reason}
          }
        })

      {:ok, package_details} ->
        provider =
          Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

        case provider.create_checkout_session(workspace, package_id, success_url, cancel_url) do
          {:ok, session} ->
            # CRITICAL: Persist payment intent BEFORE returning to user
            checkout_url = session["checkout_url"] || session["url"] || session.url
            session_id = session["id"] || session.id
            # May be nil initially
            payment_id = session["payment_id"]

            # Extract purchaser email from JWT for email notifications
            purchaser_email =
              case Guardian.Plug.current_resource(conn) do
                %{email: email} when is_binary(email) -> email
                _ -> nil
              end

            # Create payment intent to track this checkout session
            intent =
              PaymentIntent.create!(%{
                provider: "dodo",
                environment: PaymentIntent.current_environment(),
                workspace_id: workspace.id,
                product_id: package_details.product_id,
                credits: package_details.credits,
                checkout_session_id: session_id,
                payment_id: payment_id,
                metadata: %{
                  "package_id" => package_id,
                  "price_cents" => decimal_to_integer(Decimal.mult(package_details.price, 100)),
                  "purchaser_email" => purchaser_email
                }
              })

            Logger.info("Payment intent created for checkout session",
              payment_intent_id: intent.id,
              workspace_id: workspace.id,
              session_id: session_id,
              payment_id: payment_id,
              product_id: package_details.product_id,
              credits: package_details.credits,
              purchaser_email_captured: not is_nil(purchaser_email),
              environment: PaymentIntent.current_environment()
            )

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

  # REMOVED: No backward compatibility - use "package_id" only
  # Old "plan_id" parameter is no longer supported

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
    raw_body =
      if is_nil(raw_body) do
        Jason.encode!(params)
      else
        raw_body
      end

    # Collect all webhook-related headers
    headers = extract_webhook_headers(conn)

    # Use the Dodo provider's webhook verification which follows official spec
    provider =
      Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

    # Verify webhook signature before processing
    with :ok <- provider.verify_webhook_signature(raw_body, headers),
         :ok <- validate_webhook_payload(params) do
      process_verified_webhook(conn, params)
    else
      {:error, reason}
      when reason in [:invalid_signature, :timestamp_too_old, :timestamp_from_future] ->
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
    # and "payment_id" or "checkout_session_id" nested in "data"
    # Support both formats
    event_type = params["type"] || params["event_type"]
    data = params["data"] || %{}
    # Check nested or flat structure
    payment_id = data["payment_id"] || params["payment_id"]
    checkout_session_id = data["checkout_session_id"] || data["session_id"]

    cond do
      is_nil(event_type) ->
        {:error, "missing required field: type (event type)"}

      # Accept webhook if we have either payment_id OR checkout_session_id
      is_nil(payment_id) && is_nil(checkout_session_id) ->
        {:error, "missing required field: data.payment_id or data.checkout_session_id"}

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
    normalized_params =
      Map.merge(params, %{
        "event_type" => event_type,
        "payment_id" => payment_id,
        "data" => data
      })

    case event_type do
      "payment.succeeded" ->
        handle_payment_success_intent_based(conn, normalized_params)

      "payment.failed" ->
        handle_payment_failure_intent_based(conn, normalized_params)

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

  # NEW: Intent-based payment success handler with enhanced logging and recovery
  defp handle_payment_success_intent_based(conn, params) do
    alias Sparkline.Billing.PaymentIntent

    data = params["data"] || %{}
    payment_id = params["payment_id"] || data["payment_id"]
    checkout_session_id = data["checkout_session_id"] || data["session_id"]
    env = Application.get_env(:sparkline, :env, :dev)
    webhook_type = params["type"] || params["event_type"] || "payment.succeeded"

    # 📊 ENHANCED LOGGING: Extract webhook data
    Logger.info("📥 Webhook data extracted",
      payment_id: payment_id,
      checkout_session_id: checkout_session_id,
      env: env,
      webhook_type: webhook_type
    )

    # SECURITY FIRST: Validate we have at least one identifier
    if is_nil(payment_id) && is_nil(checkout_session_id) do
      Logger.error("❌ Payment webhook missing both payment_id and checkout_session_id",
        lookup_method: "lookup_failed_missing_both"
      )

      conn
      |> put_status(:unprocessable_entity)
      |> JsonUtils.safe_json(%{
        error: "payment_intent_not_found",
        reason_code: "MISSING_PAYMENT_ID"
      })
    else
      # 🔍 LOG LOOKUP STRATEGY
      lookup_method =
        cond do
          not is_nil(payment_id) -> "lookup_by_payment_id"
          not is_nil(checkout_session_id) -> "lookup_by_checkout_session_id"
          true -> "lookup_failed_unknown"
        end

      Logger.info("🔎 PaymentIntent lookup strategy",
        lookup_method: lookup_method,
        payment_id: payment_id,
        checkout_session_id: checkout_session_id
      )

      # DETERMINISTIC LOOKUP: Find intent by payment_id or session_id
      intent = PaymentIntent.find_intent(payment_id, checkout_session_id)

      case intent do
        nil ->
          # 🔄 PAYMENT RECOVERY: Try to recover using Dodo API
          Logger.info("🔍 PaymentIntent not found, attempting recovery",
            payment_id: payment_id,
            session_id: checkout_session_id,
            attempted_lookup:
              if(payment_id,
                do: "payment_id: #{payment_id}",
                else: "checkout_session_id: #{checkout_session_id}"
              )
          )

          recovered_intent = attempt_payment_recovery(payment_id, checkout_session_id)

          case recovered_intent do
            nil ->
              Logger.error("❌ Payment intent not found after recovery attempt",
                payment_id: payment_id,
                session_id: checkout_session_id
              )

              conn
              |> put_status(:unprocessable_entity)
              |> JsonUtils.safe_json(%{
                error: "payment_intent_not_found",
                reason_code: "INTENT_NOT_FOUND"
              })

            recovered ->
              Logger.info("✅ Payment recovery successful",
                intent_id: recovered.id,
                recovered_with: "dodo_api_recovery"
              )

              # Continue processing with recovered intent
              process_recovered_intent(conn, recovered, params)
          end

        %{status: "credited"} = intent ->
          # IDEMPOTENT: Already processed
          Logger.info("✅ Payment already credited - duplicate prevention active",
            intent_id: intent.id,
            workspace_id: intent.workspace_id,
            lookup_method_used: lookup_method
          )

          conn
          |> put_status(:ok)
          |> JsonUtils.safe_json(%{status: "already_credited"})

        %{status: "pending"} = intent ->
          # 📋 LOG FOUND INTENT
          Logger.info("📋 PaymentIntent found",
            intent_id: intent.id,
            status: intent.status,
            lookup_method_used: lookup_method,
            workspace_id: intent.workspace_id
          )

          # VALIDATION: Product consistency check
          product_cart = data["product_cart"] || []

          webhook_product_id =
            case product_cart do
              [%{"product_id" => pid} | _] when not is_nil(pid) -> pid
              _ -> data["product_id"]
            end

          if webhook_product_id && webhook_product_id != intent.product_id do
            Logger.error("Product mismatch",
              expected: intent.product_id,
              received: webhook_product_id
            )

            conn
            |> put_status(:unprocessable_entity)
            |> JsonUtils.safe_json(%{
              error: "product_mismatch",
              reason_code: "PRODUCT_MISMATCH"
            })
          else
            # Update payment_id if we only had session_id
            if is_nil(intent.payment_id) && payment_id do
              PaymentIntent.update_payment_id(intent, payment_id)
            end

            # ATOMIC TRANSACTION: Credit + Mark intent
            case credit_workspace_atomic(intent) do
              {:ok, result} ->
                # 💰 CREDIT APPLICATION SUCCESS LOGGING
                Logger.info("💰 Credits applied successfully",
                  intent_id: intent.id,
                  workspace_id: intent.workspace_id,
                  credits_added: intent.credits,
                  new_balance: Decimal.to_string(result.new_balance),
                  new_status: "credited",
                  payment_id: intent.payment_id,
                  checkout_session_id: intent.checkout_session_id
                )

                conn
                |> put_status(:ok)
                |> JsonUtils.safe_json(%{
                  status: "credited",
                  credits_added: intent.credits,
                  new_balance: result.new_balance
                })

              {:error, reason} ->
                PaymentIntent.mark_failed!(intent, reason)
                Logger.error("Credit failed", reason: inspect(reason), intent_id: intent.id)

                conn
                |> put_status(:unprocessable_entity)
                |> JsonUtils.safe_json(%{
                  error: "credit_failed",
                  reason_code: "CREDIT_FAILED"
                })
            end
          end
      end
    end
  end

  # NEW: Intent-based payment failure handler
  defp handle_payment_failure_intent_based(conn, params) do
    alias Sparkline.Billing.PaymentIntent

    data = params["data"] || %{}
    payment_id = params["payment_id"] || data["payment_id"]
    checkout_session_id = data["checkout_session_id"] || data["session_id"]
    failure_reason = data["failure_reason"] || "Payment processing failed"

    if payment_id || checkout_session_id do
      case PaymentIntent.find_intent(payment_id, checkout_session_id) do
        nil ->
          Logger.warning("Payment failure for unknown intent",
            payment_id: payment_id,
            session_id: checkout_session_id
          )

        intent ->
          PaymentIntent.mark_failed!(intent, failure_reason)

          Logger.warning("Payment failed",
            intent_id: intent.id,
            workspace_id: intent.workspace_id,
            reason: failure_reason
          )
      end
    end

    JsonUtils.safe_json(conn, %{
      status: "acknowledged",
      message: "Payment failure recorded"
    })
  end

  # Atomic credit transaction helper
  defp credit_workspace_atomic(intent) do
    alias Sparkline.Billing.LedgerIntegration
    alias Sparkline.Billing.PaymentIntent
    alias Sparkline.Email.PurchaseConfirmation
    alias Sparkline.Workspace.Workspace
    alias Sparkline.Repo

    transaction_result =
      Repo.transaction(fn ->
        # Credit the workspace using ledger
        case LedgerIntegration.credit_purchase!(
               intent.workspace_id,
               intent.metadata["package_id"] || "custom",
               intent.payment_id || intent.id,
               provider: intent.provider
             ) do
          {:ok, credit_result} ->
            # Mark intent as credited
            PaymentIntent.mark_credited!(intent)

            # Return the success result for the transaction
            credit_result

          {:error, reason} ->
            # Roll back the transaction if credit purchase fails
            Repo.rollback(reason)
        end
      end)

    # Send email OUTSIDE the transaction, only if transaction succeeded
    case transaction_result do
      {:ok, %{credits_added: credits_added, new_balance: new_balance} = result} ->
        # Send purchase confirmation email asynchronously (non-blocking)
        # This ensures webhook processing succeeds even if email fails
        Task.start(fn ->
          try do
            # Get workspace details for email
            workspace = Repo.get(Workspace, intent.workspace_id)

            if workspace do
              package_id = intent.metadata["package_id"] || "custom"
              payment_id = intent.payment_id || intent.id

              # Extract user email from PaymentIntent metadata (purchaser) or workspace metadata
              user_email = extract_workspace_email(workspace, intent)

              if user_email do
                Logger.info("Sending purchase confirmation email",
                  workspace_id: intent.workspace_id,
                  package_id: package_id,
                  credits_added: credits_added,
                  email: String.slice(user_email, 0..3) <> "***"
                )

                PurchaseConfirmation.send_purchase_confirmation_quick(
                  user_email,
                  workspace.name,
                  package_id,
                  credits_added,
                  new_balance,
                  payment_id
                )
              else
                Logger.warning("No email found for workspace, skipping confirmation email",
                  workspace_id: intent.workspace_id,
                  workspace_name: workspace.name
                )
              end
            else
              Logger.warning("Workspace not found for email notification",
                workspace_id: intent.workspace_id
              )
            end
          rescue
            error ->
              # Log error but don't fail the webhook
              Logger.error("Failed to send purchase confirmation email",
                error: inspect(error),
                workspace_id: intent.workspace_id,
                stacktrace: Exception.format_stacktrace(__STACKTRACE__)
              )
          end
        end)

        # Return the successful transaction result
        {:ok, result}

      {:error, reason} = error ->
        # Transaction failed, don't send email, just return the error
        Logger.error("Credit transaction failed, no email sent",
          workspace_id: intent.workspace_id,
          reason: inspect(reason)
        )

        error
    end
  end

  # Helper function to extract email from workspace and PaymentIntent
  defp extract_workspace_email(workspace, payment_intent) do
    # Priority 1: Check PaymentIntent metadata for purchaser_email
    if payment_intent && payment_intent.metadata["purchaser_email"] do
      Logger.debug("Using purchaser email from PaymentIntent metadata",
        workspace_id: workspace.id,
        payment_intent_id: payment_intent.id
      )

      payment_intent.metadata["purchaser_email"]
    else
      extract_workspace_email(workspace)
    end
  end

  # Helper function to extract email from workspace metadata only
  defp extract_workspace_email(workspace) do
    # Try workspace metadata
    email =
      workspace.metadata["contact_email"] ||
        workspace.metadata["email"] ||
        workspace.metadata["user_email"] ||
        workspace.metadata["billing_email"]

    if email do
      Logger.debug("Using email from workspace metadata",
        workspace_id: workspace.id
      )

      email
    else
      # Fallback: try to find workspace owner's email
      # This requires checking workspace memberships for owner role
      # For now, just return nil - can be enhanced later
      Logger.debug("No email in workspace metadata, would need to check owner",
        workspace_id: workspace.id
      )

      nil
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

  defp handle_payment_refund(conn, params) do
    data = params["data"] || %{}
    payment_id = params["payment_id"] || data["payment_id"]

    original_payment_id =
      data["original_payment_id"] || params["original_payment_id"] || payment_id

    workspace_id =
      data["workspace_id"] || data["customer_id"] || params["workspace_id"] ||
        params["customer_id"]

    refund_amount_cents =
      data["amount_cents"] || data["refund_amount_cents"] || params["amount_cents"] ||
        params["refund_amount_cents"]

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

  # 🔄 PAYMENT RECOVERY HELPERS

  @doc false
  defp attempt_payment_recovery(payment_id, _checkout_session_id) when is_binary(payment_id) do
    alias Sparkline.Billing.PaymentIntent
    alias Sparkline.Billing.Providers.DodoClient

    Logger.info("🔄 Payment recovery needed",
      payment_id: payment_id,
      reason: "intent_lookup_failed"
    )

    # Try to fetch payment details from Dodo API
    case DodoClient.get_payment(payment_id) do
      {:ok, payment_data} ->
        # Extract the checkout session ID from payment data
        fetched_session_id = payment_data["checkout_session_id"] || payment_data["session_id"]

        if fetched_session_id do
          Logger.info("✅ Payment recovery success",
            fetched_checkout_session_id: fetched_session_id,
            payment_id: payment_id
          )

          # Try to find intent with the recovered session ID
          case PaymentIntent.find_intent(nil, fetched_session_id) do
            nil ->
              Logger.warning("⚠️ Recovery failed - intent not found with recovered session ID",
                fetched_session_id: fetched_session_id
              )

              nil

            intent ->
              # Update the intent with the payment_id if missing
              if is_nil(intent.payment_id) do
                {:ok, updated_intent} = PaymentIntent.update_payment_id(intent, payment_id)
                updated_intent
              else
                intent
              end
          end
        else
          Logger.warning("⚠️ Recovery failed - no checkout_session_id in payment data",
            payment_id: payment_id
          )

          nil
        end

      {:error, reason} ->
        Logger.error("❌ Payment recovery failed - Dodo API error",
          payment_id: payment_id,
          reason: inspect(reason)
        )

        nil
    end
  end

  defp attempt_payment_recovery(nil, checkout_session_id) when is_binary(checkout_session_id) do
    # Can't recover without payment_id
    Logger.warning("⚠️ Cannot attempt recovery without payment_id",
      checkout_session_id: checkout_session_id
    )

    nil
  end

  defp attempt_payment_recovery(_, _), do: nil

  @doc false
  defp process_recovered_intent(conn, intent, params) do
    # Process the recovered intent - similar to normal processing but with recovery logging
    data = params["data"] || %{}
    payment_id = params["payment_id"] || data["payment_id"]

    Logger.info("🔄 Processing recovered intent",
      intent_id: intent.id,
      status: intent.status,
      recovery_method: "dodo_api_payment_recovery"
    )

    case intent.status do
      "credited" ->
        Logger.info("✅ Recovered intent already credited",
          intent_id: intent.id,
          workspace_id: intent.workspace_id
        )

        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(%{status: "already_credited"})

      "pending" ->
        # Update payment_id if we have it
        if is_nil(intent.payment_id) && payment_id do
          Sparkline.Billing.PaymentIntent.update_payment_id(intent, payment_id)
        end

        # Apply credits
        case credit_workspace_atomic(intent) do
          {:ok, result} ->
            Logger.info("💰 Credits applied successfully (recovered)",
              intent_id: intent.id,
              workspace_id: intent.workspace_id,
              credits_added: intent.credits,
              new_balance: Decimal.to_string(result.new_balance),
              recovery_method: "dodo_api_payment_recovery"
            )

            conn
            |> put_status(:ok)
            |> JsonUtils.safe_json(%{
              status: "credited",
              credits_added: intent.credits,
              new_balance: result.new_balance,
              recovered: true
            })

          {:error, reason} ->
            Sparkline.Billing.PaymentIntent.mark_failed!(intent, reason)

            Logger.error("Credit failed for recovered intent",
              reason: inspect(reason),
              intent_id: intent.id
            )

            conn
            |> put_status(:unprocessable_entity)
            |> JsonUtils.safe_json(%{
              error: "credit_failed",
              reason_code: "CREDIT_FAILED"
            })
        end

      _ ->
        Logger.warning("Recovered intent in unexpected state",
          intent_id: intent.id,
          status: intent.status
        )

        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: "invalid_intent_state",
          status: intent.status
        })
    end
  end

  defp calculate_refund_credits(original_payment_id, _refund_amount_cents) do
    # Look up the original transaction to determine credit ratio
    import Ecto.Query

    query =
      from ct in Sparkline.Billing.Schemas.CreditTransaction,
        where: ct.reference_id == ^original_payment_id,
        where: ct.transaction_type == "credit",
        limit: 1

    case Sparkline.Repo.one(query) do
      nil ->
        # FAIL FAST - Cannot calculate refund without original transaction
        # No hardcoded credit ratios allowed
        raise "Cannot calculate refund credits: original transaction not found for payment_id: #{original_payment_id}. Refund processing requires original transaction data."

      transaction ->
        # Found original transaction, use the same credit amount
        # This assumes full refund; for partial refunds we'd need the original amount
        Decimal.to_integer(transaction.amount)
    end
  end

  # Helper functions for purchases endpoint

  @doc false
  defp validate_purchases_params(params) do
    # Handle limit parameter - distinguish between not provided and invalid
    limit_result =
      case Map.get(params, "limit") do
        nil ->
          # Not provided, use default
          {:ok, 10}

        limit_str when is_binary(limit_str) ->
          # Provided as string, parse and validate
          case Integer.parse(limit_str) do
            {value, ""} when value >= 1 and value <= 100 ->
              {:ok, value}

            _ ->
              {:error, :invalid_limit}
          end

        limit when is_integer(limit) ->
          # Provided as integer (shouldn't happen in HTTP params but handle it)
          if limit >= 1 and limit <= 100 do
            {:ok, limit}
          else
            {:error, :invalid_limit}
          end

        _ ->
          {:error, :invalid_limit}
      end

    cursor = params |> Map.get("cursor") |> validate_cursor()

    with {:ok, limit} <- limit_result,
         {:ok, cursor} <- cursor do
      {:ok, [limit: limit, cursor: cursor]}
    else
      {:error, _} = error -> error
    end
  end

  @doc false
  defp validate_cursor(nil), do: {:ok, nil}

  defp validate_cursor(cursor) when is_binary(cursor) do
    case Base.url_decode64(cursor, padding: false) do
      {:ok, decoded} ->
        case Jason.decode(decoded) do
          {:ok, %{"t" => timestamp, "id" => id}} when is_binary(timestamp) and is_binary(id) ->
            case DateTime.from_iso8601(timestamp) do
              {:ok, _datetime, _offset} -> {:ok, %{timestamp: timestamp, id: id}}
              _ -> {:error, :invalid_cursor}
            end

          _ ->
            {:error, :invalid_cursor}
        end

      :error ->
        {:error, :invalid_cursor}
    end
  end

  defp validate_cursor(_), do: {:error, :invalid_cursor}

  @doc false
  defp get_workspace_purchases(workspace, opts) do
    import Ecto.Query
    alias Sparkline.Billing.PaymentIntent
    require Logger

    # Guard against nil workspace
    if is_nil(workspace) do
      Logger.error("get_workspace_purchases called with nil workspace")
      {:error, :database_error}
    else
      limit = Keyword.get(opts, :limit, 10)
      cursor = Keyword.get(opts, :cursor)

      # Base query with workspace scoping and valid statuses only
      base_query =
        from pi in PaymentIntent,
          where: pi.workspace_id == ^workspace.id,
          where: pi.status in ["pending", "credited", "failed", "cancelled"],
          order_by: [desc: pi.inserted_at, desc: pi.id]

      # Apply cursor pagination if provided
      query =
        case cursor do
          nil ->
            base_query

          %{timestamp: ts, id: id} ->
            {:ok, cursor_datetime, _offset} = DateTime.from_iso8601(ts)

            from pi in base_query,
              where:
                pi.inserted_at < ^cursor_datetime or
                  (pi.inserted_at == ^cursor_datetime and pi.id < ^id)
        end

      # Execute query with limit + 1 to check for next page
      payment_intents =
        query
        |> limit(^(limit + 1))
        |> Sparkline.Repo.all()

      # Split results and determine next cursor
      # FIXED: Proper has_more logic - check if we got more than requested
      {results, has_next} =
        if Enum.count(payment_intents) > limit do
          {Enum.take(payment_intents, limit), true}
        else
          {payment_intents, false}
        end

      # Generate next cursor
      next_cursor =
        if has_next and results != [] do
          last_item = List.last(results)

          # Convert NaiveDateTime to DateTime for cursor
          {:ok, cursor_datetime} = DateTime.from_naive(last_item.inserted_at, "Etc/UTC")

          cursor_data = %{
            "t" => DateTime.to_iso8601(cursor_datetime),
            "id" => last_item.id
          }

          cursor_data
          |> Jason.encode!()
          |> Base.url_encode64(padding: false)
        else
          nil
        end

      # Format purchases with package data and filter out invalid statuses
      formatted_purchases =
        results
        |> Enum.map(&format_purchase_with_package_data/1)
        # Exclude purchases with unknown statuses
        |> Enum.filter(&(&1 != nil))

      {:ok, formatted_purchases, next_cursor}
    end
  rescue
    error ->
      require Logger

      # Log the actual error with full details
      Logger.error("Failed to fetch workspace purchases: #{inspect(error)}")

      Logger.error("Failed to fetch workspace purchases",
        error: inspect(error),
        error_message: Exception.message(error),
        stacktrace: __STACKTRACE__,
        workspace_id: if(is_nil(workspace), do: "nil", else: workspace.id),
        limit: Keyword.get(opts, :limit, 10),
        cursor: Keyword.get(opts, :cursor)
      )

      {:error, :database_error}
  end

  @doc false
  defp format_purchase_with_package_data(payment_intent) do
    # FAIL FAST - All purchase data must be valid and complete
    if is_nil(payment_intent.workspace_id) do
      raise "Cannot format purchase data: workspace_id is nil for payment_intent: #{payment_intent.id}"
    end

    # Get package details from ProviderProductMapping - REQUIRED
    package_details =
      Sparkline.Billing.ProviderProductMapping.get_product_details(
        payment_intent.product_id,
        payment_intent.provider,
        payment_intent.environment,
        workspace_id: payment_intent.workspace_id
      )

    # FAIL FAST - No fallbacks for missing product mappings
    package =
      case package_details do
        nil ->
          raise "Product mapping not found for purchase formatting: product_id: #{payment_intent.product_id}, provider: #{payment_intent.provider}, environment: #{payment_intent.environment}, workspace_id: #{payment_intent.workspace_id}"

        details ->
          %{
            name: details.name,
            credits: details.credits,
            # Convert Decimal to float for JSON serialization
            price: if(details.price, do: Decimal.to_float(details.price), else: nil),
            currency: details.currency
          }
      end

    # Map payment status to API status - NEVER return "completed"
    api_status =
      case payment_intent.status do
        "pending" ->
          "pending"

        # FIXED: Keep as "credited", not "completed"
        "credited" ->
          "credited"

        "failed" ->
          "failed"

        # US spelling in API
        "cancelled" ->
          "canceled"

        # Handle both spellings
        "canceled" ->
          "canceled"

        unknown_status ->
          # Log unknown status but don't expose to user - EXCLUDE from results
          require Logger

          Logger.warning("Unknown payment status in purchases API",
            status: unknown_status,
            intent_id: payment_intent.id
          )

          # Will cause this purchase to be excluded
          nil
      end

    # Return nil if status is invalid (will be filtered out)
    if api_status do
      # Convert NaiveDateTime to DateTime (assuming UTC)
      {:ok, created_at} = DateTime.from_naive(payment_intent.inserted_at, "Etc/UTC")

      %{
        id: payment_intent.id,
        status: api_status,
        created_at: DateTime.to_iso8601(created_at),
        package: package,
        provider: payment_intent.provider
      }
    else
      # Invalid status, will be filtered out
      nil
    end
  end
end
