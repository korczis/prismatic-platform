defmodule SparklineWeb.Schemas.DualAnalysisApi do
  @moduledoc """
  OpenAPI schemas for Dual Analysis API

  Defines request/response schemas for dual post comparison endpoints.
  Implements the LOCKED comparison schema with exact field specifications.
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  # ============================================================================
  # REQUEST SCHEMAS
  # ============================================================================

  defmodule DualAnalysisRequest do
    @moduledoc """
    Request schema for dual post comparison analysis.

    Requires both post_a and post_b content for comparison.
    Costs exactly 2 credits (2 analyses × 1 credit each).
    """

    OpenApiSpex.schema(%{
      title: "DualAnalysisRequest",
      description: "Request to analyze and compare two posts",
      type: :object,
      required: [:post_a, :post_b],
      properties: %{
        post_a: %Schema{
          type: :object,
          description: "First post for comparison",
          required: [:content],
          properties: %{
            content: %Schema{
              type: :string,
              description: "Text content of first post",
              minLength: 1,
              maxLength: 10_000,
              example:
                "🚀 Excited to announce our new AI platform! This will revolutionize content creation."
            },
            image_url: %Schema{
              type: :string,
              format: :uri,
              description: "Optional image URL for first post",
              example:
                "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"
            },
            caption: %Schema{
              type: :string,
              description: "Optional caption for first post image",
              maxLength: 1000,
              example: "Product launch celebration"
            },
            metadata: %Schema{
              type: :object,
              description: "Additional metadata for first post",
              additionalProperties: true,
              example: %{
                campaign_id: "launch-2025-a",
                tags: ["product-launch", "ai"]
              }
            }
          }
        },
        post_b: %Schema{
          type: :object,
          description: "Second post for comparison",
          required: [:content],
          properties: %{
            content: %Schema{
              type: :string,
              description: "Text content of second post",
              minLength: 1,
              maxLength: 10_000,
              example:
                "💡 Introducing our game-changing AI solution. Content creators, this is for you!"
            },
            image_url: %Schema{
              type: :string,
              format: :uri,
              description: "Optional image URL for second post",
              example:
                "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549607/another_image.jpg"
            },
            caption: %Schema{
              type: :string,
              description: "Optional caption for second post image",
              maxLength: 1000,
              example: "Innovation showcase"
            },
            metadata: %Schema{
              type: :object,
              description: "Additional metadata for second post",
              additionalProperties: true,
              example: %{
                campaign_id: "launch-2025-b",
                tags: ["innovation", "solution"]
              }
            }
          }
        },
        platform: %Schema{
          type: :string,
          enum: ["x", "linkedin", "instagram", "tiktok", "facebook"],
          description: "Target social media platform for analysis",
          default: "x",
          example: "linkedin"
        },
        mode: %Schema{
          type: :string,
          description: "Analysis mode (always 'core' for API)",
          default: "core",
          example: "core"
        }
      },
      example: %{
        post_a: %{
          content:
            "🚀 Excited to announce our new AI-powered content platform launching next week! This revolutionary technology transforms how businesses create, analyze, and optimize social media content. We've combined cutting-edge machine learning with intuitive design to deliver unprecedented insights into viral content patterns, audience engagement, and content performance. Join thousands of content creators already using our platform to amplify their reach and impact.",
          image_url:
            "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg",
          caption: "AI platform product launch",
          metadata: %{campaign_id: "launch-2025-a", variant: "excitement"}
        },
        post_b: %{
          content:
            "💡 Introducing our game-changing AI solution designed specifically for content creators and social media managers. Our platform helps you optimize your content strategy with data-driven insights, comprehensive analytics, and actionable recommendations. Whether you're building brand awareness or driving engagement, our tools give you the competitive edge you need. Visit our website today to learn more about features, pricing, and how we can help transform your content performance.",
          metadata: %{campaign_id: "launch-2025-b", variant: "direct"}
        },
        platform: "linkedin"
      }
    })
  end

  # ============================================================================
  # COMPARISON SCHEMAS (LOCKED SCHEMA - EXACT FIELD SPECIFICATION)
  # ============================================================================

  defmodule ComparisonMetrics do
    @moduledoc """
    Detailed comparison metrics between two posts.
    """

    OpenApiSpex.schema(%{
      title: "ComparisonMetrics",
      description: "Detailed metrics comparison between post A and post B",
      type: :object,
      properties: %{
        viral_score_diff: %Schema{
          type: :number,
          description: "Viral score difference (post_a - post_b)",
          example: 0.15
        },
        viral_score_diff_percent: %Schema{
          type: :number,
          description: "Viral score difference as percentage",
          example: 21.4
        },
        engagement_rate_diff: %Schema{
          type: :number,
          description: "Engagement rate difference (post_a - post_b)",
          example: 0.08
        },
        engagement_rate_diff_percent: %Schema{
          type: :number,
          description: "Engagement rate difference as percentage",
          example: 12.3
        },
        reach_score_diff: %Schema{
          type: :number,
          description: "Reach score difference (post_a - post_b)",
          example: 0.05
        },
        reach_score_diff_percent: %Schema{
          type: :number,
          description: "Reach score difference as percentage",
          example: 7.1
        },
        share_score_diff: %Schema{
          type: :number,
          description: "Share score difference (post_a - post_b)",
          example: 0.12
        },
        share_score_diff_percent: %Schema{
          type: :number,
          description: "Share score difference as percentage",
          example: 15.8
        }
      }
    })
  end

  defmodule ComparisonResult do
    @moduledoc """
    Comparison result with LOCKED schema specification.

    CRITICAL: Field names, types, and enums are LOCKED and cannot be changed.
    This schema must match exactly what the DualComparisonEngine returns.
    """

    OpenApiSpex.schema(%{
      title: "ComparisonResult",
      description: "Comparison analysis result between two posts (LOCKED SCHEMA)",
      type: :object,
      required: [
        :winner,
        :confidence,
        :confidence_level,
        :primary_driver_metric,
        :reason_short,
        :metrics,
        :strengths,
        :tradeoffs,
        :recommendation,
        :summary
      ],
      properties: %{
        winner: %Schema{
          type: :string,
          enum: ["post_a", "post_b", "tie", "inconclusive"],
          description: "Which post performs better",
          example: "post_a"
        },
        confidence: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Confidence level in the comparison result",
          example: 0.78
        },
        confidence_level: %Schema{
          type: :string,
          enum: ["low", "medium", "high"],
          description: "Categorical confidence level",
          example: "high"
        },
        primary_driver_metric: %Schema{
          type: :string,
          description: "Primary metric driving the winner decision",
          example: "viral_score"
        },
        reason_short: %Schema{
          type: :string,
          description: "Brief explanation of why this post won (max 280 chars)",
          maxLength: 280,
          example:
            "Post A has 21% higher viral potential due to stronger emotional engagement and shareability signals."
        },
        metrics: %OpenApiSpex.Reference{"$ref": "#/components/schemas/ComparisonMetrics"},
        strengths: %Schema{
          type: :object,
          description: "Strengths of each post",
          properties: %{
            post_a: %Schema{
              type: :array,
              items: %Schema{type: :string},
              description: "Strengths of post A",
              example: ["Strong emotional appeal", "High shareability", "Clear value proposition"]
            },
            post_b: %Schema{
              type: :array,
              items: %Schema{type: :string},
              description: "Strengths of post B",
              example: ["Direct call-to-action", "Professional tone", "Target audience clarity"]
            }
          }
        },
        tradeoffs: %Schema{
          type: :object,
          description: "Tradeoffs and potential weaknesses",
          properties: %{
            post_a: %Schema{
              type: :array,
              items: %Schema{type: :string},
              description: "Potential weaknesses of post A",
              example: ["May be too casual for professional audience"]
            },
            post_b: %Schema{
              type: :array,
              items: %Schema{type: :string},
              description: "Potential weaknesses of post B",
              example: ["Lower emotional engagement", "Less viral potential"]
            }
          }
        },
        recommendation: %Schema{
          type: :string,
          description: "Strategic recommendation based on comparison",
          example:
            "Use Post A for maximum viral reach, but consider Post B for lead generation campaigns."
        },
        summary: %Schema{
          type: :string,
          description: "Executive summary of the comparison analysis",
          example:
            "Post A outperforms Post B with 21% higher viral potential, driven primarily by stronger emotional engagement and shareability signals."
        }
      }
    })
  end

  # ============================================================================
  # RESPONSE SCHEMAS
  # ============================================================================

  defmodule DualAnalysisResponse do
    @moduledoc """
    Complete dual analysis response containing both individual analyses and comparison.
    """

    OpenApiSpex.schema(%{
      title: "DualAnalysisResponse",
      description: "Dual post comparison analysis response",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:post_a, :post_b, :comparison, :meta],
          properties: %{
            post_a: %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisResponse"},
            post_b: %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisResponse"},
            comparison: %OpenApiSpex.Reference{"$ref": "#/components/schemas/ComparisonResult"},
            meta: %Schema{
              type: :object,
              required: [:credits_consumed, :request_id],
              properties: %{
                credits_consumed: %Schema{
                  type: :integer,
                  description: "Credits consumed (always 2 for dual analysis)",
                  example: 2
                },
                request_id: %Schema{
                  type: :string,
                  format: :uuid,
                  description: "Unique request identifier for billing",
                  example: "req-550e8400-e29b-41d4-a716-446655440000"
                },
                processing_time_ms: %Schema{
                  type: :number,
                  description: "Total processing time in milliseconds",
                  example: 12_450.5
                },
                timestamp: %Schema{
                  type: :string,
                  format: :datetime,
                  description: "Analysis completion timestamp",
                  example: "2025-01-23T14:30:45Z"
                }
              }
            }
          }
        }
      }
    })
  end

  defmodule DualHistoryItem do
    @moduledoc """
    Single item in dual comparison history.
    """

    OpenApiSpex.schema(%{
      title: "DualHistoryItem",
      description: "Historical dual comparison record",
      type: :object,
      required: [:id, :winner, :confidence, :post_a_preview, :post_b_preview, :created_at],
      properties: %{
        id: %Schema{
          type: :string,
          format: :uuid,
          description: "Comparison unique identifier",
          example: "comp-550e8400-e29b-41d4-a716-446655440000"
        },
        winner: %Schema{
          type: :string,
          enum: ["post_a", "post_b", "tie", "inconclusive"],
          description: "Comparison winner",
          example: "post_a"
        },
        confidence: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Comparison confidence",
          example: 0.78
        },
        confidence_level: %Schema{
          type: :string,
          enum: ["low", "medium", "high"],
          description: "Categorical confidence level",
          example: "high"
        },
        primary_driver_metric: %Schema{
          type: :string,
          description: "Primary metric that determined the winner",
          example: "viral_score"
        },
        reason_short: %Schema{
          type: :string,
          description: "Brief explanation of the result",
          example: "Post A had 21% higher viral potential"
        },
        post_a_preview: %Schema{
          type: :string,
          description: "Truncated preview of post A content (max 120 chars)",
          maxLength: 120,
          example:
            "🚀 Excited to announce our new AI platform! This will revolutionize content creation..."
        },
        post_b_preview: %Schema{
          type: :string,
          description: "Truncated preview of post B content (max 120 chars)",
          maxLength: 120,
          example:
            "💡 Introducing our game-changing AI solution. Content creators, this is for you..."
        },
        key_metrics: %Schema{
          type: :object,
          description: "Key metrics summary for quick comparison",
          properties: %{
            viral_score_a: %Schema{type: :number, description: "Post A viral score"},
            viral_score_b: %Schema{type: :number, description: "Post B viral score"},
            engagement_rate_a: %Schema{type: :number, description: "Post A engagement rate"},
            engagement_rate_b: %Schema{type: :number, description: "Post B engagement rate"},
            winner_advantage: %Schema{type: :number, description: "Winner's advantage percentage"}
          }
        },
        credits_consumed: %Schema{
          type: :integer,
          description: "Credits consumed for this comparison (always 2)",
          example: 2
        },
        created_at: %Schema{
          type: :string,
          format: :datetime,
          description: "Comparison creation timestamp",
          example: "2025-01-23T14:30:45Z"
        }
      }
    })
  end

  defmodule DualHistoryResponse do
    @moduledoc """
    Paginated dual comparison history response.
    """

    OpenApiSpex.schema(%{
      title: "DualHistoryResponse",
      description: "Dual comparison history with pagination",
      type: :object,
      required: [:data, :meta],
      properties: %{
        data: %Schema{
          type: :array,
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualHistoryItem"},
          description: "List of historical dual comparisons (max 15, ordered by newest first)"
        },
        meta: %Schema{
          type: :object,
          required: [:count, :workspace_id, :timestamp],
          properties: %{
            count: %Schema{
              type: :integer,
              description: "Number of comparisons returned (max 15)",
              minimum: 0,
              maximum: 15,
              example: 10
            },
            workspace_id: %Schema{
              type: :string,
              format: :uuid,
              description: "Workspace identifier",
              example: "ws-550e8400-e29b-41d4-a716-446655440000"
            },
            timestamp: %Schema{
              type: :string,
              format: :datetime,
              description: "Response generation timestamp",
              example: "2025-01-23T15:00:00Z"
            }
          }
        }
      }
    })
  end

  # ============================================================================
  # ERROR SCHEMAS
  # ============================================================================

  defmodule DualAnalysisErrorResponse do
    @moduledoc """
    Error response schema for dual analysis endpoints.
    """

    OpenApiSpex.schema(%{
      title: "DualAnalysisErrorResponse",
      description: "Error response for failed dual analysis requests",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :object,
          required: [:message],
          properties: %{
            message: %Schema{
              type: :string,
              description: "Error message",
              example: "Insufficient credits for dual analysis"
            },
            code: %Schema{
              type: :string,
              description: "Error code",
              example: "insufficient_credits"
            },
            details: %Schema{
              type: :object,
              additionalProperties: true,
              description: "Additional error details"
            }
          }
        }
      }
    })
  end
end
