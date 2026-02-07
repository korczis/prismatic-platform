defmodule AppAiDriftWeb.Schemas.GovernanceSchemas do
  @moduledoc """
  OpenAPI schemas for AI Drift Governance API endpoints.
  Defines request/response structures for HRAiME compliance framework.
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule Decision do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Decision",
      description: "AI decision record with compliance tracking",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        model_id: %Schema{type: :string, description: "AI model identifier"},
        request_id: %Schema{type: :string, format: :uuid},
        decision_type: %Schema{
          type: :string,
          enum: ["hiring", "screening", "scoring", "recommendation", "classification"]
        },
        confidence_score: %Schema{type: :number, minimum: 0, maximum: 1},
        risk_level: %Schema{
          type: :string,
          enum: ["low", "medium", "high", "critical"]
        },
        compliance_status: %Schema{
          type: :string,
          enum: ["compliant", "review_required", "non_compliant", "pending"]
        },
        metadata: %Schema{type: :object},
        inserted_at: %Schema{type: :string, format: :"date-time"},
        updated_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :model_id, :decision_type, :confidence_score, :risk_level]
    })
  end

  defmodule DecisionInput do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DecisionInput",
      description: "Input for recording an AI decision",
      type: :object,
      properties: %{
        model_id: %Schema{type: :string, description: "AI model identifier"},
        request_id: %Schema{type: :string, format: :uuid},
        decision_type: %Schema{
          type: :string,
          enum: ["hiring", "screening", "scoring", "recommendation", "classification"]
        },
        confidence_score: %Schema{type: :number, minimum: 0, maximum: 1},
        intent_classification: %Schema{type: :object},
        timing_context: %Schema{type: :object},
        metadata: %Schema{type: :object}
      },
      required: [:model_id, :decision_type, :confidence_score]
    })
  end

  defmodule DecisionList do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DecisionList",
      description: "List of AI decisions",
      type: :object,
      properties: %{
        data: %Schema{type: :array, items: Decision},
        meta: %Schema{
          type: :object,
          properties: %{
            count: %Schema{type: :integer},
            filters: %Schema{type: :object}
          }
        }
      }
    })
  end

  defmodule DecisionDetails do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DecisionDetails",
      description: "Detailed AI decision with analysis",
      type: :object,
      properties: %{
        data: Decision,
        risk_analysis: %Schema{
          type: :object,
          properties: %{
            score: %Schema{type: :number},
            factors: %Schema{type: :array, items: %Schema{type: :string}},
            recommendations: %Schema{type: :array, items: %Schema{type: :string}}
          }
        },
        narrative: %Schema{
          type: :object,
          properties: %{
            content: %Schema{type: :string},
            key_points: %Schema{type: :array, items: %Schema{type: :string}},
            compliance_statements: %Schema{type: :array, items: %Schema{type: :string}}
          }
        }
      }
    })
  end

  defmodule NonConclusion do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "NonConclusion",
      description: "Non-conclusive AI output requiring review",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        decision_id: %Schema{type: :string, format: :uuid},
        model_id: %Schema{type: :string},
        uncertainty_type: %Schema{
          type: :string,
          enum: [
            "low_confidence",
            "ambiguous_input",
            "conflicting_signals",
            "out_of_distribution"
          ]
        },
        uncertainty_score: %Schema{type: :number, minimum: 0, maximum: 1},
        missing_context: %Schema{type: :array, items: %Schema{type: :string}},
        human_review_required: %Schema{type: :boolean},
        escalation_level: %Schema{type: :integer, minimum: 0, maximum: 5},
        resolution_status: %Schema{
          type: :string,
          enum: ["pending", "in_review", "resolved", "escalated"]
        }
      }
    })
  end

  defmodule NonConclusionInput do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "NonConclusionInput",
      description: "Input for recording non-conclusive output",
      type: :object,
      properties: %{
        model_id: %Schema{type: :string},
        decision_id: %Schema{type: :string, format: :uuid},
        uncertainty_type: %Schema{type: :string},
        uncertainty_score: %Schema{type: :number},
        missing_context: %Schema{type: :array, items: %Schema{type: :string}},
        recommended_actions: %Schema{type: :array, items: %Schema{type: :object}}
      },
      required: [:model_id, :uncertainty_type, :uncertainty_score]
    })
  end

  defmodule NonConclusionList do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "NonConclusionList",
      description: "List of non-conclusive outputs",
      type: :object,
      properties: %{
        data: %Schema{type: :array, items: NonConclusion},
        meta: %Schema{
          type: :object,
          properties: %{
            pending_review: %Schema{type: :integer},
            total: %Schema{type: :integer}
          }
        }
      }
    })
  end

  defmodule RiskAccumulation do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "RiskAccumulation",
      description: "Accumulated risk metrics over time",
      type: :object,
      properties: %{
        model_id: %Schema{type: :string},
        time_window: %Schema{type: :string},
        total_decisions: %Schema{type: :integer},
        high_risk_count: %Schema{type: :integer},
        medium_risk_count: %Schema{type: :integer},
        low_risk_count: %Schema{type: :integer},
        accumulated_risk_score: %Schema{type: :number},
        average_confidence: %Schema{type: :number},
        non_conclusion_rate: %Schema{type: :number},
        alert_triggered: %Schema{type: :boolean},
        risk_trends: %Schema{type: :object}
      }
    })
  end

  defmodule IntentInput do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "IntentInput",
      description: "Input for intent classification",
      type: :object,
      properties: %{
        decision_id: %Schema{type: :string, format: :uuid},
        content: %Schema{type: :string},
        context: %Schema{type: :object}
      },
      required: [:content]
    })
  end

  defmodule IntentClassification do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "IntentClassification",
      description: "AI intent classification result",
      type: :object,
      properties: %{
        intent_type: %Schema{
          type: :string,
          enum: ["informational", "decisional", "discriminatory", "evaluative"]
        },
        confidence_score: %Schema{type: :number},
        sub_intents: %Schema{type: :array, items: %Schema{type: :string}},
        compliance_implications: %Schema{type: :array, items: %Schema{type: :string}},
        recommended_guardrails: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              type: %Schema{type: :string},
              priority: %Schema{type: :string},
              description: %Schema{type: :string}
            }
          }
        }
      }
    })
  end

  defmodule TimingContext do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "TimingContext",
      description: "Temporal context for AI decision",
      type: :object,
      properties: %{
        decision_id: %Schema{type: :string, format: :uuid},
        request_time: %Schema{type: :string, format: :"date-time"},
        response_time: %Schema{type: :string, format: :"date-time"},
        processing_duration_ms: %Schema{type: :integer},
        business_context: %Schema{type: :string},
        peak_hours: %Schema{type: :boolean},
        temporal_patterns: %Schema{type: :object}
      }
    })
  end

  defmodule NarrativeRequest do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "NarrativeRequest",
      description: "Request for narrative generation",
      type: :object,
      properties: %{
        decision_id: %Schema{type: :string, format: :uuid},
        narrative_type: %Schema{
          type: :string,
          enum: ["technical", "compliance", "executive", "audit"]
        },
        audience: %Schema{
          type: :string,
          enum: ["internal", "regulatory", "customer", "legal"]
        },
        language: %Schema{type: :string, default: "en"}
      },
      required: [:decision_id, :narrative_type, :audience]
    })
  end

  defmodule Narrative do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Narrative",
      description: "Generated compliance narrative",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        content: %Schema{type: :string},
        narrative_type: %Schema{type: :string},
        audience: %Schema{type: :string},
        key_points: %Schema{type: :array, items: %Schema{type: :string}},
        compliance_statements: %Schema{type: :array, items: %Schema{type: :string}},
        evidence_references: %Schema{type: :array, items: %Schema{type: :object}},
        generated_at: %Schema{type: :string, format: :"date-time"}
      }
    })
  end

  defmodule AlertInput do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "AlertInput",
      description: "Input for alert routing",
      type: :object,
      properties: %{
        alert_type: %Schema{type: :string},
        severity_level: %Schema{
          type: :string,
          enum: ["low", "medium", "high", "critical"]
        },
        data: %Schema{type: :object},
        recipients: %Schema{type: :array, items: %Schema{type: :string}},
        channels: %Schema{
          type: :array,
          items: %Schema{
            type: :string,
            enum: ["email", "slack", "webhook", "sms"]
          }
        }
      },
      required: [:alert_type, :severity_level, :data]
    })
  end

  defmodule AlertRoute do
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "AlertRoute",
      description: "Alert routing information",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        route_type: %Schema{type: :string},
        severity_level: %Schema{type: :string},
        recipients: %Schema{type: :array, items: %Schema{type: :string}},
        channels: %Schema{type: :array, items: %Schema{type: :string}},
        delivery_status: %Schema{
          type: :string,
          enum: ["pending", "sent", "delivered", "failed"]
        },
        delivered_at: %Schema{type: :string, format: :"date-time", nullable: true}
      }
    })
  end

  # Schema aliases for controller usage
  defmodule IntentClassificationInput do
    defdelegate schema(), to: IntentInput
  end

  defmodule NarrativeInput do
    defdelegate schema(), to: NarrativeRequest
  end

  defmodule NarrativeResponse do
    defdelegate schema(), to: Narrative
  end

  defmodule AlertRoutingInput do
    defdelegate schema(), to: AlertInput
  end

  defmodule AlertRoutingResponse do
    defdelegate schema(), to: AlertRoute
  end
end
