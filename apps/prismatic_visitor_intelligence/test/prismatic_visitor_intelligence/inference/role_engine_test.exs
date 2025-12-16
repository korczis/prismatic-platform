defmodule PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine, as: RoleEngine

  describe "infer_role/1" do
    test "identifies CEO/President from strategic overview behavior" do
      visitor_data = %{
        intent_features: %{
          intent_score: 0.7,
          intent_category: "investigational",
          intent_phase: "consideration"
        },
        timing_features: %{
          business_hours_classification: "working_hours",
          session_timing: %{duration_category: "extended"},
          behavioral_velocity: %{velocity_score: 0.6}
        },
        pages_visited: ["/about", "/company", "/leadership", "/vision", "/pricing"],
        company: %{size: "enterprise", industry: "technology"}
      }

      result = RoleHypothesisEngine.infer_role(visitor_data)

      assert result.primary_role.role_key in [:ceo_president, :cfo_vp_finance]
      assert result.confidence_level in ["high", "medium"]
      assert length(result.reasoning) > 0
      assert result.indicators.decision_authority in ["high", "medium"]
    end

    test "identifies CTO/VP Engineering from technical deep-dive" do
      visitor_data = %{
        intent_features: %{
          intent_score: 0.8,
          intent_category: "investigational",
          intent_phase: "decision"
        },
        timing_features: %{
          business_hours_classification: "working_hours",
          session_timing: %{duration_category: "long"},
          behavioral_velocity: %{velocity_score: 0.7}
        },
        pages_visited: [
          "/api", "/docs", "/architecture", "/security",
          "/integration", "/github", "/technical-overview"
        ],
        company: %{size: "large", industry: "software"}
      }

      result = RoleHypothesisEngine.infer_role(visitor_data)

      assert result.primary_role.role_key == :cto_vp_engineering
      assert result.confidence_level in ["high", "medium"]
      assert result.indicators.technical_depth in ["high", "very_high"]
      assert "Technical architecture focus" in result.reasoning ||
             "API/documentation review" in result.reasoning
    end

    test "identifies Software Engineer from documentation focus" do
      visitor_data = %{
        intent_features: %{
          intent_score: 0.4,
          intent_category: "informational",
          intent_phase: "research"
        },
        timing_features: %{
          business_hours_classification: "working_hours",
          session_timing: %{duration_category: "extended"},
          behavioral_velocity: %{
            velocity_score: 0.5,
            pages_per_minute: 0.3
          }
        },
        pages_visited: [
          "/api", "/docs", "/api/reference", "/code-examples",
          "/sdk", "/github", "/docs/authentication", "/docs/webhooks"
        ],
        company: %{size: "medium", industry: "technology"}
      }

      result = RoleHypothesisEngine.infer_role(visitor_data)

      assert result.primary_role.role_key == :software_engineer
      assert result.indicators.technical_depth == "very_high"
      assert result.indicators.decision_authority in ["low", "none"]
    end

    test "identifies Product Manager from feature evaluation" do
      visitor_data = %{
        intent_features: %{
          intent_score: 0.65,
          intent_category: "investigational",
          intent_phase: "consideration"
        },
        timing_features: %{
          business_hours_classification: "working_hours",
          session_timing: %{duration_category: "long"},
          behavioral_velocity: %{velocity_score: 0.6}
        },
        pages_visited: [
          "/features", "/roadmap", "/integrations",
          "/use-cases", "/comparison", "/demo"
        ],
        company: %{size: "large", industry: "saas"}
      }

      result = RoleHypothesisEngine.infer_role(visitor_data)

      assert result.primary_role.role_key in [:product_manager, :engineering_manager]
      assert result.indicators.technical_depth in ["medium", "medium_high"]
      assert "Feature comparison behavior" in result.reasoning ||
             "Use case evaluation" in result.reasoning ||
             "Deep evaluation behavior" in result.reasoning
    end

    test "identifies CFO/VP Finance from pricing focus" do
      visitor_data = %{
        intent_features: %{
          intent_score: 0.75,
          intent_category: "transactional",
          intent_phase: "decision"
        },
        timing_features: %{
          business_hours_classification: "working_hours",
          session_timing: %{duration_category: "medium"},
          behavioral_velocity: %{velocity_score: 0.7}
        },
        pages_visited: [
          "/pricing", "/plans", "/roi-calculator",
          "/enterprise", "/billing"
        ],
        company: %{size: "enterprise", industry: "finance"}
      }

      result = RoleHypothesisEngine.infer_role(visitor_data)

      assert result.primary_role.role_key == :cfo_vp_finance
      assert result.indicators.pricing_sensitivity in ["high", "very_high"]
      assert result.confidence_level in ["high", "medium"]
      assert "Pricing and ROI evaluation" in result.reasoning ||
             "High purchase intent detected" in result.reasoning
    end

    test "identifies Procurement Specialist from compliance focus" do
      visitor_data = %{
        intent_features: %{
          intent_score: 0.6,
          intent_category: "transactional",
          intent_phase: "consideration"
        },
        timing_features: %{
          business_hours_classification: "working_hours",
          session_timing: %{duration_category: "medium"},
          behavioral_velocity: %{velocity_score: 0.5}
        },
        pages_visited: [
          "/pricing", "/security", "/compliance",
          "/terms", "/sla", "/vendor-requirements"
        ],
        company: %{size: "large", industry: "healthcare"}
      }

      result = RoleHypothesisEngine.infer_role(visitor_data)

      assert result.primary_role.role_key in [:procurement_specialist, :it_security_admin]
      assert result.indicators.decision_authority == "medium"
      assert "Share vendor requirements" in result.recommendations ||
             "Provide compliance docs" in result.recommendations
    end

    test "handles unknown visitor with low confidence" do
      visitor_data = %{
        intent_features: %{
          intent_score: 0.2,
          intent_category: "unknown",
          intent_phase: "research"
        },
        timing_features: %{
          business_hours_classification: "off_hours"
        },
        pages_visited: ["/"],
        company: %{}
      }

      result = RoleHypothesisEngine.infer_role(visitor_data)

      assert result.confidence_level in ["very_low", "low"]
      assert "Gather more behavioral data" in result.recommendations
    end

    test "provides secondary role suggestions" do
      visitor_data = %{
        intent_features: %{
          intent_score: 0.7,
          intent_category: "investigational",
          intent_phase: "decision"
        },
        timing_features: %{
          business_hours_classification: "working_hours",
          session_timing: %{duration_category: "long"}
        },
        pages_visited: [
          "/features", "/api", "/pricing", "/docs", "/demo"
        ],
        company: %{size: "medium", industry: "technology"}
      }

      result = RoleHypothesisEngine.infer_role(visitor_data)

      assert length(result.secondary_roles) > 0
      assert Enum.all?(result.secondary_roles, &Map.has_key?(&1, :confidence))
      assert Enum.all?(result.secondary_roles, &(&1.confidence >= 0 and &1.confidence <= 1))
    end
  end

  describe "infer_session_role/1" do
    test "provides more accurate inference with multiple events" do
      events = [
        %{
          page_url: "/",
          timestamp: ~U[2024-01-15 10:00:00Z],
          time_on_page: 15
        },
        %{
          page_url: "/features",
          timestamp: ~U[2024-01-15 10:00:30Z],
          time_on_page: 60
        },
        %{
          page_url: "/pricing",
          timestamp: ~U[2024-01-15 10:02:00Z],
          time_on_page: 45
        },
        %{
          page_url: "/demo",
          timestamp: ~U[2024-01-15 10:03:00Z],
          time_on_page: 120
        }
      ]

      result = RoleEngine.infer_session_role(events)

      assert result.primary_role.role_key != :unknown_visitor
      assert Map.has_key?(result, :session_insights)
      assert result.session_insights.total_events == 4
    end
  end

  describe "classify_realtime/1" do
    test "provides quick role classification" do
      event = %{
        page_url: "/api/documentation",
        is_business_hours: true
      }

      result = RoleEngine.classify_realtime(event)

      assert result.likely_role == :software_engineer
      assert result.confidence > 0
      assert is_boolean(result.requires_more_data)
      assert is_boolean(result.is_decision_maker)
    end

    test "identifies decision makers" do
      event = %{
        page_url: "/pricing",
        is_business_hours: true
      }

      result = RoleEngine.classify_realtime(event)

      assert result.likely_role == :cfo_vp_finance
      assert result.is_decision_maker == true
    end

    test "handles unknown pages" do
      event = %{
        page_url: "/random-page",
        is_business_hours: false
      }

      result = RoleEngine.classify_realtime(event)

      assert result.likely_role == :unknown_visitor
      assert result.confidence < 0.5
      assert result.requires_more_data == true
    end
  end

  describe "update_inference/2" do
    test "updates role inference with new behavioral data" do
      initial_inference = %{
        primary_role: %{
          role: "Software Engineer",
          role_key: :software_engineer,
          confidence: 0.6,
          score: 0.6
        },
        secondary_roles: [],
        confidence_level: "medium",
        feature_scores: %{
          page_patterns: %{
            pages_visited: ["/docs", "/api"],
            technical_ratio: 1.0,
            business_ratio: 0.0
          }
        }
      }

      new_event = %{
        page_url: "/pricing",
        timing_features: %{
          business_hours_classification: "working_hours"
        },
        intent_features: %{
          intent_score: 0.7,
          intent_category: "transactional"
        }
      }

      result = RoleEngine.update_inference(initial_inference, new_event)

      assert Map.has_key?(result, :evolution)
      assert result.evolution.previous == "Software Engineer"
      assert Map.has_key?(result, :updated_at)
    end

    test "tracks role evolution" do
      initial_inference = %{
        primary_role: %{
          role: "Unknown Visitor",
          role_key: :unknown_visitor,
          confidence: 0.2,
          score: 0.2
        },
        secondary_roles: [],
        confidence_level: "low",
        feature_scores: %{
          page_patterns: %{pages_visited: ["/"]}
        }
      }

      new_event = %{
        page_url: "/cto-guide",
        company: %{size: "enterprise"},
        timing_features: %{
          business_hours_classification: "working_hours"
        }
      }

      result = RoleEngine.update_inference(initial_inference, new_event)

      assert result.evolution.changed == true
      assert result.evolution.improvement == true
      assert result.evolution.confidence_delta > 0
    end
  end

  describe "role identification accuracy" do
    test "correctly distinguishes between technical and business roles" do
      # Technical role data
      tech_data = %{
        intent_features: %{
          intent_score: 0.5,
          intent_category: "informational"
        },
        timing_features: %{
          business_hours_classification: "after_hours"
        },
        pages_visited: ["/api", "/docs", "/github", "/code-examples"],
        company: %{industry: "software"}
      }

      tech_result = RoleHypothesisEngine.infer_role(tech_data)

      # Business role data
      business_data = %{
        intent_features: %{
          intent_score: 0.8,
          intent_category: "transactional"
        },
        timing_features: %{
          business_hours_classification: "working_hours"
        },
        pages_visited: ["/pricing", "/roi", "/case-studies", "/contact-sales"],
        company: %{size: "enterprise"}
      }

      business_result = RoleHypothesisEngine.infer_role(business_data)

      # Technical role should have high technical depth
      assert tech_result.indicators.technical_depth in ["high", "very_high"]
      assert tech_result.indicators.pricing_sensitivity in ["low", "very_low"]

      # Business role should have low technical depth
      assert business_result.indicators.technical_depth in ["low", "very_low"]
      assert business_result.indicators.pricing_sensitivity in ["high", "very_high"]
    end

    test "confidence increases with more behavioral signals" do
      # Minimal data
      minimal_data = %{
        pages_visited: ["/features"],
        intent_features: %{intent_score: 0.3, intent_category: "unknown"},
        timing_features: %{}
      }

      minimal_result = RoleHypothesisEngine.infer_role(minimal_data)

      # Rich data
      rich_data = %{
        pages_visited: [
          "/features", "/pricing", "/demo", "/integrations",
          "/roadmap", "/api", "/case-studies", "/contact"
        ],
        intent_features: %{
          intent_score: 0.8,
          intent_category: "transactional",
          intent_phase: "decision"
        },
        timing_features: %{
          business_hours_classification: "working_hours",
          session_timing: %{duration_category: "long", is_engaged: true},
          behavioral_velocity: %{velocity_score: 0.7, is_methodical: true}
        },
        company: %{
          size: "enterprise",
          industry: "technology",
          domain: "example.com"
        }
      }

      rich_result = RoleHypothesisEngine.infer_role(rich_data)

      # Rich data should have higher confidence
      assert rich_result.primary_role.confidence > minimal_result.primary_role.confidence
      assert rich_result.confidence_level in ["high", "medium"]
      assert minimal_result.confidence_level in ["low", "very_low"]
    end
  end

  describe "recommendations" do
    test "provides role-specific actionable recommendations" do
      # C-Suite visitor
      c_suite_data = %{
        intent_features: %{
          intent_score: 0.85,
          intent_category: "transactional",
          intent_phase: "decision"
        },
        timing_features: %{
          business_hours_classification: "working_hours"
        },
        pages_visited: ["/about", "/leadership", "/vision", "/pricing", "/enterprise"],
        company: %{size: "enterprise"}
      }

      result = RoleHypothesisEngine.infer_role(c_suite_data)

      assert "Schedule executive briefing" in result.recommendations ||
             "Connect with senior leadership" in result.recommendations ||
             "Prioritize for immediate outreach" in result.recommendations
    end

    test "adapts recommendations based on confidence level" do
      # High confidence scenario
      high_conf_data = %{
        intent_features: %{intent_score: 0.9, intent_category: "transactional"},
        timing_features: %{business_hours_classification: "working_hours"},
        pages_visited: List.duplicate("/api", 10),
        company: %{size: "enterprise", industry: "technology"}
      }

      high_result = RoleHypothesisEngine.infer_role(high_conf_data)

      # Low confidence scenario
      low_conf_data = %{
        intent_features: %{intent_score: 0.2, intent_category: "unknown"},
        timing_features: %{},
        pages_visited: ["/blog"],
        company: %{}
      }

      low_result = RoleHypothesisEngine.infer_role(low_conf_data)

      # High confidence should trigger immediate action
      assert "Prioritize for immediate outreach" in high_result.recommendations ||
             "Trigger sales alert" in high_result.recommendations

      # Low confidence should suggest data gathering
      assert "Gather more behavioral data" in low_result.recommendations ||
             "Continue monitoring behavior" in low_result.recommendations
    end
  end
end