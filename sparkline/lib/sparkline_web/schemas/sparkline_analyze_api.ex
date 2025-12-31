defmodule SparklineWeb.Schemas.SparklineAnalyzeApi do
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

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule AnalyzeRequest do
    @moduledoc """
    Request schema for Sparkline CORE analysis.

    Provides comprehensive epistemic and engagement analysis with platform-specific context.
    """

    OpenApiSpex.schema(%{
      title: "SparklineAnalyzeRequest",
      description: "Content analysis request for Sparkline CORE engine",
      type: :object,
      required: [:content],
      properties: %{
        content: %Schema{
          type: :string,
          description:
            "Text content to analyze for epistemic confidence and engagement prediction",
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
        }
      },
      example: %{
        content:
          "🚀 Just launched our new AI-powered content optimization platform! After 18 months of development, we're finally ready to help content creators 10x their engagement.",
        platform: "x",
        timing: "evening"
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
          required: [:request_id, :engine_version],
          properties: %{
            request_id: %Schema{
              type: :string,
              description: "Unique identifier for this analysis request",
              example: "sparkline_abc123"
            },
            engine_version: %Schema{
              type: :string,
              description: "Sparkline CORE engine version",
              example: "1.1.0"
            },
            timestamp: %Schema{
              type: :string,
              format: :datetime,
              description: "Analysis completion timestamp (ISO 8601)",
              example: "2025-01-01T12:00:00Z"
            },
            processing_time_ms: %Schema{
              type: :number,
              description: "Total analysis processing time in milliseconds (~8000ms for CORE)",
              example: 8234.5
            },
            deterministic: %Schema{
              type: :boolean,
              description: "Whether analysis uses deterministic seed for reproducibility",
              example: true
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
              description: "Best optimization scenario identified from counterfactual analysis",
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
              description: "Platform algorithmic gates analysis results",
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
            request_id: "sparkline_abc123",
            timestamp: "2025-01-01T12:00:00Z",
            processing_time_ms: 8234.5,
            confidence_score: 0.85,
            deterministic_seed: 12345,
            top_reasons: ["Strong hook", "Trending topic", "Clear value proposition"],
            weak_signals: [],
            epistemic: %{
              confidence: 0.85,
              evidence: [],
              recommendation: "Post with confidence"
            },
            recommendations: %{
              timing: "Post during peak hours",
              hashtags: ["#AI", "#ContentStrategy"]
            },
            distribution_simulation: %{
              viral_probability: 0.23,
              expected_engagement: 450
            },
            platform_gates: %{
              primary_platform: "x",
              platform_scores: %{"x" => 0.8, "linkedin" => 0.65}
            },
            counterfactuals: %{
              scenarios: []
            },
            audience_resonance: %{
              primary_archetype: "builders"
            },
            epistemic_split: %{
              content_confidence: 0.9,
              model_confidence: 0.8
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
              enum: ["invalid_content", "invalid_platform", "analysis_failed"],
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
