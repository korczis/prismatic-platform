defmodule SparklineWeb.Api.V1.Dev.BillingSandboxController do
  @moduledoc """
  Development-only billing sandbox controller for testing billing flows in Swagger UI.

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
              },
              %{
                "number" => "4000000000000002",
                "brand" => "Visa",
                "description" => "Decline - Card will be declined",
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
      instructions: """
      To test payment flows:
      1. Use POST /api/v1/billing/payment_methods with a test card
      2. Create a checkout session with POST /api/v1/billing/checkout
      3. Simulate payment completion with POST /api/v1/dev/billing/simulate_payment
      4. Check subscription status with GET /api/v1/billing/subscription
      """
    })
  end

  operation(:simulate_payment,
    summary: "Simulate payment completion",
    description: """
    Simulates successful payment completion for a checkout session.

    This endpoint bypasses actual payment processing and immediately
    activates the subscription for testing purposes.
    """,
    request_body: {
      "Payment simulation",
      "application/json",
      %OpenApiSpex.Schema{
        type: :object,
        required: [:session_id],
        properties: %{
          session_id: %OpenApiSpex.Schema{
            type: :string,
            description: "Checkout session ID from create_checkout_session",
            example: "cs_test_a1b2c3d4"
          },
          payment_status: %OpenApiSpex.Schema{
            type: :string,
            enum: ["succeeded", "failed", "requires_action"],
            default: "succeeded",
            example: "succeeded"
          }
        },
        example: %{
          "session_id" => "cs_test_a1b2c3d4",
          "payment_status" => "succeeded"
        }
      }
    },
    responses: %{
      200 => {
        "Payment simulated",
        "application/json",
        %OpenApiSpex.Schema{
          type: :object,
          properties: %{
            message: %OpenApiSpex.Schema{type: :string},
            subscription: %OpenApiSpex.Schema{
              type: :object,
              properties: %{
                id: %OpenApiSpex.Schema{type: :string},
                status: %OpenApiSpex.Schema{type: :string},
                plan_id: %OpenApiSpex.Schema{type: :string}
              }
            }
          },
          example: %{
            "message" => "Payment simulation successful",
            "subscription" => %{
              "id" => "sub_1234567890",
              "status" => "active",
              "plan_id" => "professional"
            }
          }
        }
      }
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing Sandbox"]
  )

  @doc """
  Simulates payment completion for testing.
  """
  def simulate_payment(conn, %{"session_id" => session_id} = params) do
    _workspace = conn.assigns[:current_workspace]
    payment_status = params["payment_status"] || "succeeded"

    case payment_status do
      "succeeded" ->
        # Simulate successful payment - activate subscription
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
    description: """
    Generates a test invoice with sample data for UI testing.

    Creates realistic invoice data without actual billing records.
    """,
    request_body: {
      "Invoice generation request",
      "application/json",
      %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          amount: %OpenApiSpex.Schema{
            type: :integer,
            minimum: 100,
            description: "Amount in cents",
            example: 9900
          },
          plan: %OpenApiSpex.Schema{
            type: :string,
            enum: ["starter", "professional", "enterprise"],
            example: "professional"
          },
          period_start: %OpenApiSpex.Schema{
            type: :string,
            format: :"date-time",
            example: "2025-01-01T00:00:00Z"
          },
          period_end: %OpenApiSpex.Schema{
            type: :string,
            format: :"date-time",
            example: "2025-01-31T23:59:59Z"
          }
        },
        example: %{
          "amount" => 9900,
          "plan" => "professional",
          "period_start" => "2025-01-01T00:00:00Z",
          "period_end" => "2025-01-31T23:59:59Z"
        }
      }
    },
    responses: %{
      200 => {
        "Invoice generated",
        "application/json",
        %OpenApiSpex.Schema{
          type: :object,
          properties: %{
            id: %OpenApiSpex.Schema{type: :string},
            number: %OpenApiSpex.Schema{type: :string},
            amount_due: %OpenApiSpex.Schema{type: :integer},
            amount_paid: %OpenApiSpex.Schema{type: :integer},
            status: %OpenApiSpex.Schema{type: :string},
            pdf_url: %OpenApiSpex.Schema{type: :string},
            created_at: %OpenApiSpex.Schema{type: :string, format: :"date-time"}
          },
          example: %{
            "id" => "inv_sandbox_1234567890",
            "number" => "INV-2025-0001",
            "amount_due" => 9900,
            "amount_paid" => 9900,
            "status" => "paid",
            "pdf_url" => "https://sandbox.sparkline.ai/invoices/inv_sandbox_1234567890.pdf",
            "created_at" => "2025-01-01T12:00:00Z"
          }
        }
      }
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing Sandbox"]
  )

  @doc """
  Generates a test invoice.
  """
  def generate_invoice(conn, params) do
    amount = params["amount"] || 9900
    plan = params["plan"] || "professional"

    invoice = %{
      id: "inv_sandbox_#{Ecto.UUID.generate()}",
      number:
        "INV-#{Date.utc_today().year}-#{:rand.uniform(9999) |> Integer.to_string() |> String.pad_leading(4, "0")}",
      amount_due: amount,
      amount_paid: amount,
      status: "paid",
      currency: "usd",
      plan: plan,
      period_start:
        params["period_start"] ||
          DateTime.utc_now() |> DateTime.add(-30, :day) |> DateTime.to_iso8601(),
      period_end: params["period_end"] || DateTime.utc_now() |> DateTime.to_iso8601(),
      pdf_url: "https://sandbox.sparkline.ai/invoices/#{Ecto.UUID.generate()}.pdf",
      created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      line_items: [
        %{
          description: "#{String.capitalize(plan)} Plan - Monthly Subscription",
          amount: amount,
          quantity: 1
        }
      ]
    }

    json(conn, invoice)
  end

  operation(:simulate_usage,
    summary: "Simulate usage data",
    description: """
    Generates simulated usage data for testing usage tracking and limits.
    """,
    request_body: {
      "Usage simulation request",
      "application/json",
      %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          event_type: %OpenApiSpex.Schema{
            type: :string,
            enum: ["analysis", "api_calls", "storage", "uploads"],
            example: "analysis"
          },
          quantity: %OpenApiSpex.Schema{
            type: :integer,
            minimum: 1,
            example: 25
          }
        },
        example: %{
          "event_type" => "analysis",
          "quantity" => 25
        }
      }
    },
    responses: %{
      200 => {
        "Usage simulated",
        "application/json",
        %OpenApiSpex.Schema{
          type: :object,
          properties: %{
            message: %OpenApiSpex.Schema{type: :string},
            usage: %OpenApiSpex.Schema{
              type: :object,
              properties: %{
                event_type: %OpenApiSpex.Schema{type: :string},
                quantity: %OpenApiSpex.Schema{type: :integer},
                limit: %OpenApiSpex.Schema{type: :integer},
                remaining: %OpenApiSpex.Schema{type: :integer}
              }
            }
          },
          example: %{
            "message" => "Usage simulated successfully",
            "usage" => %{
              "event_type" => "analysis",
              "quantity" => 25,
              "limit" => 1000,
              "remaining" => 975
            }
          }
        }
      }
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing Sandbox"]
  )

  @doc """
  Simulates usage events for testing.
  """
  def simulate_usage(conn, params) do
    event_type = params["event_type"] || "analysis"
    quantity = params["quantity"] || 1

    # Simulate usage tracking
    usage = %{
      event_type: event_type,
      quantity: quantity,
      limit: get_limit_for_type(event_type),
      remaining: get_limit_for_type(event_type) - quantity,
      period: %{
        start: DateTime.utc_now() |> DateTime.add(-30, :day) |> DateTime.to_iso8601(),
        end: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }

    json(conn, %{
      message: "Usage simulated successfully",
      usage: usage
    })
  end

  operation(:reset_subscription,
    summary: "Reset subscription to initial state",
    description: """
    Resets the workspace subscription to initial state for testing.

    Useful for testing upgrade/downgrade flows repeatedly.
    """,
    responses: %{
      200 => {
        "Subscription reset",
        "application/json",
        %OpenApiSpex.Schema{
          type: :object,
          properties: %{
            message: %OpenApiSpex.Schema{type: :string},
            subscription: %OpenApiSpex.Schema{type: :object}
          },
          example: %{
            "message" => "Subscription reset to free plan",
            "subscription" => %{
              "id" => nil,
              "status" => "trialing",
              "plan_id" => "free"
            }
          }
        }
      }
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Billing Sandbox"]
  )

  @doc """
  Resets subscription for testing.
  """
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

  # Helper functions

  defp get_limit_for_type("analysis"), do: 1000
  defp get_limit_for_type("api_calls"), do: 10000
  defp get_limit_for_type("storage"), do: 5000
  defp get_limit_for_type("uploads"), do: 500
  defp get_limit_for_type(_), do: 100
end
