defmodule PrismaticWeb.Schemas.DecisionCoreSchemas do
  @moduledoc """
  OpenAPI schemas for Decision Core closed-loop pipeline endpoints.

  Defines comprehensive request/response schemas for decision submission,
  trace retrieval, outcome recording, and calibration summary operations.
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  defmodule DecisionRequest do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Decision Request",
      description: "Request body for submitting a decision to the closed-loop pipeline.",
      type: :object,
      properties: %{
        title: %Schema{
          type: :string,
          description: "Short title describing the decision",
          example: "Should we invest in Acme Corp?"
        },
        problem_statement: %Schema{
          type: :string,
          description: "Detailed problem statement for evaluation",
          example: "Evaluate the investment opportunity in Acme Corp based on financials and market position."
        },
        context: %Schema{
          type: :string,
          description: "Optional additional context for the decision",
          nullable: true,
          example: "Series B round, $10M valuation"
        },
        structured_data: %Schema{
          type: :object,
          description: "Optional structured data (e.g. financial metrics)",
          additionalProperties: true,
          nullable: true,
          example: %{"revenue" => 1_000_000, "growth_rate" => 0.25}
        },
        constraints: %Schema{
          type: :object,
          description: "Optional constraints for the decision",
          additionalProperties: true,
          nullable: true,
          example: %{"budget" => "limited", "timeline" => "Q2 2026"}
        },
        source_type: %Schema{
          type: :string,
          description: "Source of the decision request",
          enum: ["manual", "api", "system"],
          default: "api",
          example: "api"
        },
        submitted_by: %Schema{
          type: :string,
          description: "Identifier of the submitter",
          nullable: true,
          example: "user@example.com"
        },
        unstructured_data: %Schema{
          type: :string,
          description: "Optional free-form unstructured data",
          nullable: true,
          example: "Additional notes from analyst review"
        }
      },
      required: [:title, :problem_statement],
      example: %{
        "title" => "Should we invest in Acme Corp?",
        "problem_statement" => "Evaluate the investment opportunity based on financials.",
        "context" => "Series B round",
        "structured_data" => %{"revenue" => 1_000_000},
        "constraints" => %{"budget" => "limited"},
        "source_type" => "api",
        "submitted_by" => "user@example.com"
      }
    })
  end

  defmodule DecisionInputSummary do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Decision Input Summary",
      description: "Summary of the decision input that was submitted.",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Decision input ID"},
        title: %Schema{type: :string, description: "Decision title"},
        problem_statement: %Schema{type: :string, description: "Problem statement"},
        context: %Schema{type: :string, nullable: true, description: "Context"},
        structured_data: %Schema{type: :object, additionalProperties: true},
        constraints: %Schema{type: :object, additionalProperties: true},
        source_type: %Schema{type: :string},
        submitted_by: %Schema{type: :string, nullable: true},
        status: %Schema{type: :string},
        inserted_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :title, :problem_statement, :status]
    })
  end

  defmodule HypothesisSummary do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Hypothesis Summary",
      description: "A generated hypothesis with supporting and contradictory signals.",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Hypothesis ID"},
        ordinal: %Schema{type: :integer, description: "Hypothesis ordinal position"},
        claim: %Schema{type: :string, description: "The hypothesis claim"},
        reasoning_summary: %Schema{type: :string, description: "Summary of reasoning"},
        assumptions: %Schema{type: :array, items: %Schema{type: :string}},
        supporting_signals: %Schema{type: :array, items: %Schema{type: :string}},
        contradictory_signals: %Schema{type: :array, items: %Schema{type: :string}}
      },
      required: [:id, :ordinal, :claim],
      example: %{
        "id" => "550e8400-e29b-41d4-a716-446655440001",
        "ordinal" => 1,
        "claim" => "Investment will yield positive returns within 3 years",
        "reasoning_summary" => "Strong revenue growth and market position",
        "assumptions" => ["Market conditions remain stable"],
        "supporting_signals" => ["25% YoY revenue growth"],
        "contradictory_signals" => ["High burn rate"]
      }
    })
  end

  defmodule EvaluationSummary do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Evaluation Summary",
      description: "Evaluation scores and risk assessment for a hypothesis.",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Evaluation ID"},
        hypothesis_id: %Schema{type: :string, format: :uuid},
        confidence_score: %Schema{
          type: :number,
          format: :float,
          minimum: 0.0,
          maximum: 1.0,
          description: "Confidence score (0.0-1.0)"
        },
        uncertainty_score: %Schema{
          type: :number,
          format: :float,
          minimum: 0.0,
          maximum: 1.0,
          description: "Uncertainty score (0.0-1.0)"
        },
        risk_score: %Schema{
          type: :number,
          format: :float,
          minimum: 0.0,
          maximum: 1.0,
          description: "Risk score (0.0-1.0)"
        },
        missing_data: %Schema{type: :array, items: %Schema{type: :string}},
        risk_factors: %Schema{type: :array, items: %Schema{type: :string}},
        evaluator_version: %Schema{type: :string},
        evaluation_trace: %Schema{type: :object, additionalProperties: true}
      },
      required: [:id, :hypothesis_id, :confidence_score],
      example: %{
        "id" => "550e8400-e29b-41d4-a716-446655440002",
        "hypothesis_id" => "550e8400-e29b-41d4-a716-446655440001",
        "confidence_score" => 0.78,
        "uncertainty_score" => 0.15,
        "risk_score" => 0.32,
        "missing_data" => ["Q4 financials"],
        "risk_factors" => ["Market volatility"],
        "evaluator_version" => "1.0.0"
      }
    })
  end

  defmodule DecisionSummary do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Decision Summary",
      description: "The selected decision with scoring, rationale, and deterministic fingerprint.",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Decision ID"},
        selected_hypothesis_id: %Schema{type: :string, format: :uuid},
        decision_score: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
        confidence_score: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
        uncertainty_score: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
        risk_score: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
        selection_rationale: %Schema{type: :string, description: "Why this hypothesis was selected"},
        reasoning_trace: %Schema{type: :object, additionalProperties: true},
        engine_version: %Schema{type: :string},
        deterministic_fingerprint: %Schema{
          type: :string,
          description: "SHA-256 fingerprint for reproducibility verification"
        },
        inserted_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :selected_hypothesis_id, :decision_score, :deterministic_fingerprint],
      example: %{
        "id" => "550e8400-e29b-41d4-a716-446655440003",
        "selected_hypothesis_id" => "550e8400-e29b-41d4-a716-446655440001",
        "decision_score" => 0.82,
        "confidence_score" => 0.78,
        "uncertainty_score" => 0.15,
        "risk_score" => 0.32,
        "selection_rationale" => "Highest confidence with acceptable risk profile",
        "engine_version" => "1.0.0",
        "deterministic_fingerprint" => "a1b2c3d4e5f6..."
      }
    })
  end

  defmodule DecisionTrace do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Decision Trace",
      description: """
      Full decision trace including the input, generated hypotheses,
      evaluations, and the final deterministic decision.
      """,
      type: :object,
      properties: %{
        input: DecisionInputSummary,
        hypotheses: %Schema{
          type: :array,
          items: HypothesisSummary,
          description: "Generated hypotheses"
        },
        evaluations: %Schema{
          type: :array,
          items: EvaluationSummary,
          description: "Hypothesis evaluations"
        },
        decision: DecisionSummary
      },
      required: [:input, :hypotheses, :evaluations, :decision]
    })
  end

  defmodule OutcomeRequest do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Outcome Request",
      description: "Request body for attaching a real-world outcome to a decision.",
      type: :object,
      properties: %{
        outcome_label: %Schema{
          type: :string,
          description: "Outcome classification",
          enum: ["success", "failure", "partial", "inconclusive"]
        },
        success_score: %Schema{
          type: :number,
          format: :float,
          minimum: 0.0,
          maximum: 1.0,
          description: "Observed success score (0.0-1.0)"
        },
        outcome_value: %Schema{
          type: :string,
          description: "Free-form outcome description",
          nullable: true,
          example: "Deal closed successfully"
        },
        observed_facts: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "List of observed facts supporting the outcome",
          example: ["Revenue exceeded projections", "Timeline met"]
        },
        notes: %Schema{
          type: :string,
          description: "Additional notes",
          nullable: true,
          example: "Completed ahead of schedule"
        },
        measured_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "When the outcome was measured (defaults to now)",
          nullable: true,
          example: "2026-04-08T12:00:00Z"
        }
      },
      required: [:outcome_label, :success_score],
      example: %{
        "outcome_label" => "success",
        "success_score" => 0.85,
        "outcome_value" => "Deal closed successfully",
        "observed_facts" => ["Revenue exceeded projections"],
        "notes" => "Completed ahead of schedule",
        "measured_at" => "2026-04-08T12:00:00Z"
      }
    })
  end

  defmodule OutcomeSummary do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Outcome Summary",
      description: "Recorded outcome for a decision.",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        outcome_label: %Schema{type: :string, enum: ["success", "failure", "partial", "inconclusive"]},
        outcome_value: %Schema{type: :string, nullable: true},
        success_score: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
        observed_facts: %Schema{type: :array, items: %Schema{type: :string}},
        notes: %Schema{type: :string, nullable: true},
        measured_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :outcome_label, :success_score]
    })
  end

  defmodule CalibrationEvent do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Calibration Event",
      description: "A single calibration event comparing predicted confidence vs observed success.",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        predicted_confidence: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
        observed_success: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
        calibration_delta: %Schema{
          type: :number,
          format: :float,
          description: "Difference between predicted and observed"
        },
        absolute_error: %Schema{type: :number, format: :float, minimum: 0.0},
        bucket: %Schema{type: :string, description: "Confidence bucket (e.g. 0.7-0.8)"},
        model_version: %Schema{type: :string},
        inserted_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :predicted_confidence, :observed_success, :calibration_delta]
    })
  end

  defmodule OutcomeResponse do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Outcome Response",
      description: "Response after attaching an outcome, including the computed calibration event.",
      type: :object,
      properties: %{
        outcome: OutcomeSummary,
        calibration: CalibrationEvent
      },
      required: [:outcome, :calibration],
      example: %{
        "outcome" => %{
          "id" => "550e8400-e29b-41d4-a716-446655440010",
          "outcome_label" => "success",
          "success_score" => 0.85,
          "outcome_value" => "Deal closed",
          "observed_facts" => ["Revenue exceeded projections"],
          "notes" => "Ahead of schedule",
          "measured_at" => "2026-04-08T12:00:00Z"
        },
        "calibration" => %{
          "id" => "550e8400-e29b-41d4-a716-446655440011",
          "predicted_confidence" => 0.78,
          "observed_success" => 0.85,
          "calibration_delta" => -0.07,
          "absolute_error" => 0.07,
          "bucket" => "0.7-0.8",
          "model_version" => "1.0.0"
        }
      }
    })
  end

  defmodule CalibrationSummary do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Calibration Summary",
      description: "Aggregated calibration metrics across all decisions with per-bucket breakdown.",
      type: :object,
      properties: %{
        total_events: %Schema{
          type: :integer,
          description: "Total number of calibration events",
          example: 42
        },
        mean_absolute_error: %Schema{
          type: :number,
          format: :float,
          description: "Mean absolute error across all events",
          example: 0.12
        },
        mean_delta: %Schema{
          type: :number,
          format: :float,
          description: "Mean calibration delta (predicted - observed)",
          example: -0.03
        },
        buckets: %Schema{
          type: :object,
          description: "Per-bucket calibration breakdown",
          additionalProperties: %Schema{
            type: :object,
            properties: %{
              count: %Schema{type: :integer},
              mean_predicted: %Schema{type: :number, format: :float},
              mean_observed: %Schema{type: :number, format: :float},
              mean_error: %Schema{type: :number, format: :float}
            }
          },
          example: %{
            "0.7-0.8" => %{
              "count" => 15,
              "mean_predicted" => 0.75,
              "mean_observed" => 0.72,
              "mean_error" => 0.08
            }
          }
        }
      },
      required: [:total_events, :mean_absolute_error, :mean_delta, :buckets]
    })
  end

  defmodule DecisionListItem do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Decision List Item",
      description: "Summary item for decision listing.",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Decision input ID"},
        title: %Schema{type: :string, description: "Decision title"},
        status: %Schema{
          type: :string,
          description: "Current status",
          enum: ["pending", "processing", "decided", "outcome_recorded"]
        },
        source_type: %Schema{type: :string, enum: ["manual", "api", "system"]},
        submitted_by: %Schema{type: :string, nullable: true},
        has_decision: %Schema{type: :boolean, description: "Whether a decision has been made"},
        inserted_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :title, :status, :has_decision, :inserted_at],
      example: %{
        "id" => "550e8400-e29b-41d4-a716-446655440000",
        "title" => "Should we invest in Acme Corp?",
        "status" => "decided",
        "source_type" => "api",
        "submitted_by" => "user@example.com",
        "has_decision" => true,
        "inserted_at" => "2026-04-08T10:00:00Z"
      }
    })
  end
end
