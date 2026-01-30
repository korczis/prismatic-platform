defmodule SparklineWeb.Schemas.AnalysisApi do
  @moduledoc """
  OpenAPI schemas for Analysis API v1

  Defines comprehensive request/response schemas for the Analysis API endpoints.
  Includes full PlatformIntelligence support with decision gates.

  ## Key Features
  - Complete analysis lifecycle (create, retrieve, list, delete, retry)
  - Vision analysis support (image_url + caption)
  - Platform intelligence with decision gates
  - Epistemic analysis and split confidence
  - Rich validation and examples
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  # ============================================================================
  # REQUEST SCHEMAS
  # ============================================================================

  defmodule AnalysisCreateRequest do
    @moduledoc """
    Request schema for creating a new analysis.

    Supports text, image, or combined analysis with platform-specific optimization.
    """

    OpenApiSpex.schema(%{
      title: "AnalysisCreateRequest",
      description: "Request to create a new content analysis",
      type: :object,
      # Using simple required fields instead of oneOf to avoid schema resolution issues
      required: [],
      properties: %{
        content: %Schema{
          type: :string,
          description: "Text content to analyze",
          minLength: 1,
          maxLength: 10_000,
          example:
            "🚀 Just launched our new AI platform! This changes everything for content creators."
        },
        image_url: %Schema{
          type: :string,
          format: :uri,
          description: "URL of image to analyze (vision analysis)",
          example:
            "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"
        },
        platform: %Schema{
          type: :string,
          enum: ["x", "linkedin", "instagram", "tiktok", "facebook"],
          description:
            "Target social media platform. Note: 'threads' is accepted for backward compatibility",
          default: "x",
          example: "x"
        },
        caption: %Schema{
          type: :string,
          description: "Optional caption for image analysis context",
          maxLength: 1000,
          example: "Our team celebrating the launch!"
        },
        metadata: %Schema{
          type: :object,
          description: "Additional metadata for analysis",
          additionalProperties: true,
          example: %{
            campaign_id: "launch-2025",
            tags: ["product-launch", "ai", "saas"]
          }
        },
        title: %Schema{
          type: :string,
          description: "Optional title for the analysis",
          maxLength: 200,
          example: "Q1 2025 Product Launch Analysis"
        },
        external_id: %Schema{
          type: :string,
          description: "External reference ID for integration",
          maxLength: 100,
          example: "ext-analysis-12345"
        }
      },
      example: %{
        content: "🚀 Introducing our revolutionary AI-powered content optimization platform!",
        image_url:
          "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg",
        platform: "linkedin",
        title: "Product Launch Post Analysis",
        metadata: %{
          campaign: "Q1-2025-Launch"
        }
      }
    })
  end

  # ============================================================================
  # RESPONSE SCHEMAS - CORE COMPONENTS
  # ============================================================================

  defmodule PlatformIntelligence do
    @moduledoc """
    Platform intelligence with decision gates information.
    CRITICAL: Must match render_platform_intelligence/1 implementation.
    """

    OpenApiSpex.schema(%{
      title: "PlatformIntelligence",
      description: "Platform-specific intelligence and decision gates",
      type: :object,
      required: [:platform, :optimal_platform, :decision_gates_available, :platform_gates_mode],
      properties: %{
        platform: %Schema{
          type: :string,
          description: "Current platform being analyzed",
          example: "x"
        },
        optimal_platform: %Schema{
          type: :string,
          description: "Recommended optimal platform based on analysis",
          example: "linkedin"
        },
        decision_gates_available: %Schema{
          type: :boolean,
          description: "Whether decision gates data is available",
          example: true
        },
        platform_gates_mode: %Schema{
          type: :string,
          enum: ["decision_gates", "legacy"],
          description: "Platform gates analysis mode",
          example: "decision_gates"
        },
        decision_gates_summary: %Schema{
          anyOf: [
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/DecisionGatesSummary"},
            %Schema{type: :null}
          ],
          description: "Summary of decision gates analysis"
        },
        decision_gates: %Schema{
          type: :object,
          description: "Platform-specific decision gates (non-empty when available)",
          additionalProperties: %Schema{
            type: :object,
            properties: %{
              probability: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
              score: %Schema{type: :number},
              gate_type: %Schema{type: :string},
              passed: %Schema{type: :boolean},
              reasons: %Schema{type: :array, items: %Schema{type: :string}}
            }
          },
          example: %{
            "x" => %{
              "probability" => 0.85,
              "score" => 8.5,
              "gate_type" => "engagement",
              "passed" => true,
              "reasons" => ["Strong hook", "Trending topic"]
            },
            "linkedin" => %{
              "probability" => 0.72,
              "score" => 7.2,
              "gate_type" => "professional",
              "passed" => true,
              "reasons" => ["Professional tone", "Industry relevance"]
            }
          }
        }
      }
    })
  end

  defmodule DecisionGatesSummary do
    @moduledoc """
    Summary of decision gates analysis results.
    """

    OpenApiSpex.schema(%{
      title: "DecisionGatesSummary",
      description: "Summary of platform decision gates",
      type: :object,
      required: [:best_platform, :best_platform_probability, :viral_potential_detected],
      properties: %{
        best_platform: %Schema{
          type: :string,
          description: "Platform with highest success probability",
          example: "x"
        },
        best_platform_probability: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Probability score for best platform",
          example: 0.85
        },
        viral_potential_detected: %Schema{
          type: :boolean,
          description: "Whether viral potential was detected",
          example: true
        }
      }
    })
  end

  defmodule EpistemicAnalysis do
    @moduledoc """
    Epistemic confidence analysis results.
    """

    OpenApiSpex.schema(%{
      title: "EpistemicAnalysis",
      description: "Epistemic confidence and uncertainty analysis",
      type: :object,
      properties: %{
        confidence: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Overall epistemic confidence",
          example: 0.82
        },
        uncertainty: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Uncertainty level",
          example: 0.18
        },
        signal_strength: %Schema{
          type: :string,
          description: "Signal strength classification",
          example: "strong"
        },
        evidence_count: %Schema{
          type: :integer,
          description: "Number of evidence points",
          example: 12
        },
        recommendation: %Schema{
          type: :string,
          description: "Epistemic recommendation",
          example: "Post with confidence - strong signals detected"
        }
      }
    })
  end

  defmodule EpistemicSplit do
    @moduledoc """
    Split confidence analysis between content and model.
    """

    OpenApiSpex.schema(%{
      title: "EpistemicSplit",
      description: "Split confidence between content and model",
      type: :object,
      properties: %{
        content_confidence: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Content-based confidence",
          example: 0.88
        },
        model_confidence: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Model-based confidence",
          example: 0.76
        },
        total_confidence: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Combined total confidence",
          example: 0.82
        },
        epistemic_warnings: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Epistemic warning messages",
          example: ["Model uncertainty above threshold", "Limited evidence base"]
        },
        confidence_factors: %Schema{
          type: :object,
          properties: %{
            content: %Schema{type: :object, additionalProperties: true},
            model: %Schema{type: :object, additionalProperties: true}
          },
          description: "Detailed confidence factors"
        },
        recommendations: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Confidence-based recommendations",
          example: ["Add more specific data points", "Consider A/B testing"]
        }
      }
    })
  end

  defmodule AnalysisTraits do
    @moduledoc """
    Detailed personality and behavioral traits extracted from content.
    Provides granular trait scores across multiple categories for understanding
    content psychology and predicting engagement patterns.
    """

    OpenApiSpex.schema(%{
      title: "AnalysisTraits",
      description: "Personality and behavioral traits analysis",
      type: :object,
      properties: %{
        virality_score: %Schema{
          type: [:number, :null],
          nullable: true,
          minimum: 0.0,
          maximum: 1.0,
          description: "Predicted viral potential based on trait analysis",
          example: 0.75
        },
        personality_traits: %Schema{
          type: :object,
          description: "Big Five personality traits",
          properties: %{
            openness: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            conscientiousness: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            extraversion: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            agreeableness: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            neuroticism: %Schema{type: :number, minimum: 0.0, maximum: 1.0}
          }
        },
        communication_traits: %Schema{
          type: :object,
          description: "Communication style indicators",
          properties: %{
            assertiveness: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            enthusiasm: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            warmth: %Schema{type: :number, minimum: 0.0, maximum: 1.0}
          }
        },
        cognitive_traits: %Schema{
          type: :object,
          description: "Cognitive processing style",
          properties: %{
            analytical_thinking: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            creativity: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            curiosity: %Schema{type: :number, minimum: 0.0, maximum: 1.0}
          }
        },
        social_traits: %Schema{
          type: :object,
          description: "Social interaction patterns",
          properties: %{
            social_confidence: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            empathy: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            leadership: %Schema{type: :number, minimum: 0.0, maximum: 1.0}
          }
        },
        dominant_traits: %Schema{
          type: :array,
          description: "Top 3 most prominent traits",
          items: %Schema{
            type: :object,
            properties: %{
              trait: %Schema{type: :string, description: "Trait name"},
              score: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
              category: %Schema{
                type: :string,
                enum: ["personality", "communication", "cognitive", "social", "task", "other"]
              }
            }
          }
        },
        trait_confidence: %Schema{
          type: [:number, :null],
          nullable: true,
          minimum: 0.0,
          maximum: 1.0,
          description: "Confidence in trait analysis based on consistency",
          example: 0.82
        }
      }
    })
  end

  defmodule TraitAnalysis do
    @moduledoc """
    Trait-based virality analysis results.
    """

    OpenApiSpex.schema(%{
      title: "TraitAnalysis",
      description: "Psychological trait-based virality analysis with canonical scores",
      type: :object,
      properties: %{
        viral_potential: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Overall viral potential score",
          example: 0.72
        },
        subscores: %Schema{
          type: :object,
          properties: %{
            emotional_contagion: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            social_amplification: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            content_shareability: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
            engagement_triggers: %Schema{type: :number, minimum: 0.0, maximum: 1.0}
          },
          description: "Domain-specific virality subscores"
        },
        reach_score: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Canonical reach score (proxy for social amplification)",
          example: 0.78
        },
        share_score: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Canonical share score (content shareability)",
          example: 0.85
        },
        comment_score: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Canonical comment score (emotional engagement potential)",
          example: 0.66
        },
        risk_score: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description:
            "Canonical risk score (inverse engagement - high engagement = low numeric score)",
          example: 0.35
        },
        semantics: %Schema{
          type: :object,
          properties: %{
            reach_score: %Schema{type: :string},
            share_score: %Schema{type: :string},
            comment_score: %Schema{type: :string},
            risk_score: %Schema{type: :string}
          },
          description: "Semantic documentation explaining what each canonical key represents",
          example: %{
            reach_score:
              "Proxy for social amplification capability - measures influence potential, not guaranteed audience reach",
            risk_score:
              "Inverse engagement score - may not reflect actual content risk, controversy, or brand safety"
          }
        },
        version: %Schema{
          type: :string,
          description: "Scoring contract version identifier",
          example: "virality_v1"
        },
        limitations: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Documented scoring constraints and limitations",
          example: [
            "Canonical scores are semantic approximations mapped from domain-specific subscores",
            "Risk score uses inverted engagement logic (high engagement = low numeric score)"
          ]
        },
        confidence: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Confidence in trait analysis results",
          example: 0.82
        },
        active_modalities: %Schema{
          type: :integer,
          minimum: 0,
          description: "Number of active psychological modalities detected",
          example: 12
        },
        dominant_category: %Schema{
          type: :string,
          description: "Dominant virality category",
          example: "emotional_contagion"
        }
      }
    })
  end

  defmodule VisionAnalysis do
    @moduledoc """
    Vision analysis results for image content.
    """

    OpenApiSpex.schema(%{
      title: "VisionAnalysis",
      description: "Vision analysis results",
      type: :object,
      properties: %{
        confidence: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Vision analysis confidence",
          example: 0.92
        },
        cost: %Schema{
          type: :number,
          description: "Vision API cost in credits",
          example: 0.015
        },
        warnings: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Vision analysis warnings",
          example: ["Low image resolution detected"]
        },
        perception: %Schema{
          type: :object,
          properties: %{
            visible_text: %Schema{type: :string},
            visual_elements: %Schema{type: :array, items: %Schema{type: :string}},
            persuasion_cues: %Schema{type: :array, items: %Schema{type: :string}},
            image_type: %Schema{type: :string},
            confidence: %Schema{type: :number}
          }
        },
        truth_laundering: %Schema{
          oneOf: [
            %Schema{
              type: :object,
              properties: %{
                detected: %Schema{type: :boolean},
                score: %Schema{type: :number},
                evidence_quality: %Schema{type: :string},
                specific_issues: %Schema{type: :array, items: %Schema{type: :string}}
              }
            },
            %Schema{type: :null}
          ]
        },
        epistemic_assessment: %Schema{
          type: :object,
          properties: %{
            confidence: %Schema{type: :number},
            warnings: %Schema{type: :array, items: %Schema{type: :string}},
            coherence: %Schema{type: :object, additionalProperties: true}
          }
        },
        metadata: %Schema{
          type: :object,
          additionalProperties: true
        }
      }
    })
  end

  defmodule AnalysisResult do
    @moduledoc """
    Complete analysis result data.
    """

    OpenApiSpex.schema(%{
      title: "AnalysisResult",
      description: "Complete analysis results",
      type: :object,
      required: [:platform_intelligence, :confidence_score],
      properties: %{
        summary: %Schema{
          type: :string,
          description: "Executive summary of analysis",
          example: "High engagement potential detected with strong viral indicators"
        },
        confidence_score: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Overall confidence score",
          example: 0.85
        },
        viral_potential: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Viral potential score",
          example: 0.72
        },
        mode: %Schema{
          type: :string,
          description: "Analysis mode used",
          example: "core"
        },
        top_signals: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              type: %Schema{type: :string},
              confidence: %Schema{type: :number},
              description: %Schema{type: :string}
            }
          },
          description: "Top engagement signals detected"
        },
        recommendations: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Platform-specific recommendations",
          example: %{
            timing: "Post during peak hours (7-9 AM EST)",
            hashtags: ["#AI", "#Innovation", "#TechTrends"]
          }
        },
        epistemic: %Schema{
          anyOf: [
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/EpistemicAnalysis"},
            %Schema{type: :null}
          ],
          description: "Epistemic confidence analysis"
        },
        epistemic_split: %Schema{
          anyOf: [
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/EpistemicSplit"},
            %Schema{type: :null}
          ],
          description: "Split confidence analysis"
        },
        platform_optimization: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Platform optimization recommendations"
        },
        categories: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Content categories",
          example: ["technology", "product-launch", "saas"]
        },
        entities: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Named entities detected",
          example: ["AI", "content optimization", "machine learning"]
        },
        keywords: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Key terms extracted",
          example: ["launch", "platform", "revolutionary", "engagement"]
        },
        language: %Schema{
          type: :string,
          description: "Detected language",
          example: "en"
        },
        emoji_signal: %Schema{
          oneOf: [
            %Schema{
              type: :object,
              properties: %{
                detected: %Schema{type: :boolean},
                count: %Schema{type: :integer},
                density: %Schema{type: :number},
                emojis: %Schema{type: :array, items: %Schema{type: :string}},
                effect_summary: %Schema{type: :string},
                platform_impact: %Schema{type: :object, additionalProperties: true}
              }
            },
            %Schema{type: :null}
          ],
          description: "Emoji usage analysis"
        },
        decision_brief: %Schema{
          oneOf: [
            %Schema{
              type: :object,
              properties: %{
                confidence: %Schema{type: :number},
                verdict: %Schema{type: :string},
                platform: %Schema{type: :string},
                strengths: %Schema{type: :array, items: %Schema{type: :string}},
                limitations: %Schema{type: :array, items: %Schema{type: :string}},
                improvements: %Schema{type: :array, items: %Schema{type: :string}},
                viral_odds: %Schema{type: :string},
                emoji_note: %Schema{type: :string}
              }
            },
            %Schema{type: :null}
          ],
          description: "Executive decision brief"
        },
        platform_intelligence: %OpenApiSpex.Reference{
          "$ref": "#/components/schemas/PlatformIntelligence"
        },
        vision_analysis: %Schema{
          anyOf: [
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/VisionAnalysis"},
            %Schema{type: :null}
          ],
          description: "Vision analysis results (when image provided)"
        },
        trait_analysis: %Schema{
          anyOf: [
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/TraitAnalysis"},
            %Schema{type: :null}
          ],
          description:
            "Psychological trait-based virality analysis (when PrismaticModalities available)"
        },
        analysis_traits: %Schema{
          anyOf: [
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisTraits"},
            %Schema{type: :null}
          ],
          description: "Detailed personality and behavioral traits extracted from content"
        }
      }
    })
  end

  # ============================================================================
  # RESPONSE SCHEMAS - API RESPONSES
  # ============================================================================

  defmodule AnalysisCreateResponse do
    @moduledoc """
    Minimal response for POST /api/v1/analyze endpoint.
    Returns only essential fields with permalink for async retrieval.
    """

    OpenApiSpex.schema(%{
      title: "AnalysisCreateResponse",
      description: "Minimal analysis creation response with permalink",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:id, :status, :permalink],
          properties: %{
            id: %Schema{
              type: :string,
              format: :uuid,
              description: "Analysis unique identifier (UUID)",
              example: "550e8400-e29b-41d4-a716-446655440000"
            },
            status: %Schema{
              type: :string,
              enum: ["pending", "processing"],
              description: "Initial analysis status (always 'pending' on creation)",
              example: "pending"
            },
            permalink: %Schema{
              type: :string,
              description: "API endpoint to retrieve full analysis results",
              example: "/api/v1/analyses/550e8400-e29b-41d4-a716-446655440000"
            }
          }
        }
      },
      example: %{
        data: %{
          id: "550e8400-e29b-41d4-a716-446655440000",
          status: "pending",
          permalink: "/api/v1/analyses/550e8400-e29b-41d4-a716-446655440000"
        }
      }
    })
  end

  defmodule AnalysisResponse do
    @moduledoc """
    Full analysis response for GET /api/v1/analyses/:id endpoint.
    """

    OpenApiSpex.schema(%{
      title: "AnalysisResponse",
      description: "Analysis response with complete data",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:id, :status, :input, :created_at],
          properties: %{
            id: %Schema{
              type: :string,
              format: :uuid,
              description: "Analysis unique identifier",
              example: "550e8400-e29b-41d4-a716-446655440000"
            },
            permalink: %Schema{
              type: :string,
              description: "Canonical API endpoint for this analysis",
              example: "/api/v1/analyses/550e8400-e29b-41d4-a716-446655440000"
            },
            external_id: %Schema{
              type: :string,
              description: "External reference ID",
              example: "ext-12345"
            },
            title: %Schema{
              type: :string,
              description: "Analysis title",
              example: "Q1 Product Launch Analysis"
            },
            description: %Schema{
              type: :string,
              description: "Analysis description"
            },
            status: %Schema{
              type: :string,
              enum: ["pending", "processing", "completed", "failed", "cancelled"],
              description: "Current analysis status",
              example: "completed"
            },
            mode: %Schema{
              type: :string,
              description: "Analysis mode (always 'core' for API)",
              example: "core"
            },
            platform: %Schema{
              type: :string,
              description: "Target platform",
              example: "linkedin"
            },
            input: %Schema{
              type: :object,
              properties: %{
                type: %Schema{
                  type: :string,
                  enum: ["text", "image", "combined", "url"],
                  description: "Input type"
                },
                content: %Schema{type: :string, description: "Truncated input content"},
                metadata: %Schema{type: :object, additionalProperties: true},
                character_count: %Schema{type: :integer},
                word_count: %Schema{type: :integer}
              }
            },
            result: %Schema{
              anyOf: [
                %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisResult"},
                %Schema{type: :null}
              ],
              description: "Analysis results (when completed)"
            },
            processing: %Schema{
              type: :object,
              properties: %{
                started_at: %Schema{type: :string, format: :datetime},
                completed_at: %Schema{type: :string, format: :datetime},
                failed_at: %Schema{type: :string, format: :datetime},
                processing_time_ms: %Schema{type: :number},
                retry_count: %Schema{type: :integer}
              }
            },
            error: %Schema{
              oneOf: [
                %Schema{
                  type: :object,
                  properties: %{
                    message: %Schema{type: :string},
                    details: %Schema{type: :object, additionalProperties: true}
                  }
                },
                %Schema{type: :null}
              ],
              description: "Error information (when failed)"
            },
            metadata: %Schema{
              type: :object,
              additionalProperties: true,
              description: "Additional metadata"
            },
            tags: %Schema{
              type: :array,
              items: %Schema{type: :string},
              description: "Associated tags"
            },
            created_at: %Schema{
              type: :string,
              format: :datetime,
              description: "Creation timestamp",
              example: "2025-01-01T12:00:00Z"
            },
            updated_at: %Schema{
              type: :string,
              format: :datetime,
              description: "Last update timestamp",
              example: "2025-01-01T12:01:00Z"
            }
          }
        }
      }
    })
  end

  defmodule AnalysisListResponse do
    @moduledoc """
    Paginated list of analyses.
    """

    OpenApiSpex.schema(%{
      title: "AnalysisListResponse",
      description: "Paginated list of analyses",
      type: :object,
      required: [:data, :metadata],
      properties: %{
        data: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            description: "Analysis data (same structure as AnalysisResponse.data)"
          },
          description: "List of analyses"
        },
        metadata: %Schema{
          type: :object,
          required: [:page, :per_page, :total_pages, :total_entries],
          properties: %{
            page: %Schema{type: :integer, minimum: 1, example: 1},
            per_page: %Schema{type: :integer, minimum: 1, maximum: 100, example: 20},
            total_pages: %Schema{type: :integer, minimum: 0, example: 5},
            total_entries: %Schema{type: :integer, minimum: 0, example: 95}
          },
          description: "Pagination metadata"
        }
      }
    })
  end

  defmodule AnalysisStatsResponse do
    @moduledoc """
    Analysis statistics response.
    """

    OpenApiSpex.schema(%{
      title: "AnalysisStatsResponse",
      description: "Workspace analysis statistics",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [
            :total_analyses,
            :completed,
            :failed,
            :processing,
            :average_processing_time_ms
          ],
          properties: %{
            total_analyses: %Schema{
              type: :integer,
              minimum: 0,
              description: "Total number of analyses",
              example: 1234
            },
            completed: %Schema{
              type: :integer,
              minimum: 0,
              description: "Number of completed analyses",
              example: 1100
            },
            failed: %Schema{
              type: :integer,
              minimum: 0,
              description: "Number of failed analyses",
              example: 34
            },
            processing: %Schema{
              type: :integer,
              minimum: 0,
              description: "Currently processing analyses",
              example: 5
            },
            average_processing_time_ms: %Schema{
              type: :number,
              minimum: 0,
              description: "Average processing time in milliseconds",
              example: 8234.5
            }
          }
        }
      }
    })
  end

  defmodule DeleteResponse do
    @moduledoc """
    Response for successful deletion.
    """

    OpenApiSpex.schema(%{
      title: "DeleteResponse",
      description: "Successful deletion response",
      type: :object,
      properties: %{
        message: %Schema{
          type: :string,
          description: "Deletion confirmation message",
          example: "Analysis successfully deleted"
        }
      }
    })
  end

  defmodule AnalysisErrorResponse do
    @moduledoc """
    Error response schema for Analysis API endpoints.
    """

    OpenApiSpex.schema(%{
      title: "AnalysisErrorResponse",
      description: "Error response for failed analysis requests",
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
              example: "Invalid analysis request"
            },
            code: %Schema{
              type: :string,
              description: "Error code",
              example: "INVALID_REQUEST"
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

  defmodule ErrorResponse do
    @moduledoc """
    Generic error response schema.
    """

    OpenApiSpex.schema(%{
      title: "ErrorResponse",
      description: "Error response for failed requests",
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
              example: "Analysis not found"
            },
            code: %Schema{
              type: :string,
              description: "Error code",
              example: "NOT_FOUND"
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

  # ============================================================================
  # QUERY PARAMETERS
  # ============================================================================

  defmodule ListQueryParams do
    @moduledoc """
    Query parameters for listing analyses.
    """

    OpenApiSpex.schema(%{
      title: "ListQueryParams",
      description: "Query parameters for pagination",
      type: :object,
      properties: %{
        page: %Schema{
          type: :integer,
          minimum: 1,
          default: 1,
          description: "Page number",
          example: 1
        },
        per_page: %Schema{
          type: :integer,
          minimum: 1,
          maximum: 100,
          default: 20,
          description: "Items per page",
          example: 20
        }
      }
    })
  end
end
