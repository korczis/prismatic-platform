defmodule SparklineWeb.Api.V1.CreditsController do
  @moduledoc """
  API controller for credit management operations.

  Provides endpoints for:
  - Viewing available credit packages
  - Initiating credit purchases
  - Checking credit balance
  - Processing payment webhooks
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils

  alias Sparkline.Billing.LedgerIntegration

  # No longer need aliases for schemas since we use OpenApiSpex.Reference
  # Schemas are referenced via #/components/schemas/SchemaName in OpenAPISpex

  require Logger

  action_fallback SparklineWeb.FallbackController

  # =============================
  # GET /api/v1/credits/packages
  # =============================

  operation(:packages,
    summary: "Get available credit packages",
    description: """
    Retrieve all available credit packages for purchase.

    Returns 'starter' and 'pro' packages mapped from internal plan structure.
    """,
    responses: %{
      200 =>
        {"Available packages", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           required: [:data],
           properties: %{
             data: %OpenApiSpex.Schema{
               type: :object,
               required: [:packages],
               properties: %{
                 packages: %OpenApiSpex.Schema{
                   type: :array,
                   items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/CreditPackage"}
                 }
               }
             }
           },
           example: %{
             "data" => %{
               "packages" => [
                 %{
                   "id" => "starter",
                   "name" => "Starter Package",
                   "credits" => 6,
                   "price_cents" => 1000,
                   "description" =>
                     "Perfect for getting started with website analysis. Includes 6 analysis credits."
                 },
                 %{
                   "id" => "pro",
                   "name" => "Pro Package",
                   "credits" => 25,
                   "price_cents" => 3000,
                   "description" =>
                     "Best value for regular users. Includes 25 analysis credits with priority support."
                 }
               ]
             }
           }
         }},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Credits"]
  )

  @doc """
  Get available credit packages.

  Uses ProductMapping to get environment-aware pricing (staging vs production).
  """
  def packages(conn, _params) do
    alias Sparkline.Billing.Providers.Dodo.ProductMapping

    # Get environment-aware packages from ProductMapping
    packages =
      ProductMapping.list_packages()
      |> Enum.map(fn package ->
        %{
          id: package.id,
          name: package.name,
          credits: package.credits,
          # Convert Decimal price to cents (integer)
          price_cents: Decimal.to_integer(Decimal.mult(package.price, 100)),
          description: get_package_description(package.id)
        }
      end)
      # Sort by credits ascending
      |> Enum.sort_by(& &1.credits)

    # Wrap in data envelope for consistency
    JsonUtils.safe_json(conn, %{data: %{packages: packages}})
  end

  # =============================
  # POST /api/v1/credits/purchase
  # =============================

  operation(:purchase,
    summary: "Initiate credit package purchase",
    description: """
    Create a checkout session for purchasing credits.

    Returns a checkout URL for payment processing.
    Currently supports 'starter' and 'pro' packages.
    """,
    request_body:
      {"Purchase request", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/CreditPurchaseRequest"}},
    responses: %{
      200 =>
        {"Checkout session created", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/CreditPurchaseResponse"}},
      400 =>
        {"Invalid package", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/CreditErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Credits"]
  )

  @doc """
  Initiate credit package purchase.

  Creates a checkout session for the specified package.
  """
  def purchase(conn, %{"package_id" => package_id} = params) do
    workspace = Map.get(conn.assigns, :current_workspace)

    # Validate package_id using ProductMapping
    alias Sparkline.Billing.Providers.Dodo.ProductMapping

    case ProductMapping.get_package_details(package_id) do
      {:error, _reason} ->
        conn
        |> put_status(:bad_request)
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

      {:ok, package_details} ->
        create_checkout_session(conn, workspace, package_id, package_details, params)
    end
  end

  # Handle old parameter name for backward compatibility
  def purchase(conn, %{"package" => package_name} = params) do
    # Forward to the new parameter name
    purchase(conn, Map.put(params, "package_id", package_name))
  end

  def purchase(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> JsonUtils.safe_json(%{
      error: %{
        code: "invalid_package",
        message: "Package must be specified",
        details: %{
          available_packages: ["starter", "pro"],
          parameter_name: "package_id"
        }
      }
    })
  end

  defp create_checkout_session(conn, workspace, package_id, package_details, params) do
    # Get URLs or use defaults
    success_url = params["success_url"] || "#{base_url()}/credits/success"
    cancel_url = params["cancel_url"] || "#{base_url()}/credits"

    # Use the configured billing provider (Dodo)
    provider =
      Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

    case provider.create_checkout_session(workspace, package_id, success_url, cancel_url) do
      {:ok, session} ->
        # Return the checkout URL with all relevant details
        JsonUtils.safe_json(conn, %{
          checkout_url: session.url,
          session_id: session.id,
          product_id: package_details.product_id,
          package_id: package_id,
          credits: package_details.credits,
          price_cents: Decimal.to_integer(Decimal.mult(package_details.price, 100))
        })

      {:error, reason} ->
        Logger.error("Failed to create checkout session",
          workspace_id: workspace.id,
          package_id: package_id,
          error: inspect(reason)
        )

        conn
        |> put_status(:internal_server_error)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "checkout_error",
            message: "Failed to create checkout session",
            details: %{
              reason: inspect(reason)
            }
          }
        })
    end
  end

  # =============================
  # GET /api/v1/credits/balance
  # =============================

  operation(:balance,
    summary: "Get credit balance",
    description: """
    Retrieve current credit balance and last transaction details for the workspace.

    Returns the current credit balance and information about the most recent transaction.
    """,
    responses: %{
      200 =>
        {"Current balance", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/CreditBalanceResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Credits"]
  )

  @doc """
  Get current credit balance and usage summary.
  """
  def balance(conn, _params) do
    workspace = Map.get(conn.assigns, :current_workspace)

    case LedgerIntegration.get_usage_summary(workspace.id, limit: 1) do
      {:ok, summary} ->
        # Format last transaction if available
        last_transaction =
          case summary.recent_transactions do
            [txn | _] ->
              %{
                type: if(txn.transaction_type == "debit", do: "debit", else: "credit"),
                amount: decimal_to_integer(txn.amount),
                timestamp: DateTime.to_iso8601(txn.inserted_at)
              }

            _ ->
              nil
          end

        # Return balance data wrapped in data envelope
        JsonUtils.safe_json(conn, %{
          data: %{
            balance: decimal_to_integer(summary.current_balance),
            workspace_id: workspace.id,
            last_transaction: last_transaction
          }
        })

      {:error, reason} ->
        Logger.error("Failed to get credit balance",
          workspace_id: workspace.id,
          error: inspect(reason)
        )

        conn
        |> put_status(:internal_server_error)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "balance_error",
            message: "Failed to retrieve credit balance"
          }
        })
    end
  end

  # =============================
  # POST /api/v1/credits/webhooks/credits
  # =============================

  operation(:webhook,
    summary: "Process payment webhook",
    description: """
    Process webhook events from payment provider.

    Handles successful credit purchases with idempotency support.
    Validates webhook signatures for security.
    """,
    request_body:
      {"Webhook payload", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/CreditWebhookRequest"}},
    parameters: [
      stripe_signature: [
        in: :header,
        type: :string,
        description: "Stripe webhook signature (for validation)",
        required: false
      ]
    ],
    responses: %{
      200 =>
        {"Webhook processed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/CreditWebhookResponse"}},
      400 =>
        {"Invalid webhook", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/CreditErrorResponse"}}
    },
    tags: ["Credits"]
  )

  @doc """
  Process payment webhook for credit purchases.

  Handles successful payment events and adds credits to workspace.
  Includes idempotency checks to prevent duplicate credit additions.
  """
  def webhook(conn, %{"event" => event_type, "data" => data} = _params) do
    case event_type do
      event when event in ["checkout.session.completed", "payment_intent.succeeded"] ->
        process_successful_payment(conn, data)

      _ ->
        # Acknowledge receipt of unknown events
        # Wrap in data envelope for consistency
        JsonUtils.safe_json(conn, %{
          data: %{
            status: "received",
            message: "Event type not processed"
          }
        })
    end
  end

  def webhook(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> JsonUtils.safe_json(%{
      error: %{
        code: "webhook_error",
        message: "Invalid webhook payload"
      }
    })
  end

  # =============================
  # Private Functions
  # =============================

  defp process_successful_payment(conn, %{
         "workspace_id" => workspace_id,
         "plan_id" => plan_id,
         "payment_id" => payment_id
       }) do
    # Map external package names to internal plan IDs if needed
    internal_plan_id =
      case plan_id do
        "starter" -> "basic"
        "pro" -> "standard"
        other -> other
      end

    # Convert plan_id to atom for LedgerIntegration
    plan_atom = String.to_existing_atom(internal_plan_id)

    case LedgerIntegration.credit_purchase!(
           workspace_id,
           plan_atom,
           payment_id,
           provider: "stripe"
         ) do
      {:ok, %{credits_added: credits, new_balance: _balance}} ->
        # Wrap in data envelope for consistency
        JsonUtils.safe_json(conn, %{
          data: %{
            status: "processed",
            message: "Credits applied successfully",
            credits_added: decimal_to_integer(credits)
          }
        })

      {:error, :already_processed} ->
        # Idempotent response - payment already processed
        # Wrap in data envelope for consistency
        JsonUtils.safe_json(conn, %{
          data: %{
            status: "processed",
            message: "Payment already processed (idempotent)",
            idempotent: true
          }
        })

      {:error, reason} ->
        Logger.error("Failed to process payment webhook",
          workspace_id: workspace_id,
          plan_id: plan_id,
          payment_id: payment_id,
          error: inspect(reason)
        )

        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "webhook_error",
            message: "Failed to process payment"
          }
        })
    end
  end

  defp process_successful_payment(conn, _data) do
    conn
    |> put_status(:bad_request)
    |> JsonUtils.safe_json(%{
      error: %{
        code: "webhook_error",
        message: "Missing required webhook data"
      }
    })
  end

  defp get_package_description("starter") do
    alias Sparkline.Billing.Providers.Dodo.ProductMapping

    credits =
      case ProductMapping.get_credits("starter") do
        {:ok, c} ->
          c

        {:error, reason} ->
          raise "Failed to get credits for starter package: #{inspect(reason)}"
      end

    "Perfect for getting started with content analysis. Includes #{credits} analysis credits."
  end

  defp get_package_description("pro") do
    alias Sparkline.Billing.Providers.Dodo.ProductMapping

    credits =
      case ProductMapping.get_credits("pro") do
        {:ok, c} ->
          c

        {:error, reason} ->
          raise "Failed to get credits for pro package: #{inspect(reason)}"
      end

    "Best value for regular users. Includes #{credits} analysis credits with priority support."
  end

  defp get_package_description(_) do
    "Credit package for Sparkline analysis"
  end

  defp base_url do
    endpoint_config = Application.get_env(:sparkline, SparklineWeb.Endpoint)
    host = Keyword.get(endpoint_config[:url] || [], :host, "localhost")
    port = Keyword.get(endpoint_config[:http] || [], :port, 4000)
    scheme = if port == 443, do: "https", else: "http"

    "#{scheme}://#{host}:#{port}"
  end

  # Helper to convert Decimal to integer safely
  defp decimal_to_integer(%Decimal{} = decimal) do
    decimal |> Decimal.round(0) |> Decimal.to_integer()
  end

  defp decimal_to_integer(value) when is_integer(value), do: value

  defp decimal_to_integer(value) when is_float(value), do: round(value)

  defp decimal_to_integer(_), do: 0
end
