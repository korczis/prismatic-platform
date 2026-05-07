defmodule SparklineWeb.Schemas.BillingApi do
  @moduledoc """
  OpenAPI schemas for Billing API

  Defines strict request/response schemas for all billing and subscription endpoints.
  Used for OpenAPI documentation and request/response validation in Swagger UI.

  ## Design Principles

  - Complete billing lifecycle coverage
  - Strict validation for financial operations
  - Clear financial field descriptions
  - Rich examples for payment testing
  - Comprehensive error handling
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  # =============================
  # Request Schemas
  # =============================

  defmodule UsageQueryParams do
    @moduledoc """
    Query parameters for usage metrics retrieval.

    Allows filtering usage data by date range.
    """

    OpenApiSpex.schema(%{
      title: "UsageQueryParams",
      description: "Query parameters for usage endpoint",
      type: :object,
      properties: %{
        start_date: %Schema{
          type: :string,
          format: :date,
          description: "Start date for usage period (ISO 8601)",
          example: "2025-01-01"
        },
        end_date: %Schema{
          type: :string,
          format: :date,
          description: "End date for usage period (ISO 8601)",
          example: "2025-01-31"
        }
      },
      example: %{
        start_date: "2025-01-01",
        end_date: "2025-01-31"
      }
    })
  end

  defmodule QuotaPathParams do
    @moduledoc """
    Path parameters for quota checking.

    Identifies the specific event type to check against limits.
    """

    OpenApiSpex.schema(%{
      title: "QuotaPathParams",
      description: "Path parameters for quota endpoint",
      type: :object,
      required: [:event_type],
      properties: %{
        event_type: %Schema{
          type: :string,
          description: "Event type to check quota for",
          enum: ["analysis", "image_analysis", "video_analysis"],
          example: "analysis"
        }
      }
    })
  end

  defmodule UpdateSubscriptionRequest do
    @moduledoc """
    Request schema for subscription plan changes.

    Updates the subscription to a different plan tier.
    """

    OpenApiSpex.schema(%{
      title: "UpdateSubscriptionRequest",
      description: "Subscription update request",
      type: :object,
      required: [:plan_id],
      properties: %{
        plan_id: %Schema{
          type: :string,
          description: "Target plan identifier",
          enum: ["basic", "standard"],
          example: "standard"
        }
      },
      example: %{
        plan_id: "standard"
      }
    })
  end

  defmodule CancelSubscriptionRequest do
    @moduledoc """
    Request schema for subscription cancellation.

    Cancels active subscription with optional immediate effect.
    """

    OpenApiSpex.schema(%{
      title: "CancelSubscriptionRequest",
      description: "Subscription cancellation request",
      type: :object,
      properties: %{
        immediate: %Schema{
          type: :boolean,
          description: "Cancel immediately vs end of period",
          default: false,
          example: false
        },
        reason: %Schema{
          type: :string,
          description: "Cancellation reason for analytics",
          enum: ["too_expensive", "not_using", "missing_features", "switching_provider", "other"],
          example: "not_using"
        }
      },
      example: %{
        immediate: false,
        reason: "switching_provider"
      }
    })
  end

  defmodule QuotaCheckRequest do
    @moduledoc """
    Request schema for checking quota availability.

    Verifies if the user has remaining quota for a specific event type.
    """

    OpenApiSpex.schema(%{
      title: "QuotaCheckRequest",
      description: "Quota availability check request",
      type: :object,
      required: [:event_type],
      properties: %{
        event_type: %Schema{
          type: :string,
          enum: ["analysis", "upload", "export", "api_call"],
          description: "Type of event to check quota for",
          example: "analysis"
        },
        quantity: %Schema{
          type: :integer,
          default: 1,
          minimum: 1,
          description: "Number of units to check availability for",
          example: 1
        }
      },
      example: %{
        event_type: "analysis",
        quantity: 1
      }
    })
  end

  defmodule CheckoutSessionRequest do
    @moduledoc """
    Request schema for creating checkout sessions.

    Initiates payment flow for credit packages or subscription upgrades.
    """

    OpenApiSpex.schema(%{
      title: "CheckoutSessionRequest",
      description: "Checkout session creation request",
      type: :object,
      required: [:package_id],
      properties: %{
        package_id: %Schema{
          type: :string,
          description: "Package identifier (starter or pro)",
          enum: ["starter", "pro"],
          default: "starter",
          example: "starter"
        },
        success_url: %Schema{
          type: :string,
          format: :uri,
          description: "Redirect URL after successful payment",
          example: "https://app.sparkline.ai/billing/success"
        },
        cancel_url: %Schema{
          type: :string,
          format: :uri,
          description: "Redirect URL if user cancels",
          example: "https://app.sparkline.ai/billing/cancel"
        }
      },
      example: %{
        package_id: "starter",
        success_url: "https://app.sparkline.ai/billing/success",
        cancel_url: "https://app.sparkline.ai/billing/cancel"
      }
    })
  end

  defmodule PaymentMethodRequest do
    @moduledoc """
    Request schema for adding payment methods.

    Adds a new payment method for billing.
    """

    OpenApiSpex.schema(%{
      title: "PaymentMethodRequest",
      description: "Payment method addition request",
      type: :object,
      required: [:payment_details],
      properties: %{
        payment_details: %Schema{
          type: :object,
          description: "Payment method details",
          oneOf: [
            %Schema{
              type: :object,
              title: "CardPaymentDetails",
              required: [:type, :card_number, :exp_month, :exp_year, :cvc],
              properties: %{
                type: %Schema{
                  type: :string,
                  enum: ["card"],
                  example: "card"
                },
                card_number: %Schema{
                  type: :string,
                  pattern: "^[0-9]{13,19}$",
                  description: "Card number without spaces",
                  example: "4242424242424242"
                },
                exp_month: %Schema{
                  type: :integer,
                  minimum: 1,
                  maximum: 12,
                  example: 12
                },
                exp_year: %Schema{
                  type: :integer,
                  minimum: 2025,
                  example: 2028
                },
                cvc: %Schema{
                  type: :string,
                  pattern: "^[0-9]{3,4}$",
                  example: "123"
                }
              }
            },
            %Schema{
              type: :object,
              title: "BankAccountDetails",
              required: [:type, :account_number, :routing_number],
              properties: %{
                type: %Schema{
                  type: :string,
                  enum: ["bank_account"],
                  example: "bank_account"
                },
                account_number: %Schema{
                  type: :string,
                  description: "Bank account number",
                  example: "000123456789"
                },
                routing_number: %Schema{
                  type: :string,
                  description: "Bank routing number",
                  example: "110000000"
                }
              }
            }
          ]
        }
      },
      example: %{
        payment_details: %{
          type: "card",
          card_number: "4242424242424242",
          exp_month: 12,
          exp_year: 2028,
          cvc: "123"
        }
      }
    })
  end

  defmodule DodoWebhookRequest do
    @moduledoc """
    Request schema for Dodo payment provider webhook.

    Handles payment events from Dodo billing provider.
    """

    OpenApiSpex.schema(%{
      title: "DodoWebhookRequest",
      description: "Dodo payment webhook payload",
      type: :object,
      required: [:event_id, :event_type, :workspace_id],
      properties: %{
        event_id: %Schema{
          type: :string,
          description: "Unique event identifier",
          example: "evt_1234567890"
        },
        event_type: %Schema{
          type: :string,
          enum: ["payment.succeeded", "payment.failed", "payment.refunded"],
          description: "Type of payment event",
          example: "payment.succeeded"
        },
        workspace_id: %Schema{
          type: :string,
          format: :uuid,
          description: "Target workspace UUID",
          example: "550e8400-e29b-41d4-a716-446655440000"
        },
        payment_id: %Schema{
          type: :string,
          description: "Payment transaction identifier",
          example: "pay_1234567890"
        },
        plan_id: %Schema{
          type: :string,
          description: "Plan identifier for the purchase",
          example: "professional",
          nullable: true
        },
        amount: %Schema{
          type: :integer,
          description: "Payment amount in cents",
          example: 9900,
          minimum: 0
        },
        currency: %Schema{
          type: :string,
          description: "ISO 4217 currency code",
          example: "usd"
        },
        failure_reason: %Schema{
          type: :string,
          description: "Reason for payment failure",
          example: "insufficient_funds",
          nullable: true
        },
        original_payment_id: %Schema{
          type: :string,
          description: "Original payment ID for refunds",
          example: "pay_original_123",
          nullable: true
        },
        refund_amount: %Schema{
          type: :integer,
          description: "Refund amount in cents",
          example: 4950,
          nullable: true
        },
        reason: %Schema{
          type: :string,
          description: "Reason for refund",
          example: "requested_by_customer",
          nullable: true
        },
        metadata: %Schema{
          type: :object,
          description: "Additional event metadata",
          additionalProperties: true,
          nullable: true
        }
      },
      example: %{
        event_id: "evt_1234567890",
        event_type: "payment.succeeded",
        workspace_id: "550e8400-e29b-41d4-a716-446655440000",
        payment_id: "pay_1234567890",
        plan_id: "professional",
        amount: 9900,
        currency: "usd",
        metadata: %{
          customer_email: "user@example.com",
          invoice_id: "inv_123"
        }
      }
    })
  end

  defmodule WebhookResponse do
    @moduledoc """
    Response schema for webhook processing.

    Confirms webhook was received and processed.
    Wraps response in standard {data: ...} envelope.
    """

    OpenApiSpex.schema(%{
      title: "WebhookResponse",
      description: "Webhook processing confirmation",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:status],
          properties: %{
            status: %Schema{
              type: :string,
              enum: ["success", "acknowledged", "skipped"],
              description: "Processing status",
              example: "success"
            },
            message: %Schema{
              type: :string,
              description: "Status message",
              example: "Credits successfully added to account"
            },
            credits_added: %Schema{
              type: :integer,
              description: "Number of credits added",
              example: 100,
              nullable: true,
              minimum: 0
            },
            credits_refunded: %Schema{
              type: :integer,
              description: "Number of credits refunded",
              example: 50,
              nullable: true,
              minimum: 0
            },
            new_balance: %Schema{
              type: :integer,
              description: "New credit balance",
              example: 150,
              nullable: true,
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
          status: "success",
          message: "Credits successfully added to account",
          credits_added: 100,
          new_balance: 250,
          idempotent: false
        }
      }
    })
  end

  # =============================
  # Response Schemas
  # =============================

  defmodule UsageResponse do
    @moduledoc """
    Response schema for usage metrics.

    Returns workspace usage summary for the specified period.
    """

    OpenApiSpex.schema(%{
      title: "UsageResponse",
      description: "Usage metrics response",
      type: :object,
      required: [:workspace_id, :period, :usage],
      properties: %{
        workspace_id: %Schema{
          type: :string,
          format: :uuid,
          description: "Workspace UUID",
          example: "550e8400-e29b-41d4-a716-446655440000"
        },
        period: %Schema{
          type: :object,
          required: [:start, :end],
          properties: %{
            start: %Schema{
              type: :string,
              format: :"date-time",
              description: "Period start timestamp",
              example: "2025-01-01T00:00:00Z"
            },
            end: %Schema{
              type: :string,
              format: :"date-time",
              description: "Period end timestamp",
              example: "2025-01-31T23:59:59Z"
            }
          }
        },
        usage: %Schema{
          type: :object,
          description: "Usage summary by event type",
          properties: %{
            analysis: %Schema{
              type: :integer,
              minimum: 0,
              description: "Number of analyses performed",
              example: 156
            },
            api_calls: %Schema{
              type: :integer,
              minimum: 0,
              description: "Total API calls made",
              example: 5892
            },
            storage: %Schema{
              type: :integer,
              minimum: 0,
              description: "Storage used in MB",
              example: 2048
            },
            uploads: %Schema{
              type: :integer,
              minimum: 0,
              description: "Number of file uploads",
              example: 47
            },
            collaborators: %Schema{
              type: :integer,
              minimum: 0,
              description: "Active collaborators",
              example: 8
            }
          }
        }
      },
      example: %{
        workspace_id: "550e8400-e29b-41d4-a716-446655440000",
        period: %{
          start: "2025-01-01T00:00:00Z",
          end: "2025-01-31T23:59:59Z"
        },
        usage: %{
          analysis: 156,
          api_calls: 5892,
          storage: 2048,
          uploads: 47,
          collaborators: 8
        }
      }
    })
  end

  defmodule QuotaResponse do
    @moduledoc """
    Response schema for quota status.

    Indicates whether the workspace is within quota limits.
    """

    OpenApiSpex.schema(%{
      title: "QuotaResponse",
      description: "Quota status response",
      type: :object,
      required: [:status, :details],
      properties: %{
        status: %Schema{
          type: :string,
          enum: ["within_quota", "quota_exceeded"],
          description: "Quota status indicator",
          example: "within_quota"
        },
        details: %Schema{
          type: :object,
          required: [:limit, :used, :remaining],
          properties: %{
            limit: %Schema{
              type: :integer,
              minimum: 0,
              description: "Quota limit for this resource",
              example: 1000
            },
            used: %Schema{
              type: :integer,
              minimum: 0,
              description: "Amount already used",
              example: 250
            },
            remaining: %Schema{
              type: :integer,
              minimum: 0,
              description: "Amount remaining in quota",
              example: 750
            }
          }
        },
        upgrade_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to upgrade plan (only when quota exceeded)",
          example: "/billing/upgrade"
        }
      },
      example: %{
        status: "within_quota",
        details: %{
          limit: 1000,
          used: 250,
          remaining: 750
        }
      }
    })
  end

  defmodule SubscriptionData do
    @moduledoc """
    Core subscription data schema.

    Contains all subscription details and billing information.
    """

    OpenApiSpex.schema(%{
      title: "SubscriptionData",
      description: "Subscription details",
      type: :object,
      required: [:id, :plan_id, :status, :current_period_start, :current_period_end],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Subscription identifier",
          example: "sub_1234567890"
        },
        external_id: %Schema{
          type: :string,
          description: "External provider subscription ID",
          example: "stripe_sub_abc123",
          nullable: true
        },
        plan_id: %Schema{
          type: :string,
          description: "Current plan identifier",
          enum: ["basic", "standard"],
          example: "standard"
        },
        status: %Schema{
          type: :string,
          enum: ["trialing", "active", "past_due", "canceled", "unpaid", "incomplete"],
          description: "Subscription status",
          example: "active"
        },
        current_period_start: %Schema{
          type: :string,
          format: :"date-time",
          description: "Current billing period start",
          example: "2025-01-01T00:00:00Z"
        },
        current_period_end: %Schema{
          type: :string,
          format: :"date-time",
          description: "Current billing period end",
          example: "2025-02-01T00:00:00Z"
        },
        trial_ends_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Trial end timestamp",
          example: "2025-01-15T00:00:00Z",
          nullable: true
        },
        canceled_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Cancellation timestamp",
          nullable: true
        },
        cancel_at_period_end: %Schema{
          type: :boolean,
          description: "Whether subscription cancels at period end",
          example: false
        },
        amount: %Schema{
          type: :integer,
          description: "Amount in cents",
          example: 9900
        },
        currency: %Schema{
          type: :string,
          description: "ISO 4217 currency code",
          example: "usd"
        },
        interval: %Schema{
          type: :string,
          enum: ["month", "year"],
          description: "Billing interval",
          example: "month"
        },
        interval_count: %Schema{
          type: :integer,
          description: "Number of intervals between billings",
          example: 1
        },
        created_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Subscription creation timestamp",
          example: "2024-12-01T00:00:00Z"
        },
        updated_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Last update timestamp",
          example: "2025-01-01T00:00:00Z"
        }
      },
      example: %{
        id: "sub_1234567890",
        external_id: "stripe_sub_abc123",
        plan_id: "professional",
        status: "active",
        current_period_start: "2025-01-01T00:00:00Z",
        current_period_end: "2025-02-01T00:00:00Z",
        trial_ends_at: nil,
        canceled_at: nil,
        cancel_at_period_end: false,
        amount: 9900,
        currency: "usd",
        interval: "month",
        interval_count: 1,
        created_at: "2024-12-01T00:00:00Z",
        updated_at: "2025-01-01T00:00:00Z"
      }
    })
  end

  defmodule SubscriptionResponse do
    @moduledoc """
    Response schema for subscription endpoints.

    Wraps subscription data in standard response format.
    """

    OpenApiSpex.schema(%{
      title: "SubscriptionResponse",
      description: "Subscription response wrapper",
      type: :object,
      required: [:subscription],
      properties: %{
        subscription: %OpenApiSpex.Reference{"$ref": "#/components/schemas/SubscriptionData"}
      }
    })
  end

  defmodule InvoiceData do
    @moduledoc """
    Invoice data schema.

    Contains detailed invoice information.
    """

    OpenApiSpex.schema(%{
      title: "InvoiceData",
      description: "Invoice details",
      type: :object,
      required: [
        :id,
        :invoice_number,
        :status,
        :amount_due,
        :currency,
        :period_start,
        :period_end
      ],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Invoice identifier",
          example: "inv_1234567890"
        },
        external_id: %Schema{
          type: :string,
          description: "External provider invoice ID",
          example: "stripe_inv_abc123",
          nullable: true
        },
        invoice_number: %Schema{
          type: :string,
          description: "Human-readable invoice number",
          example: "INV-2025-001"
        },
        status: %Schema{
          type: :string,
          enum: ["draft", "open", "paid", "uncollectible", "void"],
          description: "Invoice status",
          example: "paid"
        },
        amount_due: %Schema{
          type: :integer,
          description: "Total amount due in cents",
          example: 9900
        },
        amount_paid: %Schema{
          type: :integer,
          description: "Amount already paid in cents",
          example: 9900
        },
        amount_remaining: %Schema{
          type: :integer,
          description: "Remaining amount in cents",
          example: 0
        },
        currency: %Schema{
          type: :string,
          description: "ISO 4217 currency code",
          example: "usd"
        },
        period_start: %Schema{
          type: :string,
          format: :"date-time",
          description: "Billing period start",
          example: "2025-01-01T00:00:00Z"
        },
        period_end: %Schema{
          type: :string,
          format: :"date-time",
          description: "Billing period end",
          example: "2025-02-01T00:00:00Z"
        },
        due_date: %Schema{
          type: :string,
          format: :date,
          description: "Payment due date",
          example: "2025-01-15",
          nullable: true
        },
        paid_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Payment timestamp",
          example: "2025-01-10T15:30:00Z",
          nullable: true
        },
        pdf_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to download invoice PDF",
          example: "https://billing.sparkline.ai/invoices/inv_1234567890.pdf",
          nullable: true
        },
        hosted_invoice_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to view invoice online",
          example: "https://billing.sparkline.ai/invoices/inv_1234567890",
          nullable: true
        },
        line_items: %Schema{
          type: :array,
          description: "Invoice line items",
          items: %Schema{
            type: :object,
            properties: %{
              description: %Schema{
                type: :string,
                example: "Professional Plan - Monthly"
              },
              amount: %Schema{
                type: :integer,
                example: 9900
              },
              quantity: %Schema{
                type: :integer,
                example: 1
              }
            }
          }
        },
        created_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Invoice creation timestamp",
          example: "2025-01-01T00:00:00Z"
        }
      }
    })
  end

  defmodule InvoicesResponse do
    @moduledoc """
    Response schema for invoice list endpoint.

    Returns array of invoices for the workspace.
    """

    OpenApiSpex.schema(%{
      title: "InvoicesResponse",
      description: "Invoice list response",
      type: :object,
      required: [:invoices],
      properties: %{
        invoices: %Schema{
          type: :array,
          description: "List of invoices",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/InvoiceData"}
        }
      }
    })
  end

  defmodule PaymentMethodData do
    @moduledoc """
    Payment method data schema.

    Contains payment method details with sensitive data masked.
    """

    OpenApiSpex.schema(%{
      title: "PaymentMethodData",
      description: "Payment method details",
      type: :object,
      required: [:id, :type, :is_default, :status, :created_at],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Payment method identifier",
          example: "pm_1234567890"
        },
        type: %Schema{
          type: :string,
          enum: ["card", "bank_account"],
          description: "Payment method type",
          example: "card"
        },
        is_default: %Schema{
          type: :boolean,
          description: "Whether this is the default payment method",
          example: true
        },
        status: %Schema{
          type: :string,
          enum: ["active", "pending", "failed"],
          description: "Payment method status",
          example: "active"
        },
        card_brand: %Schema{
          type: :string,
          description: "Card brand (when type is card)",
          enum: ["visa", "mastercard", "amex", "discover"],
          example: "visa",
          nullable: true
        },
        card_last4: %Schema{
          type: :string,
          description: "Last 4 digits of card",
          pattern: "^[0-9]{4}$",
          example: "4242",
          nullable: true
        },
        card_exp_month: %Schema{
          type: :integer,
          description: "Card expiration month",
          minimum: 1,
          maximum: 12,
          example: 12,
          nullable: true
        },
        card_exp_year: %Schema{
          type: :integer,
          description: "Card expiration year",
          minimum: 2025,
          example: 2028,
          nullable: true
        },
        bank_name: %Schema{
          type: :string,
          description: "Bank name (when type is bank_account)",
          example: "Chase",
          nullable: true
        },
        bank_last4: %Schema{
          type: :string,
          description: "Last 4 digits of account",
          pattern: "^[0-9]{4}$",
          example: "6789",
          nullable: true
        },
        created_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Method creation timestamp",
          example: "2025-01-01T00:00:00Z"
        }
      }
    })
  end

  defmodule PaymentMethodsResponse do
    @moduledoc """
    Response schema for payment methods list.

    Returns array of payment methods for the workspace.
    """

    OpenApiSpex.schema(%{
      title: "PaymentMethodsResponse",
      description: "Payment methods list response",
      type: :object,
      required: [:payment_methods],
      properties: %{
        payment_methods: %Schema{
          type: :array,
          description: "List of payment methods",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/PaymentMethodData"}
        }
      }
    })
  end

  defmodule CheckoutSessionResponse do
    @moduledoc """
    Response schema for checkout session creation.

    Returns session details for redirecting to payment provider.
    Contains both `url` (backward compatibility) and `checkout_url` (preferred) fields
    that contain the exact URL returned by the payment provider.
    """

    OpenApiSpex.schema(%{
      title: "CheckoutSessionResponse",
      description: "Checkout session response with payment provider URL",
      type: :object,
      required: [:session_id, :url, :checkout_url],
      properties: %{
        session_id: %Schema{
          type: :string,
          description: "Checkout session identifier",
          example: "sess_Mn4CvZJXTI"
        },
        url: %Schema{
          type: :string,
          format: :uri,
          description: "Payment provider checkout URL (backward compatibility)",
          example:
            "https://test.checkout.dodopayments.com/buy/pdt_0NW0UkePdYk623AZeRwpZ?session=sess_Mn4CvZJXTI"
        },
        checkout_url: %Schema{
          type: :string,
          format: :uri,
          description: "Payment provider checkout URL (preferred field name)",
          example:
            "https://test.checkout.dodopayments.com/buy/pdt_0NW0UkePdYk623AZeRwpZ?session=sess_Mn4CvZJXTI"
        },
        expires_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Session expiration timestamp",
          example: "2026-01-11T12:34:56Z"
        }
      },
      example: %{
        session_id: "sess_Mn4CvZJXTI",
        url:
          "https://test.checkout.dodopayments.com/buy/pdt_0NW0UkePdYk623AZeRwpZ?session=sess_Mn4CvZJXTI",
        checkout_url:
          "https://test.checkout.dodopayments.com/buy/pdt_0NW0UkePdYk623AZeRwpZ?session=sess_Mn4CvZJXTI",
        expires_at: "2026-01-11T12:34:56Z"
      }
    })
  end

  defmodule PortalSessionRequest do
    @moduledoc """
    Request schema for creating customer portal session.

    Creates a session for accessing billing management portal.
    """

    OpenApiSpex.schema(%{
      title: "PortalSessionRequest",
      description: "Portal session creation request",
      type: :object,
      properties: %{
        return_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to return to after portal session",
          example: "https://app.sparkline.ai/dashboard"
        }
      },
      example: %{
        return_url: "https://app.sparkline.ai/dashboard"
      }
    })
  end

  defmodule PortalSessionResponse do
    @moduledoc """
    Response schema for customer portal session.

    Returns session details for accessing billing portal.
    """

    OpenApiSpex.schema(%{
      title: "PortalSessionResponse",
      description: "Customer portal session response",
      type: :object,
      required: [:session_id, :url],
      properties: %{
        session_id: %Schema{
          type: :string,
          description: "Portal session identifier",
          example: "bps_1234567890"
        },
        url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to redirect user to billing portal",
          example: "https://billing.stripe.com/session/bps_1234567890"
        }
      }
    })
  end

  defmodule PlanData do
    @moduledoc """
    Subscription plan data schema.

    Contains plan details and pricing information.
    """

    OpenApiSpex.schema(%{
      title: "PlanData",
      description: "Subscription plan details",
      type: :object,
      required: [:id, :name, :amount, :currency, :interval],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Plan identifier",
          example: "professional"
        },
        name: %Schema{
          type: :string,
          description: "Plan display name",
          example: "Professional"
        },
        description: %Schema{
          type: :string,
          description: "Plan description",
          example: "Perfect for growing teams"
        },
        amount: %Schema{
          type: :integer,
          description: "Price in cents",
          example: 9900
        },
        currency: %Schema{
          type: :string,
          description: "ISO 4217 currency code",
          example: "usd"
        },
        interval: %Schema{
          type: :string,
          enum: ["month", "year"],
          description: "Billing interval",
          example: "month"
        },
        interval_count: %Schema{
          type: :integer,
          description: "Number of intervals between billings",
          example: 1
        },
        trial_period_days: %Schema{
          type: :integer,
          description: "Free trial period in days",
          example: 14,
          nullable: true
        },
        features: %Schema{
          type: :array,
          description: "Plan features list",
          items: %Schema{
            type: :string,
            example: "Unlimited analysis"
          }
        },
        limits: %Schema{
          type: :object,
          description: "Plan usage limits",
          properties: %{
            analysis: %Schema{
              type: :integer,
              description: "Monthly analysis limit",
              example: 1000
            },
            api_calls: %Schema{
              type: :integer,
              description: "Monthly API call limit",
              example: 50_000
            },
            storage: %Schema{
              type: :integer,
              description: "Storage limit in MB",
              example: 10_240
            },
            collaborators: %Schema{
              type: :integer,
              description: "Maximum collaborators",
              example: 10
            }
          }
        }
      }
    })
  end

  defmodule PlansResponse do
    @moduledoc """
    Response schema for available plans list.

    Returns all available subscription plans.
    """

    OpenApiSpex.schema(%{
      title: "PlansResponse",
      description: "Available plans response",
      type: :object,
      required: [:plans],
      properties: %{
        plans: %Schema{
          type: :array,
          description: "List of available plans",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/PlanData"}
        }
      }
    })
  end

  defmodule ReconciliationReportResponse do
    @moduledoc """
    Response schema for billing reconciliation report.

    Detailed financial reconciliation data for accounting.
    """

    OpenApiSpex.schema(%{
      title: "ReconciliationReportResponse",
      description: "Billing reconciliation report",
      type: :object,
      required: [:workspace_id, :period, :summary, :transactions],
      properties: %{
        workspace_id: %Schema{
          type: :string,
          format: :uuid,
          description: "Workspace UUID",
          example: "550e8400-e29b-41d4-a716-446655440000"
        },
        period: %Schema{
          type: :object,
          required: [:start, :end],
          properties: %{
            start: %Schema{
              type: :string,
              format: :"date-time",
              example: "2025-01-01T00:00:00Z"
            },
            end: %Schema{
              type: :string,
              format: :"date-time",
              example: "2025-01-31T23:59:59Z"
            }
          }
        },
        summary: %Schema{
          type: :object,
          properties: %{
            total_charges: %Schema{
              type: :integer,
              description: "Total charges in cents",
              example: 29_700
            },
            total_payments: %Schema{
              type: :integer,
              description: "Total payments in cents",
              example: 29_700
            },
            outstanding_balance: %Schema{
              type: :integer,
              description: "Outstanding balance in cents",
              example: 0
            },
            currency: %Schema{
              type: :string,
              example: "usd"
            }
          }
        },
        transactions: %Schema{
          type: :array,
          description: "Detailed transaction list",
          items: %Schema{
            type: :object,
            properties: %{
              date: %Schema{
                type: :string,
                format: :"date-time",
                example: "2025-01-15T10:30:00Z"
              },
              type: %Schema{
                type: :string,
                enum: ["charge", "payment", "refund", "adjustment"],
                example: "charge"
              },
              description: %Schema{
                type: :string,
                example: "Monthly subscription charge"
              },
              amount: %Schema{
                type: :integer,
                example: 9900
              },
              balance: %Schema{
                type: :integer,
                example: 9900
              }
            }
          }
        }
      }
    })
  end

  # =============================
  # Error Response Schemas
  # =============================

  defmodule UnauthorizedResponse do
    @moduledoc """
    401 Unauthorized error response.
    """

    OpenApiSpex.schema(%{
      title: "UnauthorizedResponse",
      description: "Authentication required",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error message",
          example: "Authentication required"
        }
      }
    })
  end

  defmodule ForbiddenResponse do
    @moduledoc """
    403 Forbidden error response.
    """

    OpenApiSpex.schema(%{
      title: "ForbiddenResponse",
      description: "Access forbidden",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error message",
          example: "Access denied to this resource"
        }
      }
    })
  end

  defmodule NotFoundResponse do
    @moduledoc """
    404 Not Found error response.
    """

    OpenApiSpex.schema(%{
      title: "NotFoundResponse",
      description: "Resource not found",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error message",
          example: "Resource not found"
        }
      }
    })
  end

  defmodule PaymentRequiredResponse do
    @moduledoc """
    402 Payment Required error response.
    """

    OpenApiSpex.schema(%{
      title: "PaymentRequiredResponse",
      description: "Payment required to access resource",
      type: :object,
      required: [:error, :status],
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error message",
          example: "Payment required to continue"
        },
        status: %Schema{
          type: :string,
          enum: ["quota_exceeded", "payment_failed", "subscription_expired"],
          example: "quota_exceeded"
        },
        upgrade_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL to upgrade plan",
          example: "/billing/upgrade"
        },
        details: %Schema{
          type: :object,
          description: "Additional error details",
          nullable: true
        }
      }
    })
  end

  defmodule ValidationErrorResponse do
    @moduledoc """
    422 Unprocessable Entity error response.
    """

    OpenApiSpex.schema(%{
      title: "ValidationErrorResponse",
      description: "Validation error details",
      type: :object,
      required: [:errors],
      properties: %{
        errors: %Schema{
          type: :object,
          description: "Field-specific validation errors",
          additionalProperties: %Schema{
            type: :array,
            items: %Schema{
              type: :string
            }
          },
          example: %{
            plan_id: ["is invalid"],
            card_number: ["is required"]
          }
        }
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc """
    Generic error response for billing operations.
    """

    OpenApiSpex.schema(%{
      title: "BillingErrorResponse",
      description: "Error response for billing operations",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error message",
          example: "An error occurred processing your request"
        },
        details: %Schema{
          type: :object,
          description: "Additional error details",
          additionalProperties: true,
          nullable: true
        }
      },
      example: %{
        error: "Invalid subscription plan",
        details: %{
          plan_id: "unknown",
          available_plans: ["free", "startup", "professional", "enterprise"]
        }
      }
    })
  end

  defmodule PurchaseData do
    @moduledoc """
    Individual purchase/payment data.

    Represents a single credit package purchase with payment status and package details.
    """

    OpenApiSpex.schema(%{
      title: "PurchaseData",
      description: "Individual purchase data",
      type: :object,
      required: [:id, :status, :created_at, :package, :provider],
      properties: %{
        id: %Schema{
          type: :string,
          format: :uuid,
          description: "Purchase identifier (PaymentIntent ID)",
          example: "01234567-89ab-cdef-0123-456789abcdef"
        },
        status: %Schema{
          type: :string,
          enum: ["pending", "credited", "failed", "canceled"],
          description: "Purchase status",
          example: "credited"
        },
        created_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Purchase creation timestamp",
          example: "2025-01-12T10:30:00Z"
        },
        package: %Schema{
          type: :object,
          description: "Credit package details",
          required: [:name, :credits, :currency],
          properties: %{
            name: %Schema{
              type: :string,
              description: "Package display name",
              example: "Starter Package"
            },
            credits: %Schema{
              type: :integer,
              description: "Number of credits in package",
              example: 6
            },
            price: %Schema{
              type: :number,
              format: :decimal,
              description: "Package price in currency units",
              example: 10.00,
              nullable: true
            },
            currency: %Schema{
              type: :string,
              description: "ISO 4217 currency code",
              example: "USD"
            }
          }
        },
        provider: %Schema{
          type: :string,
          description: "Payment provider",
          example: "dodo"
        }
      },
      example: %{
        id: "01234567-89ab-cdef-0123-456789abcdef",
        status: "credited",
        created_at: "2025-01-12T10:30:00Z",
        package: %{
          name: "Starter Package",
          credits: 6,
          price: 10.00,
          currency: "USD"
        },
        provider: "dodo"
      }
    })
  end

  defmodule PurchasesResponse do
    @moduledoc """
    Response schema for purchases endpoint.

    Returns recent credit purchases with cursor-based pagination.
    """

    OpenApiSpex.schema(%{
      title: "PurchasesResponse",
      description: "Purchase history response with cursor pagination",
      type: :object,
      required: [:workspace_id, :purchases, :pagination],
      properties: %{
        workspace_id: %Schema{
          type: :string,
          format: :uuid,
          description: "Workspace identifier",
          example: "01234567-89ab-cdef-0123-456789abcdef"
        },
        purchases: %Schema{
          type: :array,
          description: "List of purchases, ordered by most recent first",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/PurchaseData"}
        },
        pagination: %Schema{
          type: :object,
          description: "Pagination metadata",
          required: [:has_more],
          properties: %{
            has_more: %Schema{
              type: :boolean,
              description: "Whether more results are available",
              example: true
            },
            next_cursor: %Schema{
              type: :string,
              description: "Cursor for next page (opaque string)",
              example:
                "eyJ0IjoiMjAyNS0wMS0xMlQxMDozMDowMFoiLCJpZCI6IjAxMjM0NTY3LTg5YWItY2RlZi0wMTIzLTQ1Njc4OWFiY2RlZiJ9",
              nullable: true
            }
          }
        }
      },
      example: %{
        workspace_id: "01234567-89ab-cdef-0123-456789abcdef",
        purchases: [
          %{
            id: "11111111-2222-3333-4444-555555555555",
            status: "credited",
            created_at: "2025-01-12T10:30:00Z",
            package: %{
              name: "Pro Package",
              credits: 25,
              price: 30.00,
              currency: "USD"
            },
            provider: "dodo"
          },
          %{
            id: "22222222-3333-4444-5555-666666666666",
            status: "pending",
            created_at: "2025-01-11T15:45:00Z",
            package: %{
              name: "Starter Package",
              credits: 6,
              price: 10.00,
              currency: "USD"
            },
            provider: "dodo"
          }
        ],
        pagination: %{
          has_more: true,
          next_cursor:
            "eyJ0IjoiMjAyNS0wMS0xMVQxNTo0NTowMFoiLCJpZCI6IjIyMjIyMjIyLTMzMzMtNDQ0NC01NTU1LTY2NjY2NjY2NjY2NiJ9"
        }
      }
    })
  end
end
