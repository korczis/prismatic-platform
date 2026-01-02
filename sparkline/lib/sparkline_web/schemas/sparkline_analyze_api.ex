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
          enum: ["x", "linkedin", "instagram", "tiktok", "threads"],
          description: "Target social media platform for analysis (optional)",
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
          "Test via Swagger UI. Verify CORE analysis and decision gates.",
        platform: "x"
      }
    })
  end

  defmodule AnalyzeResponse do
    @moduledoc """
    Response schema for successful Sparkline CORE analysis.

    Contains comprehensive analysis results including epistemic status, platform intelligence,
    counterfactuals, and explanations.
    """

    OpenApiSpex.schema(%{
      title: "SparklineAnalyzeResponse",
      description: "Successful analysis response from Sparkline CORE engine",
      type: :object,
      required: [:meta, :analysis, :platform_intelligence, :counterfactuals, :explanations, :debug_available],
      properties: %{
        meta: %Schema{
          type: :object,
          description: "Analysis metadata and engine information",
          required: [:engine_version, :request_id, :deterministic, :timestamp, :processing_time_ms, :deterministic_seed],
          properties: %{
            engine_version: %Schema{
              type: :string,
              description: "Sparkline CORE engine version",
              example: "1.1.0"
            },
            request_id: %Schema{
              type: :string,
              format: :uuid,
              description: "Unique identifier for this analysis request",
              example: "sparkline_abc123"
            },
            deterministic: %Schema{
              type: :boolean,
              description: "Whether analysis uses deterministic seed for reproducibility",
              example: true
            },
            timestamp: %Schema{
              type: :string,
              format: :"date-time",
              description: "Analysis completion timestamp (ISO 8601)",
              example: "2025-01-01T12:00:00Z"
            },
            processing_time_ms: %Schema{
              type: :integer,
              minimum: 0,
              description: "Total analysis processing time in milliseconds",
              example: 8234
            },
            deterministic_seed: %Schema{
              type: :integer,
              description: "Seed used for deterministic analysis",
              example: 12345
            }
          }
        },
        analysis: %Schema{
          type: :object,
          description: "Core analysis results and metrics",
          required: [:score, :confidence, :uncertainty, :decision, :decision_label, :epistemic_status],
          properties: %{
            score: %Schema{
              type: :number,
              minimum: 0.0,
              maximum: 100.0,
              description: "Overall content quality score (0-100)",
              example: 85.5
            },
            confidence: %Schema{
              type: :number,
              minimum: 0.0,
              maximum: 1.0,
              description: "Confidence level in the analysis (0.0-1.0)",
              example: 0.85
            },
            uncertainty: %Schema{
              type: :number,
              minimum: 0.0,
              maximum: 1.0,
              description: "Uncertainty level in the analysis (0.0-1.0)",
              example: 0.15
            },
            decision: %Schema{
              type: :string,
              enum: ["post", "revise_content", "do_not_post"],
              description: "Canonical decision recommendation",
              example: "post"
            },
            decision_label: %Schema{
              type: :string,
              description: "Human-readable decision label",
              example: "Post with confidence"
            },
            epistemic_status: %Schema{
              type: :string,
              description: "Epistemic quality status of the analysis",
              example: "high_confidence"
            }
          }
        },
        analysis_traits: %Schema{
          type: [:object, :null],
          nullable: true,
          description: "Detailed trait analysis extracted from content (null if unavailable)",
          properties: %{
            virality_score: %Schema{
              type: [:number, :null],
              nullable: true,
              minimum: 0.0,
              maximum: 1.0,
              description: "Predicted viral potential based on trait analysis (0.0-1.0)",
              example: 0.75
            },
            personality_traits: %Schema{
              type: :object,
              description: "Big Five personality traits detected in content",
              properties: %{
                openness: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.8},
                conscientiousness: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.65},
                extraversion: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.75},
                agreeableness: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.7},
                neuroticism: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.3}
              }
            },
            communication_traits: %Schema{
              type: :object,
              description: "Communication style traits",
              properties: %{
                assertiveness: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.85},
                enthusiasm: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.9},
                warmth: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.6}
              }
            },
            cognitive_traits: %Schema{
              type: :object,
              description: "Cognitive style traits",
              properties: %{
                analytical_thinking: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.7},
                creativity: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.85},
                curiosity: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.75}
              }
            },
            social_traits: %Schema{
              type: :object,
              description: "Social interaction traits",
              properties: %{
                social_confidence: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.8},
                empathy: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.65},
                leadership: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.75}
              }
            },
            dominant_traits: %Schema{
              type: :array,
              description: "Top 3 most prominent traits in the content",
              items: %Schema{
                type: :object,
                properties: %{
                  trait: %Schema{type: :string, description: "Trait name", example: "enthusiasm"},
                  score: %Schema{type: :number, minimum: 0.0, maximum: 1.0, example: 0.9},
                  category: %Schema{
                    type: :string,
                    enum: ["personality", "communication", "cognitive", "social", "task", "other"],
                    example: "communication"
                  }
                }
              }
            },
            trait_confidence: %Schema{
              type: :number,
              minimum: 0.0,
              maximum: 1.0,
              description: "Confidence in trait analysis based on consistency (0.0-1.0)",
              example: 0.82
            }
          },
          example: %{
            virality_score: 0.75,
            personality_traits: %{
              openness: 0.8,
              conscientiousness: 0.65,
              extraversion: 0.75,
              agreeableness: 0.7,
              neuroticism: 0.3
            },
            communication_traits: %{
              assertiveness: 0.85,
              enthusiasm: 0.9,
              warmth: 0.6
            },
            cognitive_traits: %{
              analytical_thinking: 0.7,
              creativity: 0.85,
              curiosity: 0.75
            },
            social_traits: %{
              social_confidence: 0.8,
              empathy: 0.65,
              leadership: 0.75
            },
            dominant_traits: [
              %{trait: "enthusiasm", score: 0.9, category: "communication"},
              %{trait: "assertiveness", score: 0.85, category: "communication"},
              %{trait: "creativity", score: 0.85, category: "cognitive"}
            ],
            trait_confidence: 0.82
          }
        },
        platform_intelligence: %Schema{
          type: :object,
          description: "Platform-specific intelligence and optimization insights",
          required: [:platform, :optimal_platform, :decision_gates_available, :platform_gates_mode, :decision_gates, :decision_gates_summary, :cross_posting_strategy],
          properties: %{
            platform: %Schema{
              type: :string,
              description: "Analyzed platform",
              example: "x"
            },
            optimal_platform: %Schema{
              type: :string,
              description: "Best platform for this content",
              example: "linkedin"
            },
            decision_gates_available: %Schema{
              type: :boolean,
              description: "Whether decision gates analysis is available",
              example: true
            },
            platform_gates_mode: %Schema{
              type: :string,
              enum: ["decision_gates", "legacy", "real"],
              description: "Platform gates analysis mode",
              example: "real"
            },
            decision_gates: %Schema{
              type: :object,
              description: "Detailed platform decision gates analysis with x/linkedin/instagram/tiktok keys",
              properties: %{
                "x" => %Schema{
                  type: :object,
                  properties: %{
                    "score" => %Schema{type: :number, minimum: 0.0, maximum: 1.0},
                    "decision" => %Schema{type: :string, enum: ["post", "revise_content", "do_not_post"]},
                    "confidence" => %Schema{type: :number, minimum: 0.0, maximum: 1.0}
                  }
                },
                "linkedin" => %Schema{
                  type: :object,
                  properties: %{
                    "score" => %Schema{type: :number, minimum: 0.0, maximum: 1.0},
                    "decision" => %Schema{type: :string, enum: ["post", "revise_content", "do_not_post"]},
                    "confidence" => %Schema{type: :number, minimum: 0.0, maximum: 1.0}
                  }
                },
                "instagram" => %Schema{
                  type: :object,
                  properties: %{
                    "score" => %Schema{type: :number, minimum: 0.0, maximum: 1.0},
                    "decision" => %Schema{type: :string, enum: ["post", "revise_content", "do_not_post"]},
                    "confidence" => %Schema{type: :number, minimum: 0.0, maximum: 1.0}
                  }
                },
                "tiktok" => %Schema{
                  type: :object,
                  properties: %{
                    "score" => %Schema{type: :number, minimum: 0.0, maximum: 1.0},
                    "decision" => %Schema{type: :string, enum: ["post", "revise_content", "do_not_post"]},
                    "confidence" => %Schema{type: :number, minimum: 0.0, maximum: 1.0}
                  }
                }
              },
              example: %{
                "x" => %{"score" => 0.85, "decision" => "post", "confidence" => 0.9},
                "linkedin" => %{"score" => 0.92, "decision" => "post", "confidence" => 0.95},
                "instagram" => %{"score" => 0.65, "decision" => "revise_content", "confidence" => 0.7},
                "tiktok" => %{"score" => 0.45, "decision" => "do_not_post", "confidence" => 0.8}
              }
            },
            decision_gates_summary: %Schema{
              type: :object,
              description: "Summary of decision gates results",
              required: [:best_platform, :platforms_passing, :total_platforms],
              properties: %{
                best_platform: %Schema{
                  type: :string,
                  description: "Platform with highest score",
                  example: "linkedin"
                },
                platforms_passing: %Schema{
                  type: :integer,
                  minimum: 0,
                  description: "Number of platforms recommending to post",
                  example: 2
                },
                total_platforms: %Schema{
                  type: :integer,
                  minimum: 0,
                  description: "Total platforms analyzed",
                  example: 4
                }
              },
              example: %{
                "best_platform" => "linkedin",
                "platforms_passing" => 2,
                "total_platforms" => 4
              }
            },
            cross_posting_strategy: %Schema{
              type: :object,
              description: "Cross-platform posting strategy",
              required: [:primary, :secondary, :tertiary, :timing, :adaptations_needed, :reasoning],
              properties: %{
                primary: %Schema{
                  type: :string,
                  description: "Primary platform recommendation",
                  example: "linkedin"
                },
                secondary: %Schema{
                  type: [:string, :null],
                  description: "Secondary platform (optional)",
                  example: "x"
                },
                tertiary: %Schema{
                  type: [:string, :null],
                  description: "Tertiary platform (optional)",
                  example: nil
                },
                timing: %Schema{
                  type: :object,
                  description: "Timing recommendations per platform",
                  additionalProperties: true,
                  example: %{"linkedin" => "morning", "x" => "evening"}
                },
                adaptations_needed: %Schema{
                  type: :boolean,
                  description: "Whether content needs platform-specific adaptations",
                  example: true
                },
                reasoning: %Schema{
                  type: :string,
                  description: "Explanation for the cross-posting strategy",
                  example: "Professional content performs best on LinkedIn during business hours"
                }
              }
            }
          }
        },
        counterfactuals: %Schema{
          type: :array,
          description: "Counterfactual scenarios showing potential improvements",
          items: %Schema{
            type: :object,
            required: [:change, :delta, :explanation, :confidence],
            properties: %{
              change: %Schema{
                type: :string,
                description: "Suggested change to the content",
                example: "Add specific metrics and data points"
              },
              delta: %Schema{
                type: :number,
                description: "Expected improvement in score",
                example: 12.5
              },
              explanation: %Schema{
                type: :string,
                description: "Why this change would help",
                example: "Data-driven posts see 40% higher engagement on LinkedIn"
              },
              confidence: %Schema{
                type: :number,
                minimum: 0.0,
                maximum: 1.0,
                description: "Confidence in this counterfactual prediction",
                example: 0.75
              }
            }
          },
          example: [
            %{
              change: "Add specific metrics",
              delta: 12.5,
              explanation: "Data-driven posts perform better",
              confidence: 0.75
            }
          ]
        },
        explanations: %Schema{
          type: :object,
          description: "Explanatory information about the analysis",
          required: [:why, :assumptions, :limits],
          properties: %{
            why: %Schema{
              type: :array,
              items: %Schema{type: :string},
              description: "Top reasons for the analysis results",
              example: ["Strong hook", "Clear value proposition", "Trending topic"]
            },
            assumptions: %Schema{
              type: :array,
              items: %Schema{type: :string},
              description: "Key assumptions made during analysis",
              example: ["Target audience is tech professionals", "Posted during business hours"]
            },
            limits: %Schema{
              type: :array,
              items: %Schema{type: :string},
              description: "Limitations of the analysis",
              example: ["Limited historical data for new trends", "Platform algorithm changes not reflected"]
            }
          }
        },
        debug_available: %Schema{
          type: :boolean,
          description: "Whether debug information is available",
          example: false
        }
      },
      example: %{
        meta: %{
          engine_version: "1.1.0",
          request_id: "sparkline_abc123",
          deterministic: true,
          timestamp: "2025-01-01T12:00:00Z",
          processing_time_ms: 8234,
          deterministic_seed: 12345
        },
        analysis: %{
          score: 85.5,
          confidence: 0.85,
          uncertainty: 0.15,
          decision: "post",
          decision_label: "Post with confidence",
          epistemic_status: "high_confidence"
        },
        analysis_traits: %{
          virality_score: 0.75,
          personality_traits: %{
            openness: 0.8,
            conscientiousness: 0.65,
            extraversion: 0.75,
            agreeableness: 0.7,
            neuroticism: 0.3
          },
          communication_traits: %{
            assertiveness: 0.85,
            enthusiasm: 0.9,
            warmth: 0.6
          },
          cognitive_traits: %{
            analytical_thinking: 0.7,
            creativity: 0.85,
            curiosity: 0.75
          },
          social_traits: %{
            social_confidence: 0.8,
            empathy: 0.65,
            leadership: 0.75
          },
          dominant_traits: [
            %{trait: "enthusiasm", score: 0.9, category: "communication"},
            %{trait: "assertiveness", score: 0.85, category: "communication"},
            %{trait: "creativity", score: 0.85, category: "cognitive"}
          ],
          trait_confidence: 0.82
        },
        platform_intelligence: %{
          platform: "x",
          optimal_platform: "linkedin",
          decision_gates_available: true,
          platform_gates_mode: "decision_gates",
          decision_gates: %{
            "x" => %{"score" => 0.85, "decision" => "post", "confidence" => 0.9},
            "linkedin" => %{"score" => 0.92, "decision" => "post", "confidence" => 0.95},
            "instagram" => %{"score" => 0.65, "decision" => "revise_content", "confidence" => 0.7},
            "tiktok" => %{"score" => 0.45, "decision" => "do_not_post", "confidence" => 0.8}
          },
          decision_gates_summary: %{
            "best_platform" => "linkedin",
            "platforms_passing" => 2,
            "total_platforms" => 4
          },
          cross_posting_strategy: %{
            primary: "linkedin",
            secondary: "x",
            tertiary: nil,
            timing: %{"linkedin" => "morning", "x" => "evening"},
            adaptations_needed: true,
            reasoning: "Professional content performs best on LinkedIn during business hours"
          }
        },
        counterfactuals: [
          %{
            change: "Add specific metrics and data points",
            delta: 12.5,
            explanation: "Data-driven posts see 40% higher engagement on LinkedIn",
            confidence: 0.75
          }
        ],
        explanations: %{
          why: ["Strong hook", "Clear value proposition", "Trending topic"],
          assumptions: ["Target audience is tech professionals", "Posted during business hours"],
          limits: ["Limited historical data for new trends", "Platform algorithm changes not reflected"]
        },
        debug_available: false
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
