defmodule SparklineWeb.Schemas.CreditApi do
  @moduledoc """
  OpenAPI schemas for Credit System API

  Defines schemas for credit balance, package purchase, and webhook handling.
  Matches existing Sparkline error response patterns.
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  # =============================
  # Request Schemas
  # =============================

  defmodule PurchaseRequest do
    @moduledoc """
    Request schema for initiating a credit package purchase.
    Supports both 'package_id' (canonical) and 'package' (legacy) field names.
    """

    OpenApiSpex.schema(%{
      title: "CreditPurchaseRequest",
      description: "Request to purchase a credit package",
      type: :object,
      oneOf: [
        %Schema{
          type: :object,
          required: [:package_id],
          properties: %{
            package_id: %Schema{
              type: :string,
              description: "Package identifier (starter or pro)",
              enum: ["starter", "pro"],
              example: "starter"
            }
          }
        },
        %Schema{
          type: :object,
          required: [:package],
          properties: %{
            package: %Schema{
              type: :string,
              description: "Package identifier (legacy alias for package_id)",
              enum: ["starter", "pro"],
              example: "starter"
            }
          }
        }
      ],
      properties: %{
        package_id: %Schema{
          type: :string,
          description: "Package identifier (starter or pro) - canonical field name",
          enum: ["starter", "pro"],
          example: "starter"
        },
        package: %Schema{
          type: :string,
          description: "Package identifier (legacy alias for package_id)",
          enum: ["starter", "pro"],
          example: "starter"
        },
        success_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to redirect after successful payment",
          example: "https://app.example.com/credits/success"
        },
        cancel_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to redirect if payment is cancelled",
          example: "https://app.example.com/credits"
        }
      },
      example: %{
        package_id: "starter",
        success_url: "https://app.sparkline.ai/credits/success",
        cancel_url: "https://app.sparkline.ai/credits"
      }
    })
  end

  # =============================
  # Response Schemas
  # =============================

  defmodule CreditPackage do
    @moduledoc """
    Schema for a credit package definition.
    Uses integer types for credits and price_cents to ensure consistency.
    """

    OpenApiSpex.schema(%{
      title: "CreditPackage",
      description: "Credit package details",
      type: :object,
      required: [:id, :name, :credits, :price_cents],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Package identifier",
          example: "starter"
        },
        name: %Schema{
          type: :string,
          description: "Display name of the package",
          example: "Starter Package"
        },
        credits: %Schema{
          type: :integer,
          description: "Number of credits in the package",
          example: 6,
          minimum: 1
        },
        price_cents: %Schema{
          type: :integer,
          description: "Price in cents (USD)",
          example: 1000,
          minimum: 0
        },
        description: %Schema{
          type: :string,
          description: "Package description",
          example: "Perfect for getting started with website analysis"
        }
      }
    })
  end

  defmodule CreditBalanceResponse do
    @moduledoc """
    Response schema for credit balance query.
    Wraps balance data in standard {data: ...} envelope.
    Uses integer for credits to ensure consistency.
    """

    OpenApiSpex.schema(%{
      title: "CreditBalanceResponse",
      description: "Credit balance response wrapped in data envelope",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:balance, :workspace_id],
          properties: %{
            balance: %Schema{
              type: :integer,
              description: "Current credit balance",
              example: 4,
              minimum: 0
            },
            workspace_id: %Schema{
              type: :string,
              format: :uuid,
              description: "Workspace UUID",
              example: "550e8400-e29b-41d4-a716-446655440000"
            },
            packages_available: %Schema{
              type: :array,
              description: "Available packages for purchase",
              items: CreditPackage
            },
            last_transaction: %Schema{
              type: :object,
              description: "Details of the last credit transaction",
              nullable: true,
              properties: %{
                type: %Schema{
                  type: :string,
                  enum: ["credit", "debit"],
                  description: "Transaction type",
                  example: "debit"
                },
                amount: %Schema{
                  type: :integer,
                  description: "Transaction amount in credits",
                  example: 1
                },
                timestamp: %Schema{
                  type: :string,
                  format: :"date-time",
                  description: "Transaction timestamp",
                  example: "2024-01-15T10:30:00Z"
                }
              }
            }
          }
        }
      },
      example: %{
        data: %{
          balance: 4,
          workspace_id: "550e8400-e29b-41d4-a716-446655440000",
          packages_available: [
            %{
              id: "starter",
              name: "Starter Package",
              credits: 6,
              price_cents: 1000,
              description: "Perfect for getting started"
            },
            %{
              id: "pro",
              name: "Pro Package",
              credits: 25,
              price_cents: 3000,
              description: "Best value for regular users"
            }
          ]
        }
      }
    })
  end

  defmodule PurchaseResponse do
    @moduledoc """
    Response schema for successful purchase initiation.
    Wraps response in standard {data: ...} envelope.
    """

    OpenApiSpex.schema(%{
      title: "CreditPurchaseResponse",
      description: "Response with checkout URL for completing purchase",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:checkout_url, :session_id, :package_id],
          properties: %{
            checkout_url: %Schema{
              type: :string,
              format: :uri,
              description: "Stripe Checkout URL to complete payment",
              example: "https://checkout.stripe.com/pay/cs_test_123"
            },
            session_id: %Schema{
              type: :string,
              description: "Stripe Checkout session ID",
              example: "cs_test_a1b2c3d4e5"
            },
            package_id: %Schema{
              type: :string,
              description: "Package being purchased",
              example: "starter"
            },
            expires_at: %Schema{
              type: :string,
              format: :"date-time",
              description: "Checkout session expiration time",
              example: "2024-01-15T11:00:00Z"
            }
          }
        }
      },
      example: %{
        data: %{
          checkout_url: "https://checkout.stripe.com/pay/cs_test_xyz",
          session_id: "cs_test_xyz",
          package_id: "starter",
          expires_at: "2024-01-15T11:00:00Z"
        }
      }
    })
  end

  defmodule WebhookResponse do
    @moduledoc """
    Response schema for webhook acknowledgment.
    Wraps response in standard {data: ...} envelope.
    Uses integer types for credit counts.
    """

    OpenApiSpex.schema(%{
      title: "WebhookResponse",
      description: "Webhook processing acknowledgment",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:status],
          properties: %{
            status: %Schema{
              type: :string,
              description: "Processing status",
              enum: ["received", "processed", "skipped"],
              example: "processed"
            },
            message: %Schema{
              type: :string,
              description: "Optional status message",
              example: "Credits applied successfully"
            },
            credits_added: %Schema{
              type: :integer,
              description: "Number of credits added (if applicable)",
              example: 6,
              minimum: 0
            },
            idempotent: %Schema{
              type: :boolean,
              description: "True if this was a duplicate webhook (already processed)",
              example: false
            }
          }
        }
      },
      example: %{
        data: %{
          status: "processed",
          message: "Credits applied successfully",
          credits_added: 6,
          idempotent: false
        }
      }
    })
  end

  defmodule WebhookRequest do
    @moduledoc """
    Request schema for credit webhook events from payment providers.

    Uses simplified contract with package_id, workspace_id, and provider_event_id.
    The provider_event_id is used for idempotency checks to prevent duplicate processing.
    """

    OpenApiSpex.schema(%{
      title: "WebhookRequest",
      description: "Simplified payment webhook event payload",
      type: :object,
      required: [:package_id, :workspace_id, :provider_event_id],
      properties: %{
        package_id: %Schema{
          type: :string,
          description: "Package identifier ('starter' or 'pro')",
          enum: ["starter", "pro"],
          example: "starter"
        },
        workspace_id: %Schema{
          type: :string,
          format: :uuid,
          description: "UUID of the workspace to receive credits",
          example: "550e8400-e29b-41d4-a716-446655440000"
        },
        provider_event_id: %Schema{
          type: :string,
          description: "Provider's unique event ID for idempotency checks",
          example: "evt_1abc2def3ghi4jkl"
        },
        amount_cents: %Schema{
          type: :integer,
          nullable: true,
          description: "Payment amount in cents (optional, for validation)",
          example: 1000,
          minimum: 0
        },
        provider: %Schema{
          type: :string,
          nullable: true,
          description: "Payment provider name",
          enum: ["stripe", "paypal", "dodo"],
          example: "stripe"
        }
      },
      example: %{
        package_id: "starter",
        workspace_id: "550e8400-e29b-41d4-a716-446655440000",
        provider_event_id: "evt_1abc2def3ghi4jkl",
        amount_cents: 1000,
        provider: "stripe"
      }
    })
  end

  # =============================
  # Error Response Schema
  # =============================

  defmodule CreditError do
    @moduledoc """
    Error response schema matching existing Sparkline error format.

    Format: `%{error: %{code: "...", message: "...", details: %{...}}}`
    """

    OpenApiSpex.schema(%{
      title: "CreditErrorResponse",
      description: "Error response for credit operations",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :object,
          required: [:code, :message],
          properties: %{
            code: %Schema{
              type: :string,
              description: "Error code for programmatic handling",
              enum: ["insufficient_credits", "invalid_package", "payment_failed", "webhook_error", "unauthorized"],
              example: "insufficient_credits"
            },
            message: %Schema{
              type: :string,
              description: "Human-readable error message",
              example: "Insufficient credits. Please purchase more credits to continue."
            },
            details: %Schema{
              type: :object,
              description: "Additional error context",
              additionalProperties: true,
              nullable: true,
              properties: %{
                current_balance: %Schema{
                  type: :integer,
                  description: "Current credit balance",
                  example: 0,
                  minimum: 0
                },
                required_credits: %Schema{
                  type: :integer,
                  description: "Credits required for operation",
                  example: 2,
                  minimum: 1
                },
                available_packages: %Schema{
                  type: :array,
                  description: "Available packages to purchase",
                  items: %Schema{type: :string}
                }
              }
            }
          }
        }
      },
      example: %{
        error: %{
          code: "insufficient_credits",
          message: "Not enough credits to perform analysis. You have 0 credits, but 2 are required.",
          details: %{
            current_balance: 0,
            required_credits: 2,
            available_packages: ["starter", "pro"]
          }
        }
      }
    })
  end

  # =============================
  # Additional Helper Schemas
  # =============================

  defmodule CreditTransaction do
    @moduledoc """
    Schema for individual credit transaction history.
    """

    OpenApiSpex.schema(%{
      title: "CreditTransaction",
      description: "Credit transaction record",
      type: :object,
      required: [:id, :type, :amount, :balance_after, :timestamp],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Transaction ID",
          example: "txn_123456"
        },
        type: %Schema{
          type: :string,
          description: "Transaction type",
          enum: ["credit", "debit"],
          example: "debit"
        },
        amount: %Schema{
          type: :integer,
          description: "Amount of credits",
          example: 2,
          minimum: 1
        },
        balance_after: %Schema{
          type: :integer,
          description: "Balance after transaction",
          example: 4,
          minimum: 0
        },
        description: %Schema{
          type: :string,
          description: "Transaction description",
          example: "Website analysis - example.com"
        },
        timestamp: %Schema{
          type: :string,
          format: :"date-time",
          description: "Transaction timestamp",
          example: "2024-01-15T10:30:00Z"
        }
      }
    })
  end

  defmodule CreditHistoryResponse do
    @moduledoc """
    Response schema for credit transaction history.
    Wraps history in standard {data: ...} envelope.
    Uses integer types for all credit amounts.
    """

    OpenApiSpex.schema(%{
      title: "CreditHistoryResponse",
      description: "Credit transaction history response",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:transactions, :current_balance],
          properties: %{
            current_balance: %Schema{
              type: :integer,
              description: "Current credit balance",
              example: 4,
              minimum: 0
            },
            transactions: %Schema{
              type: :array,
              description: "List of credit transactions",
              items: CreditTransaction
            },
            pagination: %Schema{
              type: :object,
              description: "Pagination metadata",
              properties: %{
                page: %Schema{type: :integer, example: 1, minimum: 1},
                per_page: %Schema{type: :integer, example: 20, minimum: 1},
                total: %Schema{type: :integer, example: 45, minimum: 0}
              }
            }
          }
        }
      },
      example: %{
        data: %{
          current_balance: 4,
          transactions: [
            %{
              id: "txn_123",
              type: "debit",
              amount: 2,
              balance_after: 4,
              description: "Website analysis - example.com",
              timestamp: "2024-01-15T10:30:00Z"
            },
            %{
              id: "txn_122",
              type: "credit",
              amount: 6,
              balance_after: 6,
              description: "Starter package purchase",
              timestamp: "2024-01-15T09:00:00Z"
            }
          ],
          pagination: %{
            page: 1,
            per_page: 20,
            total: 2
          }
        }
      }
    })
  end
end