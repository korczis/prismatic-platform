defmodule PrismaticWeb.Schemas.VisitorIntelligenceSchemas do
  @moduledoc """
  OpenAPI schemas for the Visitor Intelligence API (HAWKEYE).

  Provides complete schema definitions for B2B visitor identification,
  role inference, and epistemic metadata for GDPR Article 22 compliance.
  """

  alias OpenApiSpex.Schema
  require OpenApiSpex

  # ===========================================================================
  # Common Schemas
  # ===========================================================================

  defmodule CompanySummary do
    @moduledoc """
    Company information summary.
    """

    OpenApiSpex.schema(%{
      title: "CompanySummary",
      description: "Summary of identified company information",
      type: :object,
      properties: %{
        name: %Schema{type: :string, description: "Company name"},
        domain: %Schema{type: :string, description: "Company domain"},
        industry: %Schema{type: :string, description: "Industry classification"},
        size: %Schema{type: :string, description: "Employee range (e.g., '100-500')"}
      },
      example: %{
        "name" => "Acme Corporation",
        "domain" => "acme.com",
        "industry" => "Technology",
        "size" => "100-500"
      }
    })
  end

  defmodule CompanyDetails do
    @moduledoc """
    Detailed company information.
    """

    OpenApiSpex.schema(%{
      title: "CompanyDetails",
      description: "Detailed company information from enrichment",
      type: :object,
      properties: %{
        name: %Schema{type: :string, description: "Company name"},
        domain: %Schema{type: :string, description: "Company domain"},
        industry: %Schema{type: :string, description: "Industry classification"},
        description: %Schema{type: :string, description: "Company description"},
        employee_range: %Schema{type: :string, description: "Employee count range"},
        annual_revenue: %Schema{type: :string, description: "Revenue range"},
        technologies: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Technologies used"
        },
        social_profiles: %Schema{
          type: :object,
          additionalProperties: %Schema{type: :string},
          description: "Social media profile URLs"
        }
      }
    })
  end

  defmodule Location do
    @moduledoc """
    Geographic location information.
    """

    OpenApiSpex.schema(%{
      title: "VisitorLocation",
      description: "Visitor's geographic location",
      type: :object,
      properties: %{
        city: %Schema{type: :string, description: "City name"},
        region: %Schema{type: :string, description: "Region/state"},
        country_code: %Schema{type: :string, description: "ISO country code"},
        timezone: %Schema{type: :string, description: "Timezone identifier"},
        latitude: %Schema{type: :number, format: :float},
        longitude: %Schema{type: :number, format: :float}
      },
      example: %{
        "city" => "Prague",
        "region" => "Prague",
        "country_code" => "CZ",
        "timezone" => "Europe/Prague"
      }
    })
  end

  defmodule RoleInference do
    @moduledoc """
    Inferred role and decision-making characteristics.
    """

    OpenApiSpex.schema(%{
      title: "RoleInference",
      description: "Probabilistic inference of visitor's role and characteristics",
      type: :object,
      properties: %{
        status: %Schema{
          type: :string,
          enum: ["inferred", "abstained"],
          description: "Inference status"
        },
        primary_role: %Schema{type: :string, description: "Inferred primary role"},
        decision_authority: %Schema{
          type: :string,
          enum: ["low", "medium", "high"],
          description: "Inferred decision-making authority"
        },
        technical_depth: %Schema{
          type: :string,
          enum: ["non-technical", "technical", "expert"],
          description: "Technical expertise level"
        },
        buying_stage: %Schema{
          type: :string,
          enum: ["awareness", "consideration", "evaluation", "decision"],
          description: "Buying journey stage"
        },
        engagement_level: %Schema{
          type: :string,
          enum: ["passive", "active", "highly_engaged"],
          description: "Engagement intensity"
        },
        confidence: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Inference confidence score"
        },
        abstention_reason: %Schema{
          type: :string,
          description: "Reason for abstention (if status is 'abstained')"
        },
        reasoning: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Reasoning behind inference"
        },
        behavioral_signals: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Behavioral signals used for inference"
        },
        content_preferences: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Content preferences observed"
        }
      },
      required: [:status, :confidence]
    })
  end

  defmodule SafeCandidate do
    @moduledoc """
    PII-protected candidate information.
    """

    OpenApiSpex.schema(%{
      title: "SafeCandidate",
      description: "Candidate information with PII protection applied",
      type: :object,
      properties: %{
        email: %Schema{type: :string, description: "Email (may be redacted)"},
        name: %Schema{type: :string, description: "Name (may be redacted)"},
        title: %Schema{type: :string, description: "Job title"},
        linkedin_url: %Schema{type: :string, description: "LinkedIn URL"},
        confidence: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Candidate match confidence"
        },
        redacted: %Schema{
          type: :boolean,
          description: "Whether PII has been redacted"
        },
        redaction_reason: %Schema{
          type: :string,
          description: "Reason for redaction"
        }
      },
      example: %{
        "email" => "j***@acme.com",
        "name" => "J*** D***",
        "title" => "VP of Engineering",
        "confidence" => 0.72,
        "redacted" => true,
        "redaction_reason" => "Confidence below threshold"
      }
    })
  end

  defmodule EpistemicMetadata do
    @moduledoc """
    Epistemic metadata for GDPR Article 22 compliance.
    """

    OpenApiSpex.schema(%{
      title: "EpistemicMetadata",
      description: "Epistemic metadata providing transparency for probabilistic inferences",
      type: :object,
      properties: %{
        status: %Schema{
          type: :string,
          enum: ["inferred", "abstained", "low_confidence", "no_inference", "list_view"],
          description: "Overall epistemic status"
        },
        confidence: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Overall confidence score"
        },
        signal_strength: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Strength of available signals"
        },
        reasoning: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Reasoning chain for inference"
        },
        pii_protection: %Schema{
          type: :object,
          properties: %{
            applied: %Schema{type: :boolean, description: "Whether PII protection was applied"},
            threshold: %Schema{type: :number, description: "Confidence threshold for PII display"},
            method: %Schema{type: :string, description: "Protection method used"}
          }
        },
        disclaimer: %Schema{
          type: :string,
          description: "Legal disclaimer about probabilistic nature of data"
        },
        timestamp: %Schema{
          type: :string,
          format: :"date-time",
          description: "Timestamp of epistemic assessment"
        }
      },
      required: [:status, :confidence, :disclaimer, :timestamp],
      example: %{
        "status" => "inferred",
        "confidence" => 0.85,
        "signal_strength" => 0.8,
        "reasoning" => ["Role signals: page patterns, time on pricing"],
        "pii_protection" => %{
          "applied" => true,
          "threshold" => 0.70,
          "method" => "SafeCandidate"
        },
        "disclaimer" =>
          "PROBABILISTIC INFERENCE - Not verified identity. Data subject to GDPR Article 22.",
        "timestamp" => "2025-12-26T10:30:00Z"
      }
    })
  end

  # ===========================================================================
  # Response Schemas
  # ===========================================================================

  defmodule VisitorSummary do
    @moduledoc """
    Summary of a visitor for list views.
    """

    OpenApiSpex.schema(%{
      title: "VisitorSummary",
      description: "Summary view of a visitor",
      type: :object,
      properties: %{
        session_id: %Schema{type: :string, description: "Unique session identifier"},
        company: CompanySummary,
        location: Location,
        first_seen_at: %Schema{type: :string, format: :"date-time"},
        last_activity_at: %Schema{type: :string, format: :"date-time"},
        page_views: %Schema{type: :integer, minimum: 0},
        engagement_score: %Schema{type: :number, format: :float, minimum: 0, maximum: 1},
        intent_classification: %Schema{
          type: :string,
          enum: ["low_intent", "medium_intent", "high_intent", "very_high_intent"]
        },
        role: %Schema{type: :string, description: "Inferred role (may be 'Unknown')"},
        _confidence: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Overall confidence score"
        }
      },
      required: [:session_id, :page_views, :engagement_score, :_confidence]
    })
  end

  defmodule VisitorsListResponse do
    @moduledoc """
    Response for listing visitors.
    """

    OpenApiSpex.schema(%{
      title: "VisitorsListResponse",
      description: "Paginated list of visitors",
      type: :object,
      properties: %{
        visitors: %Schema{
          type: :array,
          items: VisitorSummary,
          description: "List of visitor summaries"
        },
        pagination: %Schema{
          type: :object,
          properties: %{
            limit: %Schema{type: :integer},
            offset: %Schema{type: :integer},
            total: %Schema{type: :integer}
          },
          required: [:limit, :offset, :total]
        },
        _epistemic: EpistemicMetadata
      },
      required: [:visitors, :pagination, :_epistemic]
    })
  end

  defmodule VisitorDetailResponse do
    @moduledoc """
    Detailed visitor profile response.
    """

    OpenApiSpex.schema(%{
      title: "VisitorDetailResponse",
      description: "Detailed visitor profile with all available data",
      type: :object,
      properties: %{
        session_id: %Schema{type: :string},
        fingerprint: %Schema{type: :string},
        company: CompanyDetails,
        location: Location,
        candidate: SafeCandidate,
        role_inference: RoleInference,
        metrics: %Schema{
          type: :object,
          properties: %{
            first_seen_at: %Schema{type: :string, format: :"date-time"},
            last_activity_at: %Schema{type: :string, format: :"date-time"},
            page_views: %Schema{type: :integer},
            total_duration_ms: %Schema{type: :integer},
            engagement_score: %Schema{type: :number, format: :float},
            intent_score: %Schema{type: :number, format: :float},
            intent_classification: %Schema{type: :string}
          }
        },
        traffic_source: %Schema{
          type: :object,
          properties: %{
            referrer_domain: %Schema{type: :string},
            traffic_source: %Schema{type: :string},
            utm_source: %Schema{type: :string},
            utm_medium: %Schema{type: :string},
            utm_campaign: %Schema{type: :string}
          }
        },
        device: %Schema{
          type: :object,
          properties: %{
            device_type: %Schema{type: :string},
            os: %Schema{type: :string},
            browser: %Schema{type: :string},
            screen_resolution: %Schema{type: :string}
          }
        },
        enrichment: %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string},
            people_data: %Schema{type: :string, enum: ["available", "not_available"]}
          }
        },
        _epistemic: EpistemicMetadata
      },
      required: [:session_id, :metrics, :_epistemic]
    })
  end

  # ===========================================================================
  # Request Schemas
  # ===========================================================================

  defmodule BeaconEvent do
    @moduledoc """
    Beacon event data from the tracker.
    """

    OpenApiSpex.schema(%{
      title: "BeaconEvent",
      description: "Event data sent from the JavaScript tracker",
      type: :object,
      properties: %{
        event_type: %Schema{
          type: :string,
          enum: ["pageview", "click", "scroll", "form", "custom"],
          description: "Type of event"
        },
        url: %Schema{type: :string, description: "Current page URL"},
        referrer: %Schema{type: :string, description: "Referrer URL"},
        timestamp: %Schema{type: :integer, description: "Unix timestamp in milliseconds"},
        session_id: %Schema{type: :string, description: "Session identifier"},
        visitor_id: %Schema{type: :string, description: "Persistent visitor identifier"},
        fingerprint: %Schema{type: :string, description: "Browser fingerprint"},
        metadata: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Additional event metadata"
        }
      },
      required: [:event_type, :url, :timestamp]
    })
  end

  defmodule FingerprintRequest do
    @moduledoc """
    Fingerprint storage request.
    """

    OpenApiSpex.schema(%{
      title: "FingerprintRequest",
      description: "Request to store browser fingerprint data",
      type: :object,
      properties: %{
        visitor_id: %Schema{type: :string, description: "Visitor identifier"},
        fingerprint: %Schema{type: :string, description: "Browser fingerprint hash"},
        components: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Fingerprint components"
        }
      },
      required: [:visitor_id, :fingerprint]
    })
  end

  # ===========================================================================
  # Error Schemas
  # ===========================================================================

  defmodule VisitorError do
    @moduledoc """
    Error response for visitor intelligence endpoints.
    """

    OpenApiSpex.schema(%{
      title: "VisitorError",
      description: "Error response from visitor intelligence endpoints",
      type: :object,
      properties: %{
        error: %Schema{type: :string, description: "Error message"},
        code: %Schema{type: :string, description: "Error code"}
      },
      required: [:error],
      example: %{
        "error" => "Visitor session not found"
      }
    })
  end
end
