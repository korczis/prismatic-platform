defmodule PrismaticWeb.Schemas.SparklineAnalyzeApi do
  @moduledoc """
  OpenAPI schemas for Sparkline CORE Testing API

  Defines strict request/response schemas for the Sparkline CORE analysis endpoint.
  Used for OpenAPI documentation and request/response validation in Swagger UI.

  ## Design Principles

  - Explicit and strict validation
  - Clear field descriptions for non-developers
  - Rich examples for manual testing
  - Complete documentation of all epistemic fields
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  defmodule AnalyzeRequest do
    @moduledoc """
    Request schema for Sparkline CORE analysis.

    Supports both LITE and CORE modes with platform-specific context.
    """

    OpenApiSpex.schema(%{
      title: "SparklineAnalyzeRequest",
      description: "Content analysis request for Sparkline CORE engine",
      type: :object,
      required: [:content],
      properties: %{
        content: %Schema{
          type: :string,
          description: "Text content to analyze for epistemic confidence and engagement prediction",
          minLength: 1,
          maxLength: 10_000,
          example:
            "🚀 Just launched our new AI-powered content optimization platform! After 18 months of development, we're finally ready to help content creators 10x their engagement. Built with cutting-edge machine learning algorithms that analyze millions of viral posts to predict what resonates with your audience."
        },
        platform: %Schema{
          type: :string,
          enum: ["linkedin", "x", "instagram", "tiktok"],
          description: "Target social media platform for analysis",
          default: "x",
          example: "x"
        },
        timing: %Schema{
          type: :string,
          enum: ["now", "morning", "evening"],
          description: "Posting time preference for timing optimization analysis",
          default: "now",
          example: "evening"
        },
        mode: %Schema{
          type: :string,
          enum: ["lite", "core"],
          description: "Analysis mode: 'lite' for fast epistemic analysis (~100ms), 'core' for full simulation (~8s)",
          default: "core",
          example: "core"
        }
      },
      example: %{
        content:
          "🚀 Just launched our new AI-powered content optimization platform! After 18 months of development, we're finally ready to help content creators 10x their engagement.",
        platform: "x",
        timing: "evening",
        mode: "core"
      }
    })
  end

  defmodule AnalyzeResponse do
    @moduledoc """
    Response schema for successful Sparkline CORE analysis.

    Contains meta information, human-readable summary, and complete raw output.
    """

    OpenApiSpex.schema(%{
      title: "SparklineAnalyzeResponse",
      description: "Successful analysis response from Sparkline CORE engine",
      type: :object,
      required: [:meta, :summary, :raw],
      properties: %{
        meta: %Schema{
          type: :object,
          description: "Analysis metadata and engine information",
          required: [:request_id, :engine_version, :mode],
          properties: %{
            request_id: %Schema{
              type: :string,
              description: "Unique identifier for this analysis request",
              example: "sparkline_abc123"
            },
            engine_version: %Schema{
              type: :string,
              description: "Sparkline CORE engine version",
              example: "1.0.0"
            },
            mode: %Schema{
              type: :string,
              enum: ["lite", "core"],
              description: "Analysis mode that was executed",
              example: "core"
            },
            timestamp: %Schema{
              type: :string,
              format: :datetime,
              description: "Analysis completion timestamp (ISO 8601)",
              example: "2025-01-01T12:00:00Z"
            },
            processing_time_ms: %Schema{
              type: :number,
              description: "Total analysis processing time in milliseconds",
              example: 8234.5
            }
          }
        },
        summary: %Schema{
          type: :object,
          description: "Human-readable analysis summary for non-developers",
          required: [:confidence, :warnings],
          properties: %{
            top_scenario: %Schema{
              type: :string,
              description: "Best optimization scenario identified (CORE mode only)",
              example: "headline_optimization: +23.0% improvement"
            },
            confidence: %Schema{
              type: :number,
              minimum: 0.0,
              maximum: 1.0,
              description: "Overall confidence score (0.0 = low, 1.0 = high)",
              example: 0.85
            },
            platform_gate: %Schema{
              type: :string,
              description: "Platform algorithmic gates analysis (CORE mode only)",
              example: "3/5 gates passed"
            },
            warnings: %Schema{
              type: :array,
              description: "Analysis warnings and epistemic uncertainty markers",
              items: %Schema{type: :string},
              example: ["High uncertainty detected: 2 uncertainty markers"]
            }
          }
        },
        raw: %Schema{
          type: :object,
          description: "Complete raw output from Sparkline CORE engine",
          additionalProperties: true,
          example: %{
            mode: "core",
            request_id: "sparkline_abc123",
            timestamp: "2025-01-01T12:00:00Z",
            orchestration_time_ms: 8.5,
            lite_results: %{
              confidence_score: 0.85,
              credibility: "high",
              epistemic_factors: %{},
              truth_claims: [],
              uncertainty_markers: []
            },
            core_results: %{
              distribution: %{},
              platform_gates: %{},
              counterfactual: %{
                counterfactual_scenarios: [
                  %{
                    scenario_type: "headline_optimization",
                    expected_improvement_pct: 23.0
                  }
                ]
              },
              audience_resonance: %{}
            },
            summary: %{
              confidence_score: 0.85
            }
          }
        }
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc """
    Error response schema for failed analysis requests.
    """

    OpenApiSpex.schema(%{
      title: "SparklineErrorResponse",
      description: "Error response for failed analysis requests",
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
              enum: ["invalid_content", "invalid_platform", "invalid_mode", "analysis_failed"],
              example: "invalid_content"
            },
            message: %Schema{
              type: :string,
              description: "Human-readable error message",
              example: "Content field is required and must be a non-empty string"
            },
            details: %Schema{
              type: :string,
              description: "Additional details and guidance for fixing the error",
              example: "Provide content text between 1 and 10,000 characters"
            }
          }
        }
      },
      example: %{
        error: %{
          code: "invalid_content",
          message: "Content field is required and must be a non-empty string",
          details: "Provide content text between 1 and 10,000 characters"
        }
      }
    })
  end
end
