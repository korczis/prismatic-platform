defmodule Sparkline.Billing.AIADContracts do
  @moduledoc """
  AIAD (AI-Assisted Development) contract schemas for external system integration.

  These schemas define the data contracts for events that can be consumed by
  external AIAD systems for analysis, replay, and integration purposes.

  All schemas are JSON Schema Draft-07 compliant and include comprehensive
  metadata for epistemic analysis and financial crimes detection patterns.
  """

  @doc """
  Returns the JSON schema for analysis events.
  """
  def analysis_event_schema do
    %{
      "$schema" => "http://json-schema.org/draft-07/schema#",
      "$id" => "https://sparkline.app/schemas/analysis-event/v1",
      "title" => "Analysis Event",
      "description" => "Event emitted when a visitor analysis is performed",
      "type" => "object",
      "required" => ["event_id", "timestamp", "workspace_id", "analysis_type", "input", "result"],
      "properties" => %{
        "event_id" => %{
          "type" => "string",
          "format" => "uuid",
          "description" => "Unique identifier for this event"
        },
        "timestamp" => %{
          "type" => "string",
          "format" => "date-time",
          "description" => "ISO 8601 timestamp when analysis was performed"
        },
        "workspace_id" => %{
          "type" => "string",
          "format" => "uuid",
          "description" => "Workspace that performed the analysis"
        },
        "user_id" => %{
          "type" => ["string", "null"],
          "format" => "uuid",
          "description" => "User who initiated the analysis (if applicable)"
        },
        "api_key_id" => %{
          "type" => ["string", "null"],
          "format" => "uuid",
          "description" => "API key used for the analysis (if applicable)"
        },
        "analysis_type" => %{
          "type" => "string",
          "enum" => [
            "visitor_profile",
            "behavioral_pattern",
            "fraud_detection",
            "enrichment",
            "risk_assessment"
          ],
          "description" => "Type of analysis performed"
        },
        "input" => %{
          "type" => "object",
          "properties" => %{
            "ip_address" => %{"type" => ["string", "null"]},
            "user_agent" => %{"type" => ["string", "null"]},
            "session_id" => %{"type" => ["string", "null"]},
            "visitor_id" => %{"type" => ["string", "null"]},
            "metadata" => %{"type" => "object"}
          }
        },
        "result" => %{
          "type" => "object",
          "properties" => %{
            "confidence_score" => %{
              "type" => "number",
              "minimum" => 0,
              "maximum" => 1,
              "description" => "Confidence in analysis results (0-1)"
            },
            "risk_score" => %{
              "type" => ["number", "null"],
              "minimum" => 0,
              "maximum" => 100,
              "description" => "Risk assessment score (0-100)"
            },
            "patterns_detected" => %{
              "type" => "array",
              "items" => %{
                "type" => "object",
                "properties" => %{
                  "pattern_type" => %{"type" => "string"},
                  "confidence" => %{"type" => "number"},
                  "details" => %{"type" => "object"}
                }
              }
            },
            "enrichments" => %{
              "type" => "object",
              "description" => "Additional data enrichments applied"
            },
            "recommendations" => %{
              "type" => "array",
              "items" => %{"type" => "string"},
              "description" => "Recommended actions based on analysis"
            }
          }
        },
        "processing_metrics" => %{
          "type" => "object",
          "properties" => %{
            "duration_ms" => %{
              "type" => "integer",
              "description" => "Processing time in milliseconds"
            },
            "models_used" => %{
              "type" => "array",
              "items" => %{"type" => "string"},
              "description" => "ML models used in analysis"
            },
            "data_sources" => %{
              "type" => "array",
              "items" => %{"type" => "string"},
              "description" => "External data sources consulted"
            }
          }
        },
        "billing_metadata" => %{
          "type" => "object",
          "properties" => %{
            "billable" => %{"type" => "boolean"},
            "unit_cost" => %{"type" => "number"},
            "currency" => %{"type" => "string"},
            "subscription_plan" => %{"type" => "string"}
          }
        },
        "epistemic_metadata" => %{
          "type" => "object",
          "description" => "Metadata for epistemic analysis and replay",
          "properties" => %{
            "certainty_level" => %{
              "type" => "string",
              "enum" => ["high", "medium", "low", "unknown"],
              "description" => "Epistemic certainty of results"
            },
            "evidence_chain" => %{
              "type" => "array",
              "items" => %{
                "type" => "object",
                "properties" => %{
                  "source" => %{"type" => "string"},
                  "weight" => %{"type" => "number"},
                  "timestamp" => %{"type" => "string", "format" => "date-time"}
                }
              }
            },
            "contradictions" => %{
              "type" => "array",
              "items" => %{"type" => "object"},
              "description" => "Detected contradictions in analysis"
            },
            "replay_compatible" => %{
              "type" => "boolean",
              "description" => "Whether this event can be replayed deterministically"
            }
          }
        }
      }
    }
  end

  @doc """
  Returns the JSON schema for billing events.
  """
  def billing_event_schema do
    %{
      "$schema" => "http://json-schema.org/draft-07/schema#",
      "$id" => "https://sparkline.app/schemas/billing-event/v1",
      "title" => "Billing Event",
      "description" => "Event emitted for billing-related activities",
      "type" => "object",
      "required" => ["event_id", "timestamp", "workspace_id", "event_type"],
      "properties" => %{
        "event_id" => %{
          "type" => "string",
          "format" => "uuid"
        },
        "timestamp" => %{
          "type" => "string",
          "format" => "date-time"
        },
        "workspace_id" => %{
          "type" => "string",
          "format" => "uuid"
        },
        "event_type" => %{
          "type" => "string",
          "enum" => [
            "subscription.created",
            "subscription.updated",
            "subscription.canceled",
            "payment.succeeded",
            "payment.failed",
            "invoice.created",
            "invoice.paid",
            "quota.exceeded",
            "usage.recorded"
          ]
        },
        "subscription" => %{
          "type" => ["object", "null"],
          "properties" => %{
            "id" => %{"type" => "string"},
            "plan_id" => %{"type" => "string"},
            "status" => %{"type" => "string"},
            "amount" => %{"type" => "number"},
            "currency" => %{"type" => "string"},
            "interval" => %{"type" => "string"}
          }
        },
        "payment" => %{
          "type" => ["object", "null"],
          "properties" => %{
            "amount" => %{"type" => "number"},
            "currency" => %{"type" => "string"},
            "status" => %{"type" => "string"},
            "payment_method_type" => %{"type" => "string"},
            "failure_reason" => %{"type" => ["string", "null"]}
          }
        },
        "usage" => %{
          "type" => ["object", "null"],
          "properties" => %{
            "event_type" => %{"type" => "string"},
            "quantity" => %{"type" => "integer"},
            "unit_cost" => %{"type" => "number"},
            "total_cost" => %{"type" => "number"}
          }
        },
        "quota" => %{
          "type" => ["object", "null"],
          "properties" => %{
            "resource" => %{"type" => "string"},
            "used" => %{"type" => "integer"},
            "limit" => %{"type" => "integer"},
            "period" => %{"type" => "string"}
          }
        },
        "metadata" => %{
          "type" => "object",
          "description" => "Additional event-specific metadata"
        }
      }
    }
  end

  @doc """
  Returns the JSON schema for webhook notifications.
  """
  def webhook_notification_schema do
    %{
      "$schema" => "http://json-schema.org/draft-07/schema#",
      "$id" => "https://sparkline.app/schemas/webhook-notification/v1",
      "title" => "Webhook Notification",
      "description" => "Schema for webhook notifications sent to external systems",
      "type" => "object",
      "required" => ["webhook_id", "timestamp", "event_type", "data"],
      "properties" => %{
        "webhook_id" => %{
          "type" => "string",
          "format" => "uuid",
          "description" => "Unique identifier for this webhook delivery"
        },
        "timestamp" => %{
          "type" => "string",
          "format" => "date-time"
        },
        "event_type" => %{
          "type" => "string",
          "description" => "Type of event being notified"
        },
        "workspace_id" => %{
          "type" => "string",
          "format" => "uuid"
        },
        "data" => %{
          "type" => "object",
          "description" => "Event-specific data payload"
        },
        "signature" => %{
          "type" => "string",
          "description" => "HMAC signature for webhook verification"
        },
        "retry_count" => %{
          "type" => "integer",
          "minimum" => 0,
          "description" => "Number of delivery attempts"
        },
        "idempotency_key" => %{
          "type" => "string",
          "description" => "Key for ensuring exactly-once delivery"
        }
      }
    }
  end

  @doc """
  Returns the JSON schema for audit trail events.
  """
  def audit_trail_schema do
    %{
      "$schema" => "http://json-schema.org/draft-07/schema#",
      "$id" => "https://sparkline.app/schemas/audit-trail/v1",
      "title" => "Audit Trail Event",
      "description" => "Comprehensive audit trail for compliance and forensics",
      "type" => "object",
      "required" => ["audit_id", "timestamp", "actor", "action", "resource"],
      "properties" => %{
        "audit_id" => %{
          "type" => "string",
          "format" => "uuid"
        },
        "timestamp" => %{
          "type" => "string",
          "format" => "date-time"
        },
        "actor" => %{
          "type" => "object",
          "properties" => %{
            "type" => %{
              "type" => "string",
              "enum" => ["user", "api_key", "system", "webhook"]
            },
            "id" => %{"type" => "string"},
            "ip_address" => %{"type" => ["string", "null"]},
            "user_agent" => %{"type" => ["string", "null"]}
          }
        },
        "action" => %{
          "type" => "string",
          "description" => "Action performed (e.g., create, update, delete, access)"
        },
        "resource" => %{
          "type" => "object",
          "properties" => %{
            "type" => %{"type" => "string"},
            "id" => %{"type" => "string"},
            "name" => %{"type" => ["string", "null"]}
          }
        },
        "changes" => %{
          "type" => ["object", "null"],
          "properties" => %{
            "before" => %{"type" => "object"},
            "after" => %{"type" => "object"}
          }
        },
        "result" => %{
          "type" => "object",
          "properties" => %{
            "success" => %{"type" => "boolean"},
            "error" => %{"type" => ["string", "null"]},
            "status_code" => %{"type" => ["integer", "null"]}
          }
        },
        "compliance_metadata" => %{
          "type" => "object",
          "properties" => %{
            "regulations" => %{
              "type" => "array",
              "items" => %{"type" => "string"},
              "description" => "Applicable regulations (GDPR, CCPA, etc.)"
            },
            "retention_period" => %{
              "type" => "string",
              "description" => "How long this audit record must be retained"
            },
            "sensitivity_level" => %{
              "type" => "string",
              "enum" => ["public", "internal", "confidential", "restricted"]
            }
          }
        }
      }
    }
  end

  @doc """
  Validates data against a schema.
  """
  def validate(data, schema) do
    case ExJsonSchema.Validator.validate(schema, data) do
      :ok -> {:ok, data}
      {:error, errors} -> {:error, format_validation_errors(errors)}
    end
  rescue
    e -> {:error, "Schema validation failed: #{inspect(e)}"}
  end

  @doc """
  Exports all schemas as a single OpenAPI specification.
  """
  def export_openapi_spec do
    %{
      "openapi" => "3.0.0",
      "info" => %{
        "title" => "Sparkline AIAD Integration API",
        "version" => "1.0.0",
        "description" => "Contract schemas for AIAD system integration"
      },
      "components" => %{
        "schemas" => %{
          "AnalysisEvent" => analysis_event_schema(),
          "BillingEvent" => billing_event_schema(),
          "WebhookNotification" => webhook_notification_schema(),
          "AuditTrail" => audit_trail_schema()
        }
      }
    }
  end

  defp format_validation_errors(errors) do
    errors
    |> Enum.map(fn {path, error} ->
      "#{Enum.join(path, ".")}: #{error}"
    end)
    |> Enum.join(", ")
  end
end
