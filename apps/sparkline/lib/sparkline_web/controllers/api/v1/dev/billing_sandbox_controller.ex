# REAL:SIMULATION_OK - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule SparklineWeb.Api.V1.Dev.BillingSandboxController do
  @moduledoc """
  Development-only billing sandbox controller for testing billing flows in Swagger UI.

  **SECURITY**: This controller is protected by compile-time guards.
  In production builds, all functions return 404 Not Found.

  Provides test data generators, payment simulators, and sandbox operations
  for comprehensive billing flow testing without real payment processing.

  ## Test Credit Cards

  - Success: 4242 4242 4242 4242
  - Decline: 4000 0000 0000 0002
  - Requires Authentication: 4000 0025 0000 3155
  - Insufficient Funds: 4000 0000 0000 9995

  Use any future expiry date (e.g., 12/28) and any 3-digit CVC (e.g., 123).
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  action_fallback SparklineWeb.FallbackController

  # SECURITY: Compile-time guard - only compile actual implementations in dev/test environments
  if Application.compile_env(:sparkline, :dev_routes) do
    operation(:test_cards,
      summary: "Get test credit cards",
      description: """
      Returns a list of test credit card numbers for sandbox testing.

      These cards will work in development/sandbox mode only.
      """,
      responses: %{
        200 => {
          "Test cards list",
          "application/json",
          %OpenApiSpex.Schema{
            type: :object,
            properties: %{
              cards: %OpenApiSpex.Schema{
                type: :array,
                items: %OpenApiSpex.Schema{
                  type: :object,
                  properties: %{
                    number: %OpenApiSpex.Schema{type: :string},
                    brand: %OpenApiSpex.Schema{type: :string},
                    description: %OpenApiSpex.Schema{type: :string},
                    cvc: %OpenApiSpex.Schema{type: :string},
                    exp_month: %OpenApiSpex.Schema{type: :integer},
                    exp_year: %OpenApiSpex.Schema{type: :integer}
                  }
                }
              },
              instructions: %OpenApiSpex.Schema{type: :string}
            },
            example: %{
              "cards" => [
                %{
                  "number" => "4242424242424242",
                  "brand" => "Visa",
                  "description" => "Success - Payment will be approved",
                  "cvc" => "123",
                  "exp_month" => 12,
                  "exp_year" => 2028
                }
              ],
              "instructions" =>
                "Use these test cards in the payment_details field when adding payment methods"
            }
          }
        }
      },
      tags: ["Billing Sandbox"]
    )

    @doc """
    Returns list of test credit cards for sandbox testing.
    """
    def test_cards(conn, _params) do
      json(conn, %{
        cards: [
          %{
            number: "4242424242424242",
            brand: "Visa",
            description: "Success - Payment will be approved",
            cvc: "123",
            exp_month: 12,
            exp_year: 2028
          },
          %{
            number: "4000000000000002",
            brand: "Visa",
            description: "Decline - Card will be declined",
            cvc: "123",
            exp_month: 12,
            exp_year: 2028
          },
          %{
            number: "4000002500003155",
            brand: "Visa",
            description: "Requires Authentication - 3D Secure required",
            cvc: "123",
            exp_month: 12,
            exp_year: 2028
          },
          %{
            number: "4000000000009995",
            brand: "Visa",
            description: "Insufficient Funds - Payment will fail",
            cvc: "123",
            exp_month: 12,
            exp_year: 2028
          },
          %{
            number: "5555555555554444",
            brand: "Mastercard",
            description: "Success - Mastercard payment approved",
            cvc: "123",
            exp_month: 12,
            exp_year: 2028
          },
          %{
            number: "378282246310005",
            brand: "American Express",
            description: "Success - Amex payment approved",
            cvc: "1234",
            exp_month: 12,
            exp_year: 2028
          }
        ],
        instructions:
          "To test payment flows: 1. Use POST /api/v1/billing/payment_methods with a test card 2. Create a checkout session 3. Simulate payment completion 4. Check subscription status"
      })
    end

    operation(:simulate_payment,
      summary: "Simulate payment completion",
      description: "Simulates payment completion for testing.",
      tags: ["Billing Sandbox"],
      security: [%{"BearerAuth" => []}]
    )

    @doc "Simulates payment completion for testing."
    # REAL:DEMO_OK - demo/simulation data generator
    def simulate_payment(conn, %{"session_id" => session_id} = params) do
      payment_status = params["payment_status"] || "succeeded"

      case payment_status do
        "succeeded" ->
          json(conn, %{
            message: "Payment simulation successful",
            subscription: %{
              id: "sub_sandbox_#{Ecto.UUID.generate()}",
              status: "active",
              plan_id: "professional",
              current_period_end:
                DateTime.utc_now() |> DateTime.add(30, :day) |> DateTime.to_iso8601()
            }
          })

        "failed" ->
          conn
          |> put_status(:payment_required)
          |> json(%{
            error: %{
              code: "payment_failed",
              message: "Simulated payment failure",
              decline_code: "insufficient_funds"
            }
          })

        "requires_action" ->
          json(conn, %{
            message: "Additional authentication required",
            action_url: "https://sandbox.stripe.com/auth/#{session_id}"
          })
      end
    end

    operation(:generate_invoice,
      summary: "Generate test invoice",
      description: "Generates a test invoice with sample data.",
      tags: ["Billing Sandbox"],
      security: [%{"BearerAuth" => []}]
    )

    @doc "Generates a test invoice."
    def generate_invoice(conn, params) do
      amount = params["amount"] || 9900
      plan = params["plan"] || "professional"

      json(conn, %{
        id: "inv_sandbox_#{Ecto.UUID.generate()}",
        number:
          "INV-#{Date.utc_today().year}-#{:rand.uniform(9999) |> Integer.to_string() |> String.pad_leading(4, "0")}",
        amount_due: amount,
        amount_paid: amount,
        status: "paid",
        currency: "usd",
        plan: plan,
        created_at: DateTime.utc_now() |> DateTime.to_iso8601()
      })
    end

    operation(:simulate_usage,
      summary: "Simulate usage data",
      description: "Generates simulated usage data.",
      tags: ["Billing Sandbox"],
      security: [%{"BearerAuth" => []}]
    )

    @doc "Simulates usage events for testing."
    # REAL:DEMO_OK - demo/simulation data generator
    def simulate_usage(conn, params) do
      event_type = params["event_type"] || "analysis"
      quantity = params["quantity"] || 1

      limit =
        case event_type do
          "analysis" -> 1000
          "api_calls" -> 10_000
          "storage" -> 5000
          "uploads" -> 500
          _ -> 100
        end

      json(conn, %{
        message: "Usage simulated successfully",
        usage: %{
          event_type: event_type,
          quantity: quantity,
          limit: limit,
          remaining: limit - quantity
        }
      })
    end

    operation(:reset_subscription,
      summary: "Reset subscription to initial state",
      description: "Resets subscription for testing.",
      tags: ["Billing Sandbox"],
      security: [%{"BearerAuth" => []}]
    )

    @doc "Resets subscription for testing."
    def reset_subscription(conn, _params) do
      json(conn, %{
        message: "Subscription reset to free plan",
        subscription: %{
          id: nil,
          status: "trialing",
          plan_id: "free",
          trial_end: DateTime.utc_now() |> DateTime.add(14, :day) |> DateTime.to_iso8601()
        }
      })
    end
  else
    # Production build - all endpoints return 404
    require Logger

    @doc "Returns test credit cards (production: 404)."
    @spec test_cards(Plug.Conn.t(), map()) :: Plug.Conn.t()
    def test_cards(conn, _params), do: production_not_available(conn)

    @doc "Simulates payment completion (production: 404)."
    @spec simulate_payment(Plug.Conn.t(), map()) :: Plug.Conn.t()
    # REAL:DEMO_OK - demo/simulation data generator
    def simulate_payment(conn, _params), do: production_not_available(conn)

    @doc "Generates a test invoice (production: 404)."
    @spec generate_invoice(Plug.Conn.t(), map()) :: Plug.Conn.t()
    def generate_invoice(conn, _params), do: production_not_available(conn)

    @doc "Simulates usage events (production: 404)."
    @spec simulate_usage(Plug.Conn.t(), map()) :: Plug.Conn.t()
    # REAL:DEMO_OK - demo/simulation data generator
    def simulate_usage(conn, _params), do: production_not_available(conn)

    @doc "Resets subscription (production: 404)."
    @spec reset_subscription(Plug.Conn.t(), map()) :: Plug.Conn.t()
    def reset_subscription(conn, _params), do: production_not_available(conn)

    defp production_not_available(conn) do
      Logger.warning("[SECURITY] Production access attempt to BillingSandboxController",
        path: conn.request_path,
        remote_ip: to_string(:inet.ntoa(conn.remote_ip))
      )

      conn
      |> put_status(:not_found)
      |> json(%{error: %{code: "not_found", message: "Endpoint not available"}})
      |> halt()
    end
  end
end
