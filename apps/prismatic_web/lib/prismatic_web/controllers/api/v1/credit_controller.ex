defmodule PrismaticWeb.Api.V1.CreditController do
  @moduledoc """
  API controller for credit management operations.

  Provides endpoints for:
  - Retrieving available credit packages
  - Purchasing credits (placeholder for Dodo integration)
  - Checking credit balance and usage summary
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Prismatic.LedgerIntegration

  @compile {:no_warn_undefined, [LedgerIntegration]}

  action_fallback PrismaticWeb.FallbackController

  tags(["Credits"])

  defmodule PackageResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "PackageResponse",
      description: "Response containing available credit packages",
      type: :object,
      properties: %{
        packages: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              id: %Schema{type: :string, description: "Package identifier"},
              name: %Schema{type: :string, description: "Package name"},
              credits: %Schema{type: :integer, description: "Number of credits"},
              price_cents: %Schema{type: :integer, description: "Price in cents (USD)"},
              description: %Schema{type: :string, description: "Package description"}
            },
            required: [:id, :name, :credits, :price_cents]
          }
        }
      },
      required: [:packages],
      example: %{
        "packages" => [
          %{
            "id" => "starter",
            "name" => "Starter Package",
            "credits" => 6,
            "price_cents" => 1000,
            "description" => "Perfect for getting started with website analysis"
          },
          %{
            "id" => "pro",
            "name" => "Pro Package",
            "credits" => 25,
            "price_cents" => 3000,
            "description" => "Best value for regular users"
          }
        ]
      }
    })
  end

  defmodule PurchaseRequest do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "PurchaseRequest",
      description:
        "Request to purchase credits. Supports both 'package_id' (canonical) and 'package' (legacy) field names.",
      type: :object,
      properties: %{
        package_id: %Schema{
          type: :string,
          description: "Package identifier to purchase (canonical field name)",
          enum: ["starter", "pro"]
        },
        package: %Schema{
          type: :string,
          description: "Package identifier to purchase (legacy alias for package_id)",
          enum: ["starter", "pro"]
        },
        payment_method: %Schema{type: :string, description: "Payment method identifier"}
      },
      # Either package_id OR package is required (but not specified via anyOf since OpenApiSpex doesn't support it well)
      required: [],
      example: %{
        "package_id" => "pro",
        "payment_method" => "card_123"
      }
    })
  end

  defmodule PurchaseResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "PurchaseResponse",
      description: "Response for credit purchase",
      type: :object,
      properties: %{
        status: %Schema{type: :string, description: "Purchase status"},
        message: %Schema{type: :string, description: "Status message"}
      },
      required: [:status, :message],
      example: %{
        "status" => "pending",
        "message" => "Purchase processing not yet implemented"
      }
    })
  end

  defmodule BalanceResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "BalanceResponse",
      description: "Response containing credit balance and usage information",
      type: :object,
      properties: %{
        balance: %Schema{type: :integer, description: "Current credit balance"},
        usage_summary: %Schema{
          type: :object,
          properties: %{
            current_balance: %Schema{type: :integer, description: "Current balance"},
            recent_transactions: %Schema{
              type: :array,
              items: %Schema{
                type: :object,
                properties: %{
                  id: %Schema{type: :string, description: "Transaction ID"},
                  amount: %Schema{type: :integer, description: "Transaction amount (negative for usage)"},
                  type: %Schema{type: :string, description: "Transaction type"},
                  description: %Schema{type: :string, description: "Transaction description"},
                  timestamp: %Schema{type: :string, format: :"date-time", description: "Transaction timestamp"}
                }
              }
            }
          }
        }
      },
      required: [:balance, :usage_summary],
      example: %{
        "balance" => 2500,
        "usage_summary" => %{
          "current_balance" => 2500,
          "recent_transactions" => [
            %{
              "id" => "txn_123",
              "amount" => -10,
              "type" => "usage",
              "description" => "API call",
              "timestamp" => "2024-01-15T10:30:00Z"
            }
          ]
        }
      }
    })
  end

  operation(:packages,
    summary: "Get available credit packages",
    description: "Retrieves the list of available credit packages for purchase",
    responses: %{
      200 => {"Credit packages retrieved successfully", "application/json", PackageResponse}
    }
  )

  @doc """
  Retrieves available credit packages.

  Maps internal package names to user-facing names:
  - "basic" -> "starter"
  - "standard" -> "pro"

  Returns price in cents (price_cents) for consistency with credit system.
  """
  def packages(conn, _params) do
    # Get plans from LedgerIntegration
    plans = LedgerIntegration.get_plans()

    # Map internal names to user-facing names and format as array
    packages =
      Enum.filter(
        [
          if Map.get(plans, :basic) do
            %{
              id: "starter",
              name: "Starter Package",
              credits: plans.basic.credits,
              price_cents: trunc((plans.basic.price || 10.0) * 100),
              description: Map.get(plans.basic, :description, "Perfect for getting started with website analysis")
            }
          end,
          if Map.get(plans, :standard) do
            %{
              id: "pro",
              name: "Pro Package",
              credits: plans.standard.credits,
              price_cents: trunc((plans.standard.price || 30.0) * 100),
              description: Map.get(plans.standard, :description, "Best value for regular users")
            }
          end
        ],
        & &1
      )

    # Map "basic" to "starter"
    # Convert price to cents if it's in dollars
    # Map "standard" to "pro"
    # Convert price to cents if it's in dollars

    # Remove nil entries

    json(conn, %{packages: packages})
  end

  operation(:purchase,
    summary: "Purchase credits",
    description: "Purchase a credit package (placeholder for Dodo integration)",
    request_body: {"Purchase request", "application/json", PurchaseRequest, required: true},
    responses: %{
      200 => {"Purchase initiated", "application/json", PurchaseResponse}
    }
  )

  @doc """
  Initiates a credit purchase via the LedgerIntegration billing flow.

  Supports both 'package_id' (canonical) and 'package' (legacy) field names.
  Validates the package, resolves the internal plan, and delegates to
  LedgerIntegration for the actual purchase processing.
  """
  def purchase(conn, params) do
    # Support both 'package_id' (canonical) and 'package' (legacy) field names
    package_id = params["package_id"] || params["package"]

    with {:package, id} when is_binary(id) <- {:package, package_id},
         {:plan, plan_atom} when plan_atom in [:basic, :standard] <- {:plan, map_package_to_plan(id)},
         workspace = conn.assigns.workspace,
         {:ok, result} <- LedgerIntegration.purchase_credits(workspace.id, plan_atom) do
      json(conn, %{
        status: "success",
        message: "Purchase of #{id} package completed successfully.",
        credits_added: Map.get(result, :credits_added, 0),
        transaction_id: Map.get(result, :transaction_id)
      })
    else
      {:package, nil} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "invalid_package",
            message: "Package identifier is required. Use 'package_id' (preferred) or 'package' field."
          }
        })

      {:plan, nil} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "unknown_package",
            message: "Unknown package identifier. Valid values: 'starter', 'pro'."
          }
        })

      {:error, :insufficient_funds} ->
        conn
        |> put_status(:payment_required)
        |> json(%{error: %{code: "payment_failed", message: "Payment processing failed."}})

      {:error, reason} ->
        require Logger

        Logger.error("Credit purchase failed: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: %{code: "purchase_failed", message: "Purchase processing failed."}})
    end
  end

  defp map_package_to_plan("starter"), do: :basic
  defp map_package_to_plan("pro"), do: :standard
  defp map_package_to_plan(_), do: nil

  operation(:balance,
    summary: "Get credit balance",
    description: "Retrieves the current credit balance and usage summary for the workspace",
    parameters: [
      period: [
        in: :query,
        type: :string,
        description: "Time period for usage summary (e.g., '30d', '7d')",
        required: false,
        example: "30d"
      ]
    ],
    responses: %{
      200 => {"Balance retrieved successfully", "application/json", BalanceResponse}
    }
  )

  @doc """
  Retrieves credit balance and usage summary for the workspace.

  Gets the workspace from conn.assigns.workspace and fetches:
  - Current balance via LedgerIntegration.get_balance/1
  - Usage summary via LedgerIntegration.get_usage_summary/2
  """
  def balance(conn, params) do
    # Get workspace from conn.assigns (set by authentication)
    workspace = conn.assigns.workspace

    # Get period from params, default to 30 days
    period = Map.get(params, "period", "30d")

    # Get balance from LedgerIntegration
    case LedgerIntegration.get_balance(workspace.id) do
      {:ok, balance} ->
        # Get usage summary
        case LedgerIntegration.get_usage_summary(workspace.id, period) do
          {:ok, usage_summary} ->
            json(conn, %{
              balance: balance,
              usage_summary: usage_summary
            })

          {:error, reason} ->
            conn
            |> put_status(:internal_server_error)
            |> json(%{error: "Failed to retrieve usage summary", details: reason})
        end

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to retrieve balance", details: reason})
    end
  end
end
