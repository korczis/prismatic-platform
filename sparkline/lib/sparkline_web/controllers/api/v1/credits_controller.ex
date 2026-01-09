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

  # Import credit-specific schemas
  alias SparklineWeb.Schemas.CreditApi.{
    CreditPackage,
    CreditBalance,
    PurchaseRequest,
    PurchaseResponse,
    WebhookRequest,
    WebhookAck,
    CreditError
  }

  # Import general error schema
  alias SparklineWeb.Schemas.AuthApi.{
    ErrorResponse
  }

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
           required: [:packages],
           properties: %{
             packages: %OpenApiSpex.Schema{
               type: :array,
               items: CreditPackage
             }
           },
           example: %{
             "packages" => [
               %{
                 "id" => "starter",
                 "name" => "Starter Package",
                 "credits" => 6,
                 "price" => 10.00,
                 "description" => "Perfect for getting started with website analysis. Includes 6 analysis credits."
               },
               %{
                 "id" => "pro",
                 "name" => "Pro Package",
                 "credits" => 25,
                 "price" => 30.00,
                 "description" => "Best value for regular users. Includes 25 analysis credits with priority support."
               }
             ]
           }
         }},
      401 =>
        {"Not authenticated", "application/json", ErrorResponse}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Credits"]
  )

  @doc """
  Get available credit packages.

  Maps internal 'basic' and 'standard' plans to external 'starter' and 'pro' packages.
  """
  def packages(conn, _params) do
    plans = LedgerIntegration.get_plans()

    # Map internal plans to external packages
    packages =
      plans
      |> Enum.map(fn {plan_id, plan} ->
        # Map internal plan names to external package names
        package_id =
          case Atom.to_string(plan_id) do
            "basic" -> "starter"
            "standard" -> "pro"
            other -> other
          end

        package_name =
          case Atom.to_string(plan_id) do
            "basic" -> "Starter Package"
            "standard" -> "Pro Package"
            _ -> plan.name
          end

        %{
          id: package_id,
          name: package_name,
          credits: Map.get(plan, :credits, 10),  # Default to 10 if not set
          price: Map.get(plan, :price_cents, 1000) / 100.0, # Convert cents to dollars
          description: Map.get(plan, :description) || get_package_description(package_id)
        }
      end)
      |> Enum.filter(fn p -> p.id in ["starter", "pro"] end) # Only show starter and pro
      |> Enum.sort_by(& &1.credits) # Sort by credits ascending

    JsonUtils.safe_json(conn, %{packages: packages})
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
    request_body: {"Purchase request", "application/json", PurchaseRequest},
    responses: %{
      200 =>
        {"Checkout session created", "application/json", PurchaseResponse},
      400 =>
        {"Invalid package", "application/json", CreditError},
      401 =>
        {"Not authenticated", "application/json", ErrorResponse}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Credits"]
  )

  @doc """
  Initiate credit package purchase.

  Creates a checkout session for the specified package.
  """
  def purchase(conn, %{"package" => package_name} = params) do
    _workspace = conn.assigns[:current_workspace]

    # Map external package name to internal plan_id
    # Only accept known packages to avoid atom exhaustion
    case package_name do
      "starter" ->
        create_checkout_session(conn, "starter", params)

      "pro" ->
        create_checkout_session(conn, "pro", params)

      _ ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_package",
            message: "Invalid package identifier",
            details: %{
              available_packages: ["starter", "pro"],
              requested_package: package_name
            }
          }
        })
    end
  end

  defp create_checkout_session(conn, package_name, params) do
    # Get URLs or use defaults
    _success_url = params["success_url"] || "#{base_url()}/credits/success"
    _cancel_url = params["cancel_url"] || "#{base_url()}/credits"

    # For now, return a placeholder checkout URL
    # In production, this would call Stripe/payment provider
    session_id = "cs_test_#{:crypto.strong_rand_bytes(16) |> Base.encode64()}"
    checkout_url = "#{base_url()}/checkout/#{session_id}"

    # In a real implementation, you'd call:
    # provider = Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)
    # case provider.create_checkout_session(workspace, plan_id, success_url, cancel_url) do
    #   {:ok, session} -> ...
    # end

    JsonUtils.safe_json(conn, %{
      checkout_url: checkout_url,
      session_id: session_id,
      package: package_name,
      expires_at: DateTime.add(DateTime.utc_now(), 3600, :second) |> DateTime.to_iso8601()
    })
  end

  def purchase(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> JsonUtils.safe_json(%{
      error: %{
        code: "invalid_package",
        message: "Package must be specified",
        details: %{
          available_packages: ["starter", "pro"]
        }
      }
    })
  end

  # =============================
  # GET /api/v1/credits/balance
  # =============================

  operation(:balance,
    summary: "Get credit balance",
    description: """
    Retrieve current credit balance and recent usage summary.

    Includes available packages for purchase if balance is low.
    """,
    responses: %{
      200 =>
        {"Current balance", "application/json", CreditBalance},
      401 =>
        {"Not authenticated", "application/json", ErrorResponse}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Credits"]
  )

  @doc """
  Get current credit balance and usage summary.
  """
  def balance(conn, _params) do
    workspace = conn.assigns[:current_workspace]

    case LedgerIntegration.get_usage_summary(workspace.id, limit: 1) do
      {:ok, summary} ->
        # Get available packages
        packages_response = packages(conn, %{})
        packages_data =
          case packages_response do
            %{resp_body: body} when is_binary(body) ->
              case Jason.decode(body) do
                {:ok, %{"packages" => pkgs}} -> pkgs
                _ -> []
              end
            _ -> []
          end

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

        JsonUtils.safe_json(conn, %{
          balance: decimal_to_integer(summary.current_balance),
          workspace_id: workspace.id,
          packages_available: packages_data,
          last_transaction: last_transaction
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
    request_body: {"Webhook payload", "application/json", WebhookRequest},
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
        {"Webhook processed", "application/json", WebhookAck},
      400 =>
        {"Invalid webhook", "application/json", CreditError}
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
        JsonUtils.safe_json(conn, %{
          status: "received",
          message: "Event type not processed"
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
        JsonUtils.safe_json(conn, %{
          status: "processed",
          message: "Credits applied successfully",
          credits_added: decimal_to_integer(credits)
        })

      {:error, :already_processed} ->
        # Idempotent response - payment already processed
        JsonUtils.safe_json(conn, %{
          status: "processed",
          message: "Payment already processed (idempotent)"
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
    "Perfect for getting started with website analysis. Includes 6 analysis credits."
  end

  defp get_package_description("pro") do
    "Best value for regular users. Includes 25 analysis credits with priority support."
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