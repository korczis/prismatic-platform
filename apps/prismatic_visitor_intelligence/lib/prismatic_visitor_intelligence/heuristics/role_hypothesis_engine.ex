defmodule PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine do
  @moduledoc """
  Role Hypothesis Engine - Behavioral Pattern Matching for B2B Visitors (Issue #174).

  ⚠️ **EPISTEMIC BOUNDARIES**: This module generates ROLE HYPOTHESES from behavioral patterns.
  It CANNOT identify individuals or verify actual job roles. All outputs are heuristic guesses.

  ## What This Module Does

  Matches observable behavioral patterns (page visits, timing, session depth) against
  predefined role archetypes using fixed-weight scoring. Returns HYPOTHESES about possible
  visitor roles - NOT confirmed identifications.

  ## What This Module CANNOT Do

  - ❌ Identify specific individuals
  - ❌ Verify job titles or roles
  - ❌ Determine actual decision-making authority
  - ❌ Confirm organizational hierarchy
  - ❌ Learn or adapt patterns (no ML - fixed weights only)

  ## Methodology

  **Fixed-Weight Heuristic Matching** (NOT machine learning):
  1. Compare page visit patterns to predefined role templates
  2. Score matches using manually-set weights
  3. Return highest-scoring role hypothesis with heuristic score
  4. Scores represent pattern similarity - NOT validated accuracy

  ## Role Hypothesis Categories

  ### Executive Patterns (C-Suite)
  - **CEO/President hypothesis**: Strategic pages, leadership content
  - **CTO/VP Engineering hypothesis**: Technical architecture, engineering pages
  - **CFO/VP Finance hypothesis**: Pricing, ROI, financial content
  - **CMO/VP Marketing hypothesis**: Brand, marketing, positioning pages
  - **COO/VP Operations hypothesis**: Process, efficiency content

  ### Management Patterns
  - **Director/Manager hypothesis**: Department-level content consumption
  - **Product Manager hypothesis**: Feature, roadmap evaluation patterns
  - **Engineering Manager hypothesis**: Technical + team management pages

  ### Individual Contributor Patterns
  - **Software Engineer hypothesis**: Documentation, API, technical deep-dives
  - **Data Analyst hypothesis**: Analytics, integration content
  - **Sales Rep hypothesis**: Pricing, competitive comparison pages

  ### Specialized Patterns
  - **Procurement hypothesis**: Vendor evaluation, compliance pages
  - **IT/Security hypothesis**: Infrastructure, security content
  - **Consultant hypothesis**: Multi-client evaluation patterns

  ## Heuristic Scores (NOT Confidence)

  Scores indicate pattern match strength - NOT validated accuracy:
  - **>0.8**: Strong pattern match (multiple indicators align)
  - **0.5-0.8**: Moderate pattern match (some indicators align)
  - **<0.5**: Weak pattern match (limited/conflicting signals)

  ⚠️ **These scores are NOT calibrated probabilities**. They have not been validated
  against ground truth data. Use as rough signal only.

  ## Epistemic Status

  - **Reliability Tier**: Tier 3 (Heuristic/Unvalidated)
  - **Method**: Fixed-weight pattern matching
  - **Validation**: None (no ground truth dataset)
  - **Accuracy**: Unknown (never measured)
  - **Updates**: Static patterns (no learning)

  ## Safe Usage

  ✅ DO: Use as rough behavioral signal for internal prioritization
  ✅ DO: Combine with other data sources for context
  ✅ DO: Treat as unvalidated hypothesis requiring verification

  ❌ DON'T: Present to users as "identified role"
  ❌ DON'T: Make automated decisions based solely on this
  ❌ DON'T: Claim validated accuracy without measurement

  ## Legal Compliance

  - GDPR compliant (processes behavioral data only, no PII required)
  - No identification of individuals (heuristic pattern matching only)
  - No automated decision-making (advisory output only)
  - User consent required for tracking (handled by DecisionEngine)
  """

  require Logger
  alias PrismaticVisitorIntelligence.Features.TimingExtractor
  alias PrismaticVisitorIntelligence.Heuristics.AbstentionEngine

  # Ensure required modules are available
  @timing_extractor_available Code.ensure_loaded?(TimingExtractor)
  @abstention_engine_available Code.ensure_loaded?(AbstentionEngine)

  # Role pattern definitions with behavioral indicators
  @role_patterns %{
    # C-Suite Roles
    ceo_president: %{
      weight: 1.0,
      indicators: %{
        pages: [
          {~r/\/about/i, 0.3},
          {~r/\/company/i, 0.3},
          {~r/\/vision/i, 0.4},
          {~r/\/leadership/i, 0.4},
          {~r/\/investors/i, 0.5},
          {~r/\/board/i, 0.5},
          {~r/\/strategy/i, 0.5}
        ],
        timing: %{
          business_hours: 0.7,
          session_duration: :extended,
          pages_per_session: 5..15
        },
        intent: %{
          primary: :investigational,
          secondary: :transactional,
          min_score: 0.6
        },
        behavioral: %{
          high_level_overview: true,
          pricing_interest: :high,
          technical_depth: :low,
          decision_authority: :high
        }
      }
    },

    cto_vp_engineering: %{
      weight: 1.0,
      indicators: %{
        pages: [
          {~r/\/api/i, 0.5},
          {~r/\/docs/i, 0.5},
          {~r/\/technical/i, 0.5},
          {~r/\/architecture/i, 0.6},
          {~r/\/security/i, 0.5},
          {~r/\/integration/i, 0.5},
          {~r/\/github/i, 0.4},
          {~r/\/developers/i, 0.4}
        ],
        timing: %{
          business_hours: 0.6,
          session_duration: :long,
          pages_per_session: 10..30
        },
        intent: %{
          primary: :investigational,
          secondary: :informational,
          min_score: 0.7
        },
        behavioral: %{
          high_level_overview: false,
          pricing_interest: :medium,
          technical_depth: :high,
          decision_authority: :high
        }
      }
    },

    cfo_vp_finance: %{
      weight: 1.0,
      indicators: %{
        pages: [
          {~r/\/pricing/i, 0.6},
          {~r/\/plans/i, 0.5},
          {~r/\/roi/i, 0.6},
          {~r/\/calculator/i, 0.5},
          {~r/\/enterprise/i, 0.4},
          {~r/\/billing/i, 0.4},
          {~r/\/compliance/i, 0.4}
        ],
        timing: %{
          business_hours: 0.8,
          session_duration: :medium,
          pages_per_session: 3..10
        },
        intent: %{
          primary: :transactional,
          secondary: :investigational,
          min_score: 0.7
        },
        behavioral: %{
          high_level_overview: true,
          pricing_interest: :very_high,
          technical_depth: :low,
          decision_authority: :high
        }
      }
    },

    # Management Roles
    product_manager: %{
      weight: 0.8,
      indicators: %{
        pages: [
          {~r/\/features/i, 0.5},
          {~r/\/roadmap/i, 0.5},
          {~r/\/changelog/i, 0.4},
          {~r/\/use-cases/i, 0.4},
          {~r/\/integrations/i, 0.4},
          {~r/\/comparison/i, 0.5},
          {~r/\/demo/i, 0.4}
        ],
        timing: %{
          business_hours: 0.7,
          session_duration: :long,
          pages_per_session: 7..20
        },
        intent: %{
          primary: :investigational,
          secondary: :transactional,
          min_score: 0.6
        },
        behavioral: %{
          high_level_overview: false,
          pricing_interest: :medium,
          technical_depth: :medium,
          decision_authority: :medium
        }
      }
    },

    engineering_manager: %{
      weight: 0.8,
      indicators: %{
        pages: [
          {~r/\/docs/i, 0.4},
          {~r/\/api/i, 0.4},
          {~r/\/team/i, 0.3},
          {~r/\/support/i, 0.3},
          {~r/\/implementation/i, 0.4},
          {~r/\/training/i, 0.3},
          {~r/\/enterprise/i, 0.3}
        ],
        timing: %{
          business_hours: 0.7,
          session_duration: :medium,
          pages_per_session: 5..15
        },
        intent: %{
          primary: :investigational,
          secondary: :informational,
          min_score: 0.5
        },
        behavioral: %{
          high_level_overview: false,
          pricing_interest: :low,
          technical_depth: :medium_high,
          decision_authority: :medium
        }
      }
    },

    # Individual Contributors
    software_engineer: %{
      weight: 0.6,
      indicators: %{
        pages: [
          {~r/\/api/i, 0.6},
          {~r/\/docs/i, 0.6},
          {~r/\/github/i, 0.5},
          {~r/\/code/i, 0.5},
          {~r/\/sdk/i, 0.5},
          {~r/\/reference/i, 0.5},
          {~r/\/tutorial/i, 0.4},
          {~r/\/example/i, 0.4}
        ],
        timing: %{
          business_hours: 0.5,
          session_duration: :extended,
          pages_per_session: 10..50
        },
        intent: %{
          primary: :informational,
          secondary: :investigational,
          min_score: 0.4
        },
        behavioral: %{
          high_level_overview: false,
          pricing_interest: :very_low,
          technical_depth: :very_high,
          decision_authority: :low
        }
      }
    },

    sales_representative: %{
      weight: 0.6,
      indicators: %{
        pages: [
          {~r/\/pricing/i, 0.5},
          {~r/\/compare/i, 0.5},
          {~r/\/competitors/i, 0.5},
          {~r/\/case-study/i, 0.4},
          {~r/\/testimonials/i, 0.4},
          {~r/\/features/i, 0.4},
          {~r/\/benefits/i, 0.4}
        ],
        timing: %{
          business_hours: 0.8,
          session_duration: :short,
          pages_per_session: 3..8
        },
        intent: %{
          primary: :transactional,
          secondary: :investigational,
          min_score: 0.5
        },
        behavioral: %{
          high_level_overview: true,
          pricing_interest: :high,
          technical_depth: :very_low,
          decision_authority: :low
        }
      }
    },

    # Specialized Roles
    procurement_specialist: %{
      weight: 0.7,
      indicators: %{
        pages: [
          {~r/\/pricing/i, 0.5},
          {~r/\/security/i, 0.4},
          {~r/\/compliance/i, 0.5},
          {~r/\/terms/i, 0.4},
          {~r/\/sla/i, 0.4},
          {~r/\/vendor/i, 0.4},
          {~r/\/contract/i, 0.4}
        ],
        timing: %{
          business_hours: 0.9,
          session_duration: :medium,
          pages_per_session: 5..12
        },
        intent: %{
          primary: :transactional,
          secondary: :investigational,
          min_score: 0.6
        },
        behavioral: %{
          high_level_overview: false,
          pricing_interest: :high,
          technical_depth: :low,
          decision_authority: :medium
        }
      }
    },

    it_security_admin: %{
      weight: 0.7,
      indicators: %{
        pages: [
          {~r/\/security/i, 0.6},
          {~r/\/compliance/i, 0.5},
          {~r/\/infrastructure/i, 0.5},
          {~r/\/authentication/i, 0.5},
          {~r/\/sso/i, 0.5},
          {~r/\/audit/i, 0.4},
          {~r/\/gdpr/i, 0.4}
        ],
        timing: %{
          business_hours: 0.7,
          session_duration: :medium,
          pages_per_session: 4..12
        },
        intent: %{
          primary: :investigational,
          secondary: :support,
          min_score: 0.5
        },
        behavioral: %{
          high_level_overview: false,
          pricing_interest: :low,
          technical_depth: :medium,
          decision_authority: :low
        }
      }
    },

    consultant_analyst: %{
      weight: 0.6,
      indicators: %{
        pages: [
          {~r/\/features/i, 0.4},
          {~r/\/pricing/i, 0.4},
          {~r/\/compare/i, 0.5},
          {~r/\/case-study/i, 0.4},
          {~r/\/whitepaper/i, 0.4},
          {~r/\/research/i, 0.4},
          {~r/\/report/i, 0.4}
        ],
        timing: %{
          business_hours: 0.6,
          session_duration: :extended,
          pages_per_session: 15..40
        },
        intent: %{
          primary: :informational,
          secondary: :investigational,
          min_score: 0.4
        },
        behavioral: %{
          high_level_overview: true,
          pricing_interest: :medium,
          technical_depth: :medium,
          decision_authority: :none
        }
      }
    }
  }

  @doc """
  Infer the organizational role of a visitor based on behavioral patterns.

  Returns a probabilistic assessment with confidence scores for multiple possible roles.

  ## Examples

      iex> RoleHypothesisEngine.infer_role(%{
      ...>   intent_features: %{intent_score: 0.8, intent_category: "transactional"},
      ...>   timing_features: %{business_hours_classification: "working_hours"},
      ...>   pages_visited: ["/features", "/pricing", "/demo"],
      ...>   company: %{size: "enterprise", industry: "technology"}
      ...> })
      %{
        primary_role: %{
          role: "product_manager",
          confidence: 0.82,
          reasoning: ["High feature interest", "Demo request", "Business hours"]
        },
        secondary_roles: [
          %{role: "engineering_manager", confidence: 0.65},
          %{role: "cto_vp_engineering", confidence: 0.55}
        ],
        confidence_level: "high",
        indicators: %{
          decision_authority: "medium",
          technical_depth: "medium",
          urgency: "high"
        }
      }
  """
  @spec infer_role(map()) :: map()
  def infer_role(visitor_data) when is_map(visitor_data) do
    # Step 1: Check abstention conditions (epistemic honesty)
    abstention_decision = safe_abstention_check(visitor_data)

    case abstention_decision.state do
      :proceed ->
        # Quality sufficient - proceed with normal inference
        perform_role_inference(visitor_data, abstention_decision)

      abstention_state when abstention_state in [:unknown, :insufficient_confidence, :legal_risk_threshold] ->
        # Hard abstention - cannot make any role inference
        %{
          abstention: abstention_decision,
          primary_role: nil,
          secondary_roles: [],
          confidence_level: "abstained",
          reasoning: [abstention_decision.reason],
          indicators: %{},
          recommendations: generate_abstention_recommendations(abstention_state),
          feature_scores: %{},
          inferred_at: DateTime.utc_now()
        }

      :role_cluster_only ->
        # Partial abstention - return cluster but not specific role
        %{
          abstention: abstention_decision,
          primary_role: nil,
          secondary_roles: [],
          role_cluster: abstention_decision.role_cluster,
          candidate_roles: abstention_decision.candidate_roles,
          confidence_level: "cluster_only",
          reasoning: [abstention_decision.reason],
          indicators: %{decision_authority: "ambiguous"},
          recommendations: generate_cluster_recommendations(abstention_decision.role_cluster),
          feature_scores: %{},
          inferred_at: DateTime.utc_now()
        }
    end
  end

  # Private function to perform normal role inference
  @spec perform_role_inference(map(), map()) :: map()
  defp perform_role_inference(visitor_data, _abstention_decision) do
    # Extract features
    features = extract_role_features(visitor_data)

    # Prepare role hypotheses for entropy calculation
    role_scores = score_all_roles(features, visitor_data)
    adjusted_scores = apply_ml_adjustments(role_scores, features)

    # Add role hypotheses to visitor data for abstention engine
    role_hypotheses =
      adjusted_scores
      |> Enum.map(fn {role, score} ->
        %{role: Atom.to_string(role), confidence: score}
      end)
      |> Enum.sort_by(& &1.confidence, :desc)

    visitor_data_with_roles = Map.put(visitor_data, :role_hypotheses, role_hypotheses)

    # Recheck abstention with role scores (for entropy-based abstention)
    final_abstention = safe_abstention_check(visitor_data_with_roles)

    case final_abstention.state do
      :proceed ->
        # Determine primary and secondary roles
        {primary_role, secondary_roles} = identify_roles(adjusted_scores)

        # Generate reasoning
        reasoning = generate_reasoning(primary_role, features, visitor_data)

        # Calculate overall confidence
        confidence_level = calculate_confidence_level(primary_role.confidence)

        # Extract key indicators
        indicators = extract_role_indicators(primary_role, features)

        # Build recommendation
        recommendations = generate_role_recommendations(primary_role, confidence_level)

        %{
          abstention: final_abstention,
          primary_role: primary_role,
          secondary_roles: secondary_roles,
          confidence_level: confidence_level,
          reasoning: reasoning,
          indicators: indicators,
          recommendations: recommendations,
          feature_scores: features,
          inferred_at: DateTime.utc_now()
        }

      :role_cluster_only ->
        # Partial abstention after scoring
        %{
          abstention: final_abstention,
          primary_role: nil,
          secondary_roles: [],
          role_cluster: final_abstention.role_cluster,
          candidate_roles: final_abstention.candidate_roles,
          confidence_level: "cluster_only",
          reasoning: [final_abstention.reason],
          indicators: %{decision_authority: "ambiguous"},
          recommendations: generate_cluster_recommendations(final_abstention.role_cluster),
          feature_scores: features,
          inferred_at: DateTime.utc_now()
        }

      _other_abstention ->
        # Shouldn't happen (already checked), but handle defensively
        %{
          abstention: final_abstention,
          primary_role: nil,
          secondary_roles: [],
          confidence_level: "abstained",
          reasoning: [final_abstention.reason],
          indicators: %{},
          recommendations: ["Insufficient data quality for inference"],
          feature_scores: features,
          inferred_at: DateTime.utc_now()
        }
    end
  end

  # Generate recommendations for abstention states
  @spec generate_abstention_recommendations(atom()) :: [String.t()]
  defp generate_abstention_recommendations(abstention_state) do
    case abstention_state do
      :unknown ->
        [
          "Gather more behavioral data (requires 3+ page views)",
          "Enable enrichment providers for company identification",
          "Wait for visitor to demonstrate clear intent signals"
        ]

      :insufficient_confidence ->
        [
          "Data quality below reliability threshold",
          "Monitor for additional behavioral signals",
          "Resolve provider disagreements before inference",
          "Refresh stale enrichment data"
        ]

      :legal_risk_threshold ->
        [
          "GDPR compliance requires abstention",
          "Provide self-service resources only",
          "Do not attempt individual identification",
          "Respect visitor privacy preferences"
        ]

      _ ->
        ["Continue monitoring visitor behavior"]
    end
  end

  @spec generate_cluster_recommendations(String.t() | nil) :: [String.t()]
  defp generate_cluster_recommendations(nil), do: ["Insufficient data for recommendations"]

  defp generate_cluster_recommendations(cluster) do
    case cluster do
      "technical_decision_makers" ->
        [
          "Provide technical documentation and API references",
          "Offer technical deep-dive session",
          "Share architecture and integration guides",
          "Monitor for role disambiguation signals"
        ]

      "executive_decision_makers" ->
        [
          "Share strategic value proposition",
          "Provide ROI and business case materials",
          "Offer executive briefing",
          "Monitor for specific executive role signals"
        ]

      "marketing_professionals" ->
        [
          "Share marketing analytics capabilities",
          "Provide campaign integration guides",
          "Offer marketing automation demo",
          "Monitor for role-specific behavior"
        ]

      "sales_professionals" ->
        [
          "Provide competitive comparison materials",
          "Share sales enablement resources",
          "Offer quick qualification call",
          "Monitor for purchase intent signals"
        ]

      _ ->
        [
          "Provide general information resources",
          "Monitor for clearer role signals",
          "Wait for behavioral pattern to emerge"
        ]
    end
  end

  @doc """
  Infer role from a complete session with multiple events.
  Provides more accurate inference with richer data.
  """
  @spec infer_session_role(list(map())) :: map()
  def infer_session_role(events) when is_list(events) do
    # Aggregate session data
    session_data = aggregate_session_data(events)

    # Extract intent features from session (using helper function)
    intent_features = extract_intent_from_session(events)

    # Extract timing features from session
    timing_features = safe_extract_session_timing(events)

    # Combine with session data
    visitor_data = Map.merge(session_data, %{
      intent_features: intent_features,
      timing_features: timing_features
    })

    # Perform role inference
    inference = infer_role(visitor_data)

    # Add session-specific insights
    Map.put(inference, :session_insights, generate_session_insights(inference, events))
  end

  @doc """
  Real-time role classification for streaming events.
  Quick inference with limited data.
  """
  @spec classify_realtime(map()) :: map()
  def classify_realtime(event) do
    # Quick feature extraction
    page_url = Map.get(event, :page_url, "")
    is_business_hours = Map.get(event, :is_business_hours, false)

    # Quick role detection based on page patterns
    likely_role = detect_quick_role(page_url)

    # Basic confidence based on available signals
    confidence = calculate_quick_confidence(likely_role, is_business_hours)

    %{
      likely_role: likely_role,
      confidence: confidence,
      requires_more_data: confidence < 0.5,
      is_decision_maker: likely_role in [:ceo_president, :cto_vp_engineering, :cfo_vp_finance]
    }
  end

  @doc """
  Update role inference as new behavioral data arrives.
  Supports progressive enhancement of role detection.
  """
  @spec update_inference(map(), map()) :: map()
  def update_inference(existing_inference, new_event) do
    # Get cached features
    cached_features = Map.get(existing_inference, :feature_scores, %{})

    # Update features with new event
    updated_features = update_features(cached_features, new_event)

    # Re-score roles with updated features
    updated_scores = score_all_roles(updated_features, new_event)

    # Apply ML adjustments
    adjusted_scores = apply_ml_adjustments(updated_scores, updated_features)

    # Identify updated roles
    {primary_role, secondary_roles} = identify_roles(adjusted_scores)

    # Track evolution
    evolution = track_role_evolution(
      existing_inference.primary_role,
      primary_role
    )

    %{
      primary_role: primary_role,
      secondary_roles: secondary_roles,
      confidence_level: calculate_confidence_level(primary_role.confidence),
      evolution: evolution,
      feature_scores: updated_features,
      updated_at: DateTime.utc_now()
    }
  end

  # Private functions

  # Helper to safely call TimingExtractor with fallback
  defp safe_extract_session_timing(events) do
    if @timing_extractor_available do
      try do
        TimingExtractor.extract_session_timing(events)
      rescue
        _ -> %{
          session_duration: 0,
          session_category: "unknown",
          start_time: DateTime.utc_now(),
          end_time: DateTime.utc_now(),
          page_timings: [],
          transitions: [],
          activity_distribution: %{},
          peak_periods: [],
          engagement_phases: [],
          avg_page_time: 0,
          total_pages: length(events),
          pages_per_minute: 0.0,
          session_velocity: "unknown",
          timing_quality_score: 0.0
        }
      end
    else
      Logger.warning("TimingExtractor module not available, using fallback")
      %{
        session_duration: 0,
        session_category: "unknown",
        start_time: DateTime.utc_now(),
        end_time: DateTime.utc_now(),
        page_timings: [],
        transitions: [],
        activity_distribution: %{},
        peak_periods: [],
        engagement_phases: [],
        avg_page_time: 0,
        total_pages: length(events),
        pages_per_minute: 0.0,
        session_velocity: "unknown",
        timing_quality_score: 0.0
      }
    end
  end

  # Helper to safely call AbstentionEngine with fallback
  defp safe_abstention_check(visitor_data) do
    if @abstention_engine_available do
      try do
        AbstentionEngine.should_abstain?(visitor_data)
      rescue
        _ -> %{
          state: :unknown,
          reason: "Abstention engine check failed",
          signal_density: 0.0,
          quality_score: 0.0,
          conflicts: [],
          entropy: 0.0
        }
      end
    else
      Logger.warning("AbstentionEngine module not available, using fallback")
      %{
        state: :unknown,
        reason: "Abstention engine not available",
        signal_density: 0.0,
        quality_score: 0.0,
        conflicts: [],
        entropy: 0.0
      }
    end
  end

  defp extract_role_features(visitor_data) do
    %{
      page_patterns: extract_page_patterns(visitor_data),
      timing_patterns: extract_timing_patterns(visitor_data),
      intent_signals: extract_intent_signals(visitor_data),
      behavioral_velocity: extract_behavioral_velocity(visitor_data),
      company_context: extract_company_context(visitor_data),
      session_depth: extract_session_depth(visitor_data)
    }
  end

  defp extract_page_patterns(data) do
    pages = Map.get(data, :pages_visited, [])

    # Count technical vs business pages
    technical_pages = Enum.count(pages, &technical_page?/1)
    business_pages = Enum.count(pages, &business_page?/1)
    total_pages = length(pages)

    %{
      pages_visited: pages,
      technical_ratio: safe_divide(technical_pages, total_pages),
      business_ratio: safe_divide(business_pages, total_pages),
      page_diversity: calculate_page_diversity(pages),
      depth_score: calculate_depth_score(pages)
    }
  end

  defp extract_timing_patterns(data) do
    timing = Map.get(data, :timing_features, %{})

    %{
      is_business_hours: Map.get(timing, :business_hours_classification) == "working_hours",
      session_duration: Map.get(timing, :session_timing, %{}) |> Map.get(:duration_category),
      velocity: Map.get(timing, :behavioral_velocity, %{}) |> Map.get(:velocity_score, 0.5),
      engagement_pattern: Map.get(timing, :session_timing, %{}) |> Map.get(:is_engaged, false)
    }
  end

  defp extract_intent_signals(data) do
    intent = Map.get(data, :intent_features, %{})

    %{
      intent_score: Map.get(intent, :intent_score, 0.0),
      intent_category: Map.get(intent, :intent_category, "unknown"),
      intent_phase: Map.get(intent, :intent_phase, "research"),
      high_intent: Map.get(intent, :intent_score, 0.0) > 0.7
    }
  end

  defp extract_behavioral_velocity(data) do
    timing = Map.get(data, :timing_features, %{})
    velocity = Map.get(timing, :behavioral_velocity, %{})

    %{
      pages_per_minute: Map.get(velocity, :pages_per_minute, 0.0),
      interaction_rate: Map.get(velocity, :interaction_rate, "normal"),
      avg_page_duration: Map.get(velocity, :avg_page_duration, 0),
      is_methodical: Map.get(velocity, :interaction_rate) in ["normal", "low"]
    }
  end

  defp extract_company_context(data) do
    company = Map.get(data, :company, %{})

    %{
      company_size: Map.get(company, :size, "unknown"),
      industry: Map.get(company, :industry, "unknown"),
      is_enterprise: Map.get(company, :size) in ["enterprise", "large"],
      is_tech_company: String.contains?(Map.get(company, :industry, ""), ["tech", "software"])
    }
  end

  defp extract_session_depth(data) do
    pages = Map.get(data, :pages_visited, [])
    duration = Map.get(data, :timing_features, %{})
                |> Map.get(:session_timing, %{})
                |> Map.get(:total_duration, 0)

    %{
      total_pages: length(pages),
      unique_sections: count_unique_sections(pages),
      avg_time_per_page: safe_divide(duration, max(1, length(pages))),
      has_deep_dive: has_deep_dive_pattern?(pages)
    }
  end

  defp score_all_roles(features, visitor_data) do
    @role_patterns
    |> Enum.map(fn {role_name, pattern} ->
      score = calculate_role_score(pattern, features, visitor_data)
      {role_name, score}
    end)
    |> Map.new()
  end

  defp calculate_role_score(pattern, features, visitor_data) do
    indicators = pattern.indicators

    # Score page patterns
    page_score = score_page_patterns(
      indicators.pages,
      features.page_patterns.pages_visited
    )

    # Score timing patterns
    timing_score = score_timing_patterns(
      indicators.timing,
      features.timing_patterns
    )

    # Score intent alignment
    intent_score = score_intent_alignment(
      indicators.intent,
      features.intent_signals
    )

    # Score behavioral match
    behavioral_score = score_behavioral_match(
      indicators.behavioral,
      features,
      visitor_data
    )

    # Weighted combination
    base_score = page_score * 0.35 +
                timing_score * 0.25 +
                intent_score * 0.25 +
                behavioral_score * 0.15

    # Apply pattern weight
    base_score * pattern.weight
  end

  defp score_page_patterns(page_indicators, visited_pages) do
    if visited_pages == [] do
      0.0
    else
      page_indicators
      |> Enum.map(fn {pattern, weight} ->
        if Enum.any?(visited_pages, &Regex.match?(pattern, &1)) do
          weight
        else
          0.0
        end
      end)
      |> Enum.sum()
      |> min(1.0)
    end
  end

  defp score_timing_patterns(timing_config, timing_features) do
    scores = []

    # Business hours score
    scores = if timing_features.is_business_hours do
      [timing_config.business_hours | scores]
    else
      [timing_config.business_hours * 0.3 | scores]
    end

    # Session duration score
    duration_match = timing_features.session_duration == Atom.to_string(timing_config.session_duration)
    scores = if duration_match do
      [1.0 | scores]
    else
      [0.3 | scores]
    end

    # Pages per session score
    scores = case timing_config.pages_per_session do
      %Range{first: min, last: max} ->
        page_count = Map.get(timing_features, :page_count, 0)
        if page_count >= min && page_count <= max do
          [0.8 | scores]
        else
          [0.2 | scores]
        end
      _ ->
        scores
    end

    # Average the scores (scores is always non-empty after the above logic)
    Enum.sum(scores) / length(scores)
  end

  defp score_intent_alignment(intent_config, intent_features) do
    primary_match = Atom.to_string(intent_config.primary) == intent_features.intent_category
    secondary_match = Atom.to_string(intent_config.secondary) == intent_features.intent_category
    meets_min_score = intent_features.intent_score >= intent_config.min_score

    cond do
      primary_match && meets_min_score -> 1.0
      secondary_match && meets_min_score -> 0.7
      meets_min_score -> 0.4
      primary_match -> 0.5
      secondary_match -> 0.3
      true -> 0.1
    end
  end

  defp score_behavioral_match(behavioral_config, features, _visitor_data) do
    scores = []

    # Technical depth match
    tech_depth = estimate_technical_depth(features)
    expected_depth = behavioral_config.technical_depth
    scores = [score_depth_match(tech_depth, expected_depth) | scores]

    # Pricing interest match
    pricing_interest = estimate_pricing_interest(features)
    expected_interest = behavioral_config.pricing_interest
    scores = [score_interest_match(pricing_interest, expected_interest) | scores]

    # Decision authority (inferred from behavior)
    authority = estimate_decision_authority(features)
    expected_authority = behavioral_config.decision_authority
    scores = [score_authority_match(authority, expected_authority) | scores]

    # Average the scores
    Enum.sum(scores) / length(scores)
  end

  defp apply_ml_adjustments(role_scores, features) do
    # Apply feature importance weights
    adjustment_factor = calculate_ml_adjustment(features)

    role_scores
    |> Enum.map(fn {role, score} ->
      # Boost scores for roles that align with strong features
      adjusted = score * adjustment_factor

      # Apply role-specific boosts
      role_boost = get_role_boost(role, features)
      final_score = (adjusted + role_boost) / 2

      {role, Float.round(final_score, 3)}
    end)
    |> Map.new()
  end

  defp calculate_ml_adjustment(features) do
    # Calculate quality of features
    page_quality = if length(features.page_patterns.pages_visited) > 5, do: 1.2, else: 0.9
    timing_quality = if features.timing_patterns.is_business_hours, do: 1.1, else: 0.95
    intent_quality = if features.intent_signals.high_intent, do: 1.15, else: 0.9

    (page_quality + timing_quality + intent_quality) / 3
  end

  defp get_role_boost(role, features) do
    # C-suite boost for enterprise companies
    c_suite_boost = if role in [:ceo_president, :cto_vp_engineering, :cfo_vp_finance] &&
                       features.company_context.is_enterprise do
      0.15
    else
      0.0
    end

    # Technical role boost for tech companies
    tech_boost = if role in [:cto_vp_engineering, :software_engineer, :engineering_manager] &&
                    features.company_context.is_tech_company do
      0.1
    else
      0.0
    end

    # Sales/procurement boost for high pricing interest
    sales_boost = if role in [:sales_representative, :procurement_specialist] &&
                     features.intent_signals.intent_category == "transactional" do
      0.1
    else
      0.0
    end

    c_suite_boost + tech_boost + sales_boost
  end

  defp identify_roles(role_scores) do
    sorted_roles = role_scores
      |> Enum.sort_by(fn {_role, score} -> score end, :desc)
      |> Enum.filter(fn {_role, score} -> score > 0.1 end)

    case sorted_roles do
      [] ->
        # No clear role identified
        primary = %{
          role: "Unknown Visitor",
          role_key: :unknown_visitor,
          confidence: 0.0,
          score: 0.0
        }
        {primary, []}

      [{primary_role, primary_score} | rest] ->
        # Primary role identified
        primary = %{
          role: format_role_name(primary_role),
          role_key: primary_role,
          confidence: normalize_confidence(primary_score),
          score: Float.round(primary_score, 3)
        }

        # Secondary roles (up to 3)
        secondary = rest
          |> Enum.take(3)
          |> Enum.map(fn {role, score} ->
            %{
              role: format_role_name(role),
              role_key: role,
              confidence: normalize_confidence(score),
              score: Float.round(score, 3)
            }
          end)

        {primary, secondary}
    end
  end

  defp generate_reasoning(primary_role, features, visitor_data) do
    reasons = []

    # Page-based reasoning
    reasons = if features.page_patterns.technical_ratio > 0.5 do
      ["High technical content consumption (#{round(features.page_patterns.technical_ratio * 100)}%)" | reasons]
    else
      reasons
    end

    reasons = if features.page_patterns.business_ratio > 0.5 do
      ["Focus on business content (#{round(features.page_patterns.business_ratio * 100)}%)" | reasons]
    else
      reasons
    end

    # Timing-based reasoning
    reasons = if features.timing_patterns.is_business_hours do
      ["Visiting during business hours" | reasons]
    else
      ["After-hours research pattern" | reasons]
    end

    # Intent-based reasoning
    reasons = case features.intent_signals.intent_category do
      "transactional" -> ["High purchase intent detected" | reasons]
      "investigational" -> ["Deep evaluation behavior" | reasons]
      "informational" -> ["Information gathering pattern" | reasons]
      _ -> reasons
    end

    # Behavioral reasoning
    reasons = if features.behavioral_velocity.is_methodical do
      ["Methodical browsing pattern" | reasons]
    else
      reasons
    end

    # Company context reasoning
    reasons = if features.company_context.is_enterprise do
      ["From enterprise organization" | reasons]
    else
      reasons
    end

    # Session depth reasoning
    reasons = if features.session_depth.has_deep_dive do
      ["Deep-dive into specific areas" | reasons]
    else
      reasons
    end

    # Role-specific reasoning
    role_key = Map.get(primary_role, :role_key, :unknown_visitor)
    role_specific = get_role_specific_reasoning(role_key, features, visitor_data)
    reasons ++ role_specific
    |> Enum.take(5)
  end

  defp get_role_specific_reasoning(role_key, features, _visitor_data) do
    case role_key do
      :ceo_president ->
        ["Strategic overview behavior", "High-level content focus"]

      :cto_vp_engineering ->
        ["Technical architecture focus", "API/documentation review"]

      :cfo_vp_finance ->
        ["Pricing and ROI evaluation", "Budget consideration patterns"]

      :product_manager ->
        ["Feature comparison behavior", "Use case evaluation"]

      :software_engineer ->
        ["Deep technical documentation review", "Code examples accessed"]

      _ ->
        []
    end
    |> Enum.filter(fn _ -> features.intent_signals.intent_score > 0.5 end)
  end

  defp calculate_confidence_level(confidence) do
    cond do
      confidence >= 0.8 -> "high"
      confidence >= 0.5 -> "medium"
      confidence >= 0.3 -> "low"
      true -> "very_low"
    end
  end

  defp extract_role_indicators(primary_role, features) do
    role_key = Map.get(primary_role, :role_key, :unknown_visitor)
    pattern = Map.get(@role_patterns, role_key, %{indicators: %{behavioral: %{}}})
    behavioral = get_in(pattern, [:indicators, :behavioral]) || %{}

    %{
      decision_authority: Atom.to_string(Map.get(behavioral, :decision_authority, :unknown)),
      technical_depth: Atom.to_string(Map.get(behavioral, :technical_depth, :unknown)),
      pricing_sensitivity: Atom.to_string(Map.get(behavioral, :pricing_interest, :unknown)),
      engagement_level: if(features.intent_signals.high_intent, do: "high", else: "medium"),
      urgency: infer_urgency(features),
      buying_stage: features.intent_signals.intent_phase
    }
  end

  defp infer_urgency(features) do
    cond do
      features.intent_signals.intent_score > 0.8 -> "high"
      features.behavioral_velocity.pages_per_minute > 1.0 -> "high"
      features.timing_patterns.session_duration in ["extended", "long"] -> "medium"
      true -> "low"
    end
  end

  defp generate_role_recommendations(primary_role, confidence_level) do
    role_key = Map.get(primary_role, :role_key, :unknown_visitor)
    base_recs = case role_key do
      :ceo_president ->
        ["Schedule executive briefing", "Share strategic vision deck", "Connect with senior leadership"]

      :cto_vp_engineering ->
        ["Offer technical deep-dive session", "Share architecture whitepaper", "Connect with solutions architect"]

      :cfo_vp_finance ->
        ["Provide ROI calculator", "Share pricing details", "Offer financial analysis"]

      :product_manager ->
        ["Demo product capabilities", "Share roadmap", "Discuss integration options"]

      :engineering_manager ->
        ["Provide implementation guide", "Offer team training", "Share best practices"]

      :software_engineer ->
        ["Share API documentation", "Provide code examples", "Offer developer support"]

      :sales_representative ->
        ["Share competitive comparison", "Provide sales materials", "Quick qualification call"]

      :procurement_specialist ->
        ["Share vendor requirements", "Provide compliance docs", "Connect with procurement team"]

      _ ->
        ["Continue monitoring behavior", "Provide general information"]
    end

    # Add confidence-based recommendations
    confidence_recs = case confidence_level do
      "high" -> ["Prioritize for immediate outreach", "Trigger sales alert"]
      "medium" -> ["Monitor for additional signals", "Prepare personalized content"]
      "low" -> ["Gather more behavioral data", "Provide self-service resources"]
      _ -> []
    end

    (base_recs ++ confidence_recs) |> Enum.uniq() |> Enum.take(5)
  end

  # Helper functions

  defp technical_page?(url) do
    Regex.match?(~r/\/(api|docs|github|code|sdk|technical|developer|reference)/i, url)
  end

  defp business_page?(url) do
    Regex.match?(~r/\/(pricing|about|company|team|contact|sales|demo|roi)/i, url)
  end

  defp safe_divide(num, denom) when denom > 0, do: num / denom
  defp safe_divide(_, _), do: 0.0

  defp calculate_page_diversity(pages) do
    unique_sections = pages
      |> Enum.map(&extract_section/1)
      |> Enum.uniq()
      |> length()

    min(1.0, unique_sections / 5)
  end

  defp extract_section(url) do
    url
    |> String.split("/")
    |> Enum.at(1)
    |> Kernel.||("")
  end

  defp calculate_depth_score(pages) do
    # Higher score for more pages viewed
    page_count = Enum.count(pages)

    cond do
      page_count >= 20 -> 1.0
      page_count >= 10 -> 0.8
      page_count >= 5 -> 0.6
      page_count >= 3 -> 0.4
      true -> 0.2
    end
  end

  defp count_unique_sections(pages) do
    pages
    |> Enum.map(&extract_section/1)
    |> Enum.uniq()
    |> length()
  end

  defp has_deep_dive_pattern?(pages) do
    # Check if visitor focused on specific area
    sections = Enum.map(pages, &extract_section/1)
    section_counts = Enum.frequencies(sections)

    # Deep dive = 3+ pages in same section
    Enum.any?(section_counts, fn {_section, count} -> count >= 3 end)
  end

  defp estimate_technical_depth(features) do
    tech_ratio = features.page_patterns.technical_ratio

    cond do
      tech_ratio > 0.7 -> :very_high
      tech_ratio > 0.5 -> :high
      tech_ratio > 0.3 -> :medium
      tech_ratio > 0.1 -> :low
      true -> :very_low
    end
  end

  defp estimate_pricing_interest(features) do
    pages = features.page_patterns.pages_visited
    pricing_pages = Enum.count(pages, &Regex.match?(~r/pricing|cost|roi|quote/i, &1))

    cond do
      pricing_pages >= 3 -> :very_high
      pricing_pages >= 2 -> :high
      pricing_pages >= 1 -> :medium
      true -> :low
    end
  end

  defp estimate_decision_authority(features) do
    # Estimate based on multiple signals
    signals = [
      features.timing_patterns.is_business_hours,
      features.intent_signals.intent_score > 0.7,
      features.company_context.is_enterprise,
      features.session_depth.total_pages > 10
    ]

    authority_score = Enum.count(signals, & &1)

    cond do
      authority_score >= 3 -> :high
      authority_score >= 2 -> :medium
      authority_score >= 1 -> :low
      true -> :none
    end
  end

  defp score_depth_match(actual, expected) do
    if actual == expected do
      1.0
    else
      # Partial credit for close matches
      distance = depth_distance(actual, expected)
      max(0.0, 1.0 - (distance * 0.3))
    end
  end

  defp depth_distance(depth1, depth2) do
    depth_levels = [:very_low, :low, :medium, :high, :very_high]
    idx1 = Enum.find_index(depth_levels, &(&1 == depth1)) || 2
    idx2 = Enum.find_index(depth_levels, &(&1 == depth2)) || 2
    abs(idx1 - idx2)
  end

  defp score_interest_match(actual, expected) do
    score_depth_match(actual, expected)  # Same logic applies
  end

  defp score_authority_match(actual, expected) do
    authority_levels = [:none, :low, :medium, :high]
    idx1 = Enum.find_index(authority_levels, &(&1 == actual)) || 0
    idx2 = Enum.find_index(authority_levels, &(&1 == expected)) || 0

    if idx1 >= idx2 do
      1.0  # Meets or exceeds expected authority
    else
      max(0.3, 1.0 - ((idx2 - idx1) * 0.3))
    end
  end

  defp format_role_name(role_atom) do
    role_atom
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp normalize_confidence(score) do
    # Normalize score to 0.0-1.0 range with sigmoid-like transformation
    normalized = :math.tanh(score * 2)
    Float.round(normalized, 3)
  end

  defp detect_quick_role(page_url) do
    cond do
      Regex.match?(~r/\/(api|docs|github|code|technical|architecture)/i, page_url) -> :software_engineer
      Regex.match?(~r/\/(engineering|tech-stack|infrastructure)/i, page_url) -> :cto_vp_engineering
      Regex.match?(~r/\/(pricing|roi|calculator|cost)/i, page_url) -> :cfo_vp_finance
      Regex.match?(~r/\/(features|demo|trial|product)/i, page_url) -> :product_manager
      Regex.match?(~r/\/(security|compliance|audit)/i, page_url) -> :it_security_admin
      Regex.match?(~r/\/(about|company|leadership|vision)/i, page_url) -> :ceo_president
      true -> :unknown_visitor
    end
  end

  defp calculate_quick_confidence(role, is_business_hours) do
    base_confidence = if role == :unknown_visitor, do: 0.1, else: 0.4

    if is_business_hours && role != :unknown_visitor do
      base_confidence + 0.2
    else
      base_confidence
    end
  end

  defp aggregate_session_data(events) do
    pages = Enum.map(events, &Map.get(&1, :page_url))

    %{
      pages_visited: pages,
      page_count: length(pages),
      unique_pages: Enum.uniq(pages) |> length(),
      session_start: List.first(events) |> Map.get(:timestamp),
      session_end: List.last(events) |> Map.get(:timestamp)
    }
  end

  defp generate_session_insights(inference, events) do
    %{
      total_events: length(events),
      role_stability: calculate_role_stability(inference),
      key_moments: identify_key_moments(events),
      progression: track_session_progression(events)
    }
  end

  defp calculate_role_stability(inference) do
    # High confidence = stable role inference
    case inference.confidence_level do
      "high" -> "Very stable - clear role signals"
      "medium" -> "Moderately stable - good indicators"
      "low" -> "Unstable - mixed signals"
      _ -> "Insufficient data"
    end
  end

  defp identify_key_moments(events) do
    events
    |> Enum.filter(fn event ->
      page = Map.get(event, :page_url, "")
      Regex.match?(~r/\/(pricing|demo|signup|contact)/i, page)
    end)
    |> Enum.map(fn event ->
      %{
        page: Map.get(event, :page_url),
        timestamp: Map.get(event, :timestamp),
        significance: "high_intent_action"
      }
    end)
    |> Enum.take(3)
  end

  defp track_session_progression(events) do
    sections = events
      |> Enum.map(&Map.get(&1, :page_url, ""))
      |> Enum.map(&extract_section/1)
      |> Enum.chunk_every(3, 1, :discard)
      |> Enum.map(&Enum.frequencies/1)

    if sections != [] do
      "Multi-section exploration"
    else
      "Limited exploration"
    end
  end

  defp update_features(existing_features, new_event) do
    # Update page patterns
    updated_pages = existing_features
      |> Map.get(:page_patterns, %{})
      |> Map.get(:pages_visited, [])
      |> Kernel.++([Map.get(new_event, :page_url)])

    # Rebuild features with updated data
    extract_role_features(%{
      pages_visited: updated_pages,
      timing_features: Map.get(new_event, :timing_features, %{}),
      intent_features: Map.get(new_event, :intent_features, %{}),
      company: Map.get(new_event, :company, %{})
    })
  end

  defp track_role_evolution(previous_role, new_role) do
    %{
      previous: previous_role.role,
      current: new_role.role,
      changed: previous_role.role != new_role.role,
      confidence_delta: Float.round(new_role.confidence - previous_role.confidence, 3),
      improvement: new_role.confidence > previous_role.confidence
    }
  end

  # Extract intent features from session events
  # Since IntentExtractor module doesn't exist, we extract basic intent signals
  defp extract_intent_from_session(events) when is_list(events) do
    pages = Enum.map(events, &Map.get(&1, :page_url, ""))

    # Basic intent scoring based on page patterns
    has_pricing = Enum.any?(pages, &Regex.match?(~r/pricing|plans|cost/i, &1))
    has_demo = Enum.any?(pages, &Regex.match?(~r/demo|trial|signup/i, &1))
    has_docs = Enum.any?(pages, &Regex.match?(~r/docs|documentation|api/i, &1))
    has_contact = Enum.any?(pages, &Regex.match?(~r/contact|sales/i, &1))

    # Determine intent category and score
    {intent_category, intent_score} = cond do
      has_pricing && has_contact -> {"transactional", 0.9}
      has_demo -> {"transactional", 0.8}
      has_pricing -> {"investigational", 0.7}
      has_docs && length(pages) > 5 -> {"investigational", 0.6}
      has_docs -> {"informational", 0.5}
      true -> {"unknown", 0.3}
    end

    # Determine intent phase
    intent_phase = cond do
      has_contact || has_demo -> "decision"
      has_pricing -> "evaluation"
      has_docs -> "research"
      true -> "awareness"
    end

    %{
      intent_score: intent_score,
      intent_category: intent_category,
      intent_phase: intent_phase
    }
  end
end
