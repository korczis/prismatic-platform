defmodule PrismaticWeb.Schemas.PrepaidCreditsSchemas do
  @moduledoc """
  OpenAPI schemas for Prepaid Credits API

  Defines strict request/response schemas for the prepaid credits system.
  Supports credit package purchases, wallet balance tracking, usage summaries,
  and webhook processing for Lovable integration.

  ## Design Principles

  - Type safety for frontend integration
  - Clear field descriptions for developer experience
  - Validation constraints matching business rules
  - Consistent error response format
  - Support for both starter ($10/6 credits) and pro ($30/25 credits) packages
  - Idempotent webhook processing
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  defmodule CreditPackage do
    @moduledoc """
    Represents an available credit package for purchase.

    Packages are predefined with fixed credit amounts and USD pricing.
    """

    OpenApiSpex.schema(%{
      title: "CreditPackage",
      description: "Available credit package for purchase with fixed pricing",
      type: :object,
      required: [:id, :name, :credits, :price_cents, :display_price],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Unique package identifier (e.g., 'starter', 'pro')",
          pattern: "^[a-z_]+$",
          minLength: 1,
          maxLength: 50,
          example: "starter"
        },
        name: %Schema{
          type: :string,
          description: "Display name for the package",
          minLength: 1,
          maxLength: 100,
          example: "Starter Package"
        },
        credits: %Schema{
          type: :integer,
          description: "Number of API credits included in the package",
          minimum: 1,
          maximum: 10_000,
          example: 6
        },
        price_cents: %Schema{
          type: :integer,
          description: "Price in USD cents (e.g., 1000 = $10.00)",
          minimum: 100,
          maximum: 1_000_000,
          example: 1000
        },
        display_price: %Schema{
          type: :string,
          description: "Formatted price string for display (e.g., '$10.00')",
          pattern: "^\\$[0-9]+\\.[0-9]{2}$",
          example: "$10.00"
        },
        popular: %Schema{
          type: :boolean,
          description: "Whether this package should be highlighted as popular",
          default: false,
          example: false
        },
        description: %Schema{
          type: :string,
          description: "Optional marketing description of the package",
          maxLength: 500,
          example: "Perfect for getting started with content optimization"
        }
      },
      example: %{
        id: "starter",
        name: "Starter Package",
        credits: 6,
        price_cents: 1000,
        display_price: "$10.00",
        popular: false,
        description: "Perfect for getting started with content optimization"
      }
    })
  end

  defmodule WalletBalance do
    @moduledoc """
    Current wallet balance and usage information for an API key.

    Tracks available credits, total usage, and recent activity.
    """

    OpenApiSpex.schema(%{
      title: "WalletBalance",
      description: "Current credit balance and usage statistics",
      type: :object,
      required: [:balance, :total_purchased, :total_used],
      properties: %{
        balance: %Schema{
          type: :integer,
          description: "Current available credit balance",
          minimum: 0,
          example: 19
        },
        total_purchased: %Schema{
          type: :integer,
          description: "Total credits purchased lifetime",
          minimum: 0,
          example: 25
        },
        total_used: %Schema{
          type: :integer,
          description: "Total credits consumed lifetime",
          minimum: 0,
          example: 6
        },
        last_purchase_at: %Schema{
          type: :string,
          format: :datetime,
          description: "Timestamp of most recent purchase (ISO 8601)",
          example: "2025-01-09T10:30:00Z"
        },
        last_used_at: %Schema{
          type: :string,
          format: :datetime,
          description: "Timestamp of most recent usage (ISO 8601)",
          example: "2025-01-09T11:45:00Z"
        },
        api_key_created_at: %Schema{
          type: :string,
          format: :datetime,
          description: "When the API key was first created (ISO 8601)",
          example: "2025-01-01T00:00:00Z"
        }
      },
      example: %{
        balance: 19,
        total_purchased: 25,
        total_used: 6,
        last_purchase_at: "2025-01-09T10:30:00Z",
        last_used_at: "2025-01-09T11:45:00Z",
        api_key_created_at: "2025-01-01T00:00:00Z"
      }
    })
  end

  defmodule CheckoutStartRequest do
    @moduledoc """
    Request to initiate a credit package purchase.

    Specifies the package and optional success/cancel URLs for payment flow.
    """

    OpenApiSpex.schema(%{
      title: "CheckoutStartRequest",
      description: "Request to begin credit package purchase flow",
      type: :object,
      required: [:package_id],
      properties: %{
        package_id: %Schema{
          type: :string,
          description: "ID of the package to purchase (e.g., 'starter', 'pro')",
          enum: ["starter", "pro"],
          example: "starter"
        },
        success_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to redirect after successful payment (optional, defaults to Lovable dashboard)",
          maxLength: 2000,
          example: "https://app.lovable.dev/dashboard?purchase=success"
        },
        cancel_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to redirect if payment is cancelled (optional, defaults to Lovable dashboard)",
          maxLength: 2000,
          example: "https://app.lovable.dev/dashboard?purchase=cancelled"
        },
        metadata: %Schema{
          type: :object,
          description: "Optional metadata to attach to the purchase for tracking",
          additionalProperties: %Schema{type: :string},
          maxProperties: 10,
          example: %{
            source: "dashboard",
            campaign: "new_year_2025"
          }
        }
      },
      example: %{
        package_id: "starter",
        success_url: "https://app.lovable.dev/dashboard?purchase=success",
        cancel_url: "https://app.lovable.dev/dashboard?purchase=cancelled",
        metadata: %{
          source: "dashboard"
        }
      }
    })
  end

  defmodule CheckoutStartResponse do
    @moduledoc """
    Response after successfully initiating a purchase.

    Contains the payment URL and session information.
    """

    OpenApiSpex.schema(%{
      title: "CheckoutStartResponse",
      description: "Successful checkout initiation response",
      type: :object,
      required: [:checkout_url, :session_id, :expires_at],
      properties: %{
        checkout_url: %Schema{
          type: :string,
          format: :uri,
          description: "Stripe Checkout URL to redirect the user to",
          example: "https://checkout.stripe.com/c/pay/cs_test_abc123"
        },
        session_id: %Schema{
          type: :string,
          description: "Stripe Checkout session ID for tracking",
          pattern: "^cs_(test_|live_)[a-zA-Z0-9]+$",
          example: "cs_test_abc123xyz"
        },
        expires_at: %Schema{
          type: :string,
          format: :datetime,
          description: "When the checkout session expires (ISO 8601, typically 24 hours)",
          example: "2025-01-10T10:30:00Z"
        },
        package: %Schema{
          type: :object,
          description: "Details of the package being purchased",
          properties: %{
            id: %Schema{type: :string, example: "starter"},
            name: %Schema{type: :string, example: "Starter Package"},
            credits: %Schema{type: :integer, example: 6},
            display_price: %Schema{type: :string, example: "$10.00"}
          }
        }
      },
      example: %{
        checkout_url: "https://checkout.stripe.com/c/pay/cs_test_abc123",
        session_id: "cs_test_abc123xyz",
        expires_at: "2025-01-10T10:30:00Z",
        package: %{
          id: "starter",
          name: "Starter Package",
          credits: 6,
          display_price: "$10.00"
        }
      }
    })
  end

  defmodule WebhookAckResponse do
    @moduledoc """
    Acknowledgment response for webhook processing.

    Confirms successful credit addition with idempotency handling.
    """

    OpenApiSpex.schema(%{
      title: "WebhookAckResponse",
      description: "Webhook processing acknowledgment",
      type: :object,
      required: [:success, :credits_added],
      properties: %{
        success: %Schema{
          type: :boolean,
          description: "Whether the webhook was successfully processed",
          example: true
        },
        credits_added: %Schema{
          type: :integer,
          description: "Number of credits added (0 if already processed)",
          minimum: 0,
          example: 6
        },
        new_balance: %Schema{
          type: :integer,
          description: "Updated credit balance after processing",
          minimum: 0,
          example: 25
        },
        idempotent: %Schema{
          type: :boolean,
          description: "Whether this was a duplicate webhook (already processed)",
          default: false,
          example: false
        },
        session_id: %Schema{
          type: :string,
          description: "Stripe session ID that was processed",
          example: "cs_test_abc123xyz"
        },
        processed_at: %Schema{
          type: :string,
          format: :datetime,
          description: "When the webhook was processed (ISO 8601)",
          example: "2025-01-09T10:35:00Z"
        }
      },
      example: %{
        success: true,
        credits_added: 6,
        new_balance: 25,
        idempotent: false,
        session_id: "cs_test_abc123xyz",
        processed_at: "2025-01-09T10:35:00Z"
      }
    })
  end

  defmodule StandardError do
    @moduledoc """
    Consistent error response format for all API errors.

    Provides machine-readable codes and human-friendly messages.
    """

    OpenApiSpex.schema(%{
      title: "StandardError",
      description: "Standard error response format",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :object,
          required: [:code, :message],
          properties: %{
            code: %Schema{
              type: :string,
              description: "Machine-readable error code",
              enum: [
                "insufficient_credits",
                "invalid_api_key",
                "invalid_package",
                "payment_failed",
                "webhook_verification_failed",
                "rate_limit_exceeded",
                "internal_error"
              ],
              example: "insufficient_credits"
            },
            message: %Schema{
              type: :string,
              description: "Human-readable error message",
              minLength: 1,
              maxLength: 500,
              example: "Insufficient credits. Current balance: 0, required: 1"
            },
            details: %Schema{
              type: :object,
              description: "Additional error context and guidance",
              additionalProperties: true,
              example: %{
                current_balance: 0,
                required_credits: 1,
                purchase_url: "/api/v1/prepaid/checkout"
              }
            },
            request_id: %Schema{
              type: :string,
              description: "Unique request ID for debugging",
              example: "req_abc123xyz"
            }
          }
        },
        status: %Schema{
          type: :integer,
          description: "HTTP status code",
          minimum: 400,
          maximum: 599,
          example: 402
        }
      },
      example: %{
        error: %{
          code: "insufficient_credits",
          message: "Insufficient credits. Current balance: 0, required: 1",
          details: %{
            current_balance: 0,
            required_credits: 1,
            purchase_url: "/api/v1/prepaid/checkout"
          },
          request_id: "req_abc123xyz"
        },
        status: 402
      }
    })
  end

  defmodule UsageSummary do
    @moduledoc """
    Summary of recent credit usage for analytics and tracking.

    Provides daily/weekly/monthly breakdowns and trends.
    """

    OpenApiSpex.schema(%{
      title: "UsageSummary",
      description: "Credit usage summary and analytics",
      type: :object,
      required: [:period, :total_used, :daily_breakdown],
      properties: %{
        period: %Schema{
          type: :string,
          description: "Time period for the summary",
          enum: ["day", "week", "month"],
          example: "week"
        },
        total_used: %Schema{
          type: :integer,
          description: "Total credits used in the period",
          minimum: 0,
          example: 42
        },
        daily_breakdown: %Schema{
          type: :array,
          description: "Daily usage breakdown",
          items: %Schema{
            type: :object,
            required: [:date, :credits_used],
            properties: %{
              date: %Schema{
                type: :string,
                format: :date,
                description: "Date (YYYY-MM-DD)",
                example: "2025-01-09"
              },
              credits_used: %Schema{
                type: :integer,
                description: "Credits used on this date",
                minimum: 0,
                example: 6
              }
            }
          },
          example: [
            %{date: "2025-01-09", credits_used: 6},
            %{date: "2025-01-08", credits_used: 12},
            %{date: "2025-01-07", credits_used: 8}
          ]
        },
        average_daily: %Schema{
          type: :number,
          format: :float,
          description: "Average daily usage in the period",
          minimum: 0,
          example: 6.0
        },
        peak_day: %Schema{
          type: :object,
          description: "Day with highest usage",
          properties: %{
            date: %Schema{type: :string, format: :date, example: "2025-01-08"},
            credits_used: %Schema{type: :integer, example: 12}
          }
        },
        trend: %Schema{
          type: :string,
          description: "Usage trend indicator",
          enum: ["increasing", "decreasing", "stable"],
          example: "stable"
        }
      },
      example: %{
        period: "week",
        total_used: 42,
        daily_breakdown: [
          %{date: "2025-01-09", credits_used: 6},
          %{date: "2025-01-08", credits_used: 12},
          %{date: "2025-01-07", credits_used: 8}
        ],
        average_daily: 6.0,
        peak_day: %{
          date: "2025-01-08",
          credits_used: 12
        },
        trend: "stable"
      }
    })
  end

  defmodule CreditTransaction do
    @moduledoc """
    Individual credit transaction record for audit trail.

    Tracks purchases, usage, and adjustments with full context.
    """

    OpenApiSpex.schema(%{
      title: "CreditTransaction",
      description: "Individual credit transaction record",
      type: :object,
      required: [:id, :type, :amount, :balance_after, :created_at],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Unique transaction identifier",
          format: :uuid,
          example: "550e8400-e29b-41d4-a716-446655440000"
        },
        type: %Schema{
          type: :string,
          description: "Type of transaction",
          enum: ["purchase", "usage", "refund", "adjustment", "expiry"],
          example: "purchase"
        },
        amount: %Schema{
          type: :integer,
          description: "Credit amount (positive for additions, negative for usage)",
          example: 6
        },
        balance_after: %Schema{
          type: :integer,
          description: "Credit balance after this transaction",
          minimum: 0,
          example: 25
        },
        created_at: %Schema{
          type: :string,
          format: :datetime,
          description: "Transaction timestamp (ISO 8601)",
          example: "2025-01-09T10:30:00Z"
        },
        description: %Schema{
          type: :string,
          description: "Human-readable description of the transaction",
          maxLength: 200,
          example: "Purchased Starter Package (6 credits)"
        },
        metadata: %Schema{
          type: :object,
          description: "Additional transaction context",
          additionalProperties: true,
          example: %{
            package_id: "starter",
            stripe_session_id: "cs_test_abc123",
            payment_method: "card"
          }
        },
        reference_id: %Schema{
          type: :string,
          description: "External reference (e.g., Stripe session ID, API request ID)",
          maxLength: 200,
          example: "cs_test_abc123"
        }
      },
      example: %{
        id: "550e8400-e29b-41d4-a716-446655440000",
        type: "purchase",
        amount: 6,
        balance_after: 25,
        created_at: "2025-01-09T10:30:00Z",
        description: "Purchased Starter Package (6 credits)",
        metadata: %{
          package_id: "starter",
          stripe_session_id: "cs_test_abc123",
          payment_method: "card"
        },
        reference_id: "cs_test_abc123"
      }
    })
  end

  defmodule PackageListResponse do
    @moduledoc """
    Response containing list of available credit packages.
    """

    OpenApiSpex.schema(%{
      title: "PackageListResponse",
      description: "List of available credit packages",
      type: :object,
      required: [:packages],
      properties: %{
        packages: %Schema{
          type: :array,
          description: "Available credit packages",
          items: CreditPackage,
          minItems: 1,
          example: [
            %{
              id: "starter",
              name: "Starter Package",
              credits: 6,
              price_cents: 1000,
              display_price: "$10.00",
              popular: false,
              description: "Perfect for getting started"
            },
            %{
              id: "pro",
              name: "Pro Package",
              credits: 25,
              price_cents: 3000,
              display_price: "$30.00",
              popular: true,
              description: "Best value for regular users"
            }
          ]
        },
        currency: %Schema{
          type: :string,
          description: "Currency code for all prices",
          default: "USD",
          example: "USD"
        }
      }
    })
  end

  defmodule TransactionHistoryResponse do
    @moduledoc """
    Response containing transaction history with pagination.
    """

    OpenApiSpex.schema(%{
      title: "TransactionHistoryResponse",
      description: "Paginated credit transaction history",
      type: :object,
      required: [:transactions, :pagination],
      properties: %{
        transactions: %Schema{
          type: :array,
          description: "List of credit transactions",
          items: CreditTransaction
        },
        pagination: %Schema{
          type: :object,
          required: [:page, :per_page, :total_pages, :total_count],
          properties: %{
            page: %Schema{type: :integer, minimum: 1, example: 1},
            per_page: %Schema{type: :integer, minimum: 1, maximum: 100, example: 20},
            total_pages: %Schema{type: :integer, minimum: 0, example: 3},
            total_count: %Schema{type: :integer, minimum: 0, example: 57}
          }
        },
        summary: %Schema{
          type: :object,
          description: "Summary statistics for the queried period",
          properties: %{
            total_purchased: %Schema{type: :integer, example: 31},
            total_used: %Schema{type: :integer, example: 12},
            net_change: %Schema{type: :integer, example: 19}
          }
        }
      }
    })
  end
end
