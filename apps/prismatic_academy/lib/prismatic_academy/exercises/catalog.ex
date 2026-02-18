defmodule PrismaticAcademy.Exercises.Catalog do
  @moduledoc """
  Exercise catalog providing hands-on exercises for each Academy case.

  Exercises integrate with real OSINT tools from the platform's 120+
  adapters, creating practical learning experiences connected to
  actual investigation workflows.

  ## Exercise Organization

  Exercises are grouped by case slug and ordered by progression.
  Each exercise builds on the previous one, creating a coherent
  learning journey from basic tool usage to complex analysis.
  """

  alias PrismaticAcademy.Exercises.Exercise

  @doc """
  List all exercises for a given case.

  Returns exercises sorted by order field for sequential completion.

  ## Examples

      iex> exercises = PrismaticAcademy.Exercises.Catalog.list_for_case("osint-signal-synthesis")
      iex> length(exercises) > 0
      true
  """
  @spec list_for_case(String.t()) :: [Exercise.t()]
  def list_for_case(case_slug) when is_binary(case_slug) do
    all_exercises()
    |> Enum.filter(fn ex -> ex.case_slug == case_slug end)
    |> Enum.sort_by(& &1.order)
  end

  @doc """
  Get a specific exercise by ID.

  ## Examples

      iex> {:ok, ex} = PrismaticAcademy.Exercises.Catalog.get("osint-ex-1-whois")
      iex> ex.title
      "WHOIS Domain Analysis"
  """
  @spec get(String.t()) :: {:ok, Exercise.t()} | {:error, :not_found}
  def get(exercise_id) when is_binary(exercise_id) do
    case Enum.find(all_exercises(), fn ex -> ex.id == exercise_id end) do
      nil -> {:error, :not_found}
      exercise -> {:ok, exercise}
    end
  end

  @doc """
  List all exercises across all cases.

  ## Examples

      iex> all = PrismaticAcademy.Exercises.Catalog.all_exercises()
      iex> length(all) > 0
      true
  """
  @spec all_exercises() :: [Exercise.t()]
  def all_exercises do
    osint_exercises() ++ security_exercises() ++ quality_exercises()
  end

  @doc """
  Get total points available for a case.

  ## Examples

      iex> points = PrismaticAcademy.Exercises.Catalog.total_points("osint-signal-synthesis")
      iex> points > 0
      true
  """
  @spec total_points(String.t()) :: non_neg_integer()
  def total_points(case_slug) do
    list_for_case(case_slug)
    |> Enum.map(& &1.points)
    |> Enum.sum()
  end

  # -- OSINT Signal Synthesis Exercises --

  defp osint_exercises do
    [
      Exercise.new(%{
        id: "osint-ex-1-whois",
        case_slug: "osint-signal-synthesis",
        title: "WHOIS Domain Analysis",
        description:
          "Query WHOIS data for the target domain and extract registration signals.",
        instructions: """
        Analyze the WHOIS registration data for 'suspicious-domain.example'.

        Steps:
        1. Review the provided WHOIS data in the initial dataset
        2. Identify registration age signals (recent = higher risk)
        3. Assess registrar reputation
        4. Check privacy/proxy registration status
        5. Record your confidence level for the WHOIS risk signal

        Submit your findings with:
        - risk_level: "high", "medium", or "low"
        - confidence: 0.0 to 1.0
        - reasoning: explanation of your assessment
        """,
        exercise_type: :osint_query,
        difficulty: :beginner,
        estimated_minutes: 10,
        order: 1,
        tools: ["whois", "dns_lookup"],
        initial_data: %{
          domain: "suspicious-domain.example",
          whois_record: %{
            registration_date: "2024-01-15",
            registrar: "NameCheap",
            owner: "Private Registration",
            nameservers: ["ns1.cloudflare.com", "ns2.cloudflare.com"],
            status: "clientTransferProhibited"
          }
        },
        validation_criteria: %{
          required_fields: ["risk_level", "confidence", "reasoning"],
          min_confidence: 0.3
        },
        hints: [
          "Recently registered domains (< 6 months) are higher risk",
          "Privacy-protected WHOIS records can indicate both legitimate privacy and malicious intent",
          "CloudFlare nameservers are common and not inherently suspicious"
        ],
        max_attempts: 3,
        points: 15,
        tags: ["osint", "whois", "domain-analysis"]
      }),
      Exercise.new(%{
        id: "osint-ex-2-social-signals",
        case_slug: "osint-signal-synthesis",
        title: "Social Signal Assessment",
        description: "Evaluate social media and community signals for the target.",
        instructions: """
        Analyze social signals related to the suspicious domain.

        Steps:
        1. Review the provided social signal data from threat feeds and forums
        2. Assess source reliability for each signal (0.0-1.0)
        3. Identify conflicting signals between sources
        4. Create a source reliability matrix
        5. Determine the net social signal direction

        Submit with:
        - sources: list of source assessments with reliability scores
        - conflicts: identified signal conflicts
        - net_signal: "positive", "negative", or "mixed"
        - confidence: 0.0 to 1.0
        """,
        exercise_type: :signal_correlation,
        difficulty: :intermediate,
        estimated_minutes: 15,
        order: 2,
        tools: ["social_search", "threat_feed"],
        initial_data: %{
          social_signals: [
            %{
              source: "security_blog_alpha",
              type: "blog_post",
              sentiment: "neutral",
              mentions_domain: true,
              reliability: 0.8,
              date: "2024-02-10"
            },
            %{
              source: "threat_feed_beta",
              type: "indicator",
              sentiment: "negative",
              mentions_domain: true,
              reliability: 0.9,
              date: "2024-02-15"
            },
            %{
              source: "forum_gamma",
              type: "discussion",
              sentiment: "positive",
              mentions_domain: true,
              reliability: 0.5,
              date: "2024-02-08"
            },
            %{
              source: "abuse_database",
              type: "report",
              sentiment: "negative",
              mentions_domain: false,
              reliability: 0.7,
              date: "2024-01-28"
            }
          ]
        },
        validation_criteria: %{
          required_fields: ["sources", "conflicts", "net_signal", "confidence"],
          min_sources: 3,
          min_confidence: 0.4
        },
        hints: [
          "Higher reliability sources should carry more weight",
          "A source not directly mentioning the domain provides indirect evidence",
          "Conflicting signals between high-reliability sources require careful analysis"
        ],
        max_attempts: 3,
        points: 20,
        tags: ["osint", "social-signals", "source-reliability"]
      }),
      Exercise.new(%{
        id: "osint-ex-3-technical-indicators",
        case_slug: "osint-signal-synthesis",
        title: "Technical Indicator Correlation",
        description: "Correlate technical indicators from multiple scanning tools.",
        instructions: """
        Combine technical indicators from SSL analysis, DNS patterns,
        and content analysis into a unified technical risk score.

        Steps:
        1. Review SSL certificate data and assess chain validity
        2. Analyze DNS resolution patterns for anomalies
        3. Evaluate content analysis signals
        4. Weight each technical domain by reliability
        5. Calculate composite technical risk score

        Submit with:
        - ssl_assessment: your SSL risk analysis
        - dns_assessment: your DNS risk analysis
        - content_assessment: your content risk analysis
        - composite_score: weighted average (0.0-1.0, higher = riskier)
        - confidence: 0.0 to 1.0
        - methodology: how you weighted the domains
        """,
        exercise_type: :risk_scoring,
        difficulty: :intermediate,
        estimated_minutes: 20,
        order: 3,
        tools: ["ssl_checker", "dns_analyzer", "content_scanner"],
        initial_data: %{
          ssl_data: %{
            valid: true,
            issuer: "Let's Encrypt",
            days_remaining: 62,
            chain_complete: true,
            score: 0.6
          },
          dns_data: %{
            resolution_patterns: "inconsistent",
            ttl_variation: "high",
            geo_distribution: ["US", "RU", "CN"],
            score: 0.3
          },
          content_data: %{
            language: "english",
            category: "technology",
            malware_indicators: false,
            phishing_indicators: false,
            score: 0.7
          }
        },
        validation_criteria: %{
          required_fields: [
            "ssl_assessment",
            "dns_assessment",
            "composite_score",
            "confidence",
            "methodology"
          ],
          min_confidence: 0.5
        },
        hints: [
          "DNS patterns with high TTL variation and multi-geo resolution can indicate CDN or fast-flux",
          "Let's Encrypt certificates are legitimate but easy to obtain",
          "The absence of malware indicators does not mean the domain is safe"
        ],
        max_attempts: 3,
        points: 25,
        tags: ["osint", "technical-analysis", "risk-scoring"]
      }),
      Exercise.new(%{
        id: "osint-ex-4-synthesis",
        case_slug: "osint-signal-synthesis",
        title: "Final Signal Synthesis",
        description: "Synthesize all signals into a final risk assessment with confidence tracking.",
        instructions: """
        Combine your WHOIS, social, and technical analyses into
        a final comprehensive risk assessment.

        Steps:
        1. Review your findings from exercises 1-3
        2. Identify remaining signal conflicts
        3. Weight each signal domain appropriately
        4. Produce a final risk rating (1-10 scale)
        5. Document your reasoning chain
        6. Provide confidence bounds (low, expected, high)

        Submit with:
        - final_risk_rating: integer 1-10
        - confidence_bounds: {low: float, expected: float, high: float}
        - signal_weights: weights assigned to each domain
        - unresolved_conflicts: conflicts you could not resolve
        - conclusion: detailed reasoning (min 100 characters)
        """,
        exercise_type: :evidence_analysis,
        difficulty: :advanced,
        estimated_minutes: 20,
        order: 4,
        tools: ["evidence_synthesizer"],
        initial_data: %{
          previous_exercises: [
            "osint-ex-1-whois",
            "osint-ex-2-social-signals",
            "osint-ex-3-technical-indicators"
          ]
        },
        validation_criteria: %{
          required_fields: [
            "final_risk_rating",
            "confidence_bounds",
            "signal_weights",
            "conclusion"
          ],
          min_confidence: 0.6,
          required_conclusion: true
        },
        hints: [
          "A well-reasoned assessment with moderate confidence is better than a confident but unsupported one",
          "Explicitly state which conflicts remain unresolved",
          "Consider what additional data would increase your confidence"
        ],
        max_attempts: 2,
        points: 40,
        tags: ["osint", "synthesis", "decision-making", "uncertainty"]
      })
    ]
  end

  # -- Security Assessment Exercises --

  defp security_exercises do
    [
      Exercise.new(%{
        id: "security-ex-1-scanner-correlation",
        case_slug: "security-assessment-partial-data",
        title: "Multi-Scanner Result Correlation",
        description: "Correlate findings from two vulnerability scanners with different results.",
        instructions: """
        Two scanners produced different results for the same target.
        Determine which findings are genuine and which are false positives.

        Steps:
        1. Compare Scanner A (12 high-risk) vs Scanner B (3 medium-risk) results
        2. Identify overlapping findings
        3. Assess false positive probability for each unique finding
        4. Create a consolidated vulnerability list

        Submit with:
        - confirmed_vulnerabilities: list of confirmed findings
        - false_positives: list of likely false positives
        - uncertain: list of findings needing manual verification
        - confidence: 0.0 to 1.0
        """,
        exercise_type: :evidence_analysis,
        difficulty: :intermediate,
        estimated_minutes: 20,
        order: 1,
        tools: ["vulnerability_scanner", "cve_database"],
        initial_data: %{
          scanner_a_results: [
            %{id: "SA-001", type: "sql_injection", severity: "high", confidence: 0.9},
            %{id: "SA-002", type: "xss_reflected", severity: "high", confidence: 0.7},
            %{id: "SA-003", type: "xss_stored", severity: "high", confidence: 0.6},
            %{id: "SA-004", type: "csrf", severity: "high", confidence: 0.85}
          ],
          scanner_b_results: [
            %{id: "SB-001", type: "sql_injection", severity: "medium", confidence: 0.8},
            %{id: "SB-002", type: "outdated_software", severity: "medium", confidence: 0.95},
            %{id: "SB-003", type: "weak_tls", severity: "medium", confidence: 0.9}
          ]
        },
        validation_criteria: %{
          required_fields: [
            "confirmed_vulnerabilities",
            "false_positives",
            "confidence"
          ],
          min_confidence: 0.4
        },
        hints: [
          "When both scanners find the same vulnerability type, it's more likely real",
          "High confidence from a single scanner is less reliable than moderate from two",
          "Consider the scanner's known false positive rates for each vulnerability type"
        ],
        max_attempts: 3,
        points: 20,
        tags: ["security", "vulnerability-scanning", "correlation"]
      }),
      Exercise.new(%{
        id: "security-ex-2-compliance-mapping",
        case_slug: "security-assessment-partial-data",
        title: "NIS2 and ZKB Compliance Assessment",
        description: "Map security findings to compliance frameworks and identify gaps.",
        instructions: """
        Map the confirmed vulnerabilities to NIS2 (EU) and ZKB (Czech) compliance
        frameworks to determine the organization's compliance posture.

        Steps:
        1. Review NIS2 directive requirements relevant to the findings
        2. Map each vulnerability to affected NIS2 articles
        3. Review ZKB 264/2025 requirements
        4. Produce compliance scores for both frameworks
        5. Identify critical compliance gaps

        Submit with:
        - nis2_score: percentage compliance (0-100)
        - zkb_score: percentage compliance (0-100)
        - critical_gaps: list of compliance gaps
        - remediation_priorities: ordered list of fixes
        - confidence: 0.0 to 1.0
        """,
        exercise_type: :compliance_check,
        difficulty: :intermediate,
        estimated_minutes: 25,
        order: 2,
        tools: ["compliance_checker", "nis2_framework", "zkb_framework"],
        initial_data: %{
          nis2_requirements: %{
            "Article 21" => "Risk management measures",
            "Article 23" => "Incident reporting",
            "Article 24" => "Supply chain security",
            "Article 25" => "Vulnerability handling"
          },
          zkb_requirements: %{
            "Section 3" => "Information security management",
            "Section 5" => "Vulnerability management",
            "Section 7" => "Incident response"
          },
          current_scores: %{nis2: 85, zkb: 78}
        },
        validation_criteria: %{
          required_fields: [
            "nis2_score",
            "zkb_score",
            "critical_gaps",
            "remediation_priorities",
            "confidence"
          ],
          min_confidence: 0.5
        },
        hints: [
          "SQL injection vulnerabilities directly affect NIS2 Article 25",
          "ZKB Section 5 has stricter vulnerability management requirements",
          "Compliance scores should reflect both confirmed and potential findings"
        ],
        max_attempts: 3,
        points: 25,
        tags: ["security", "compliance", "nis2", "zkb"]
      }),
      Exercise.new(%{
        id: "security-ex-3-security-rating",
        case_slug: "security-assessment-partial-data",
        title: "Unified Security Rating",
        description: "Produce a final A-F security rating with justification.",
        instructions: """
        Synthesize all findings into a single security rating using
        the BitSight/SecurityScorecard methodology.

        Steps:
        1. Calculate risk-weighted vulnerability score
        2. Factor in compliance posture
        3. Include business logic flaw impact
        4. Determine A-F grade with numeric score (300-900)
        5. Provide industry percentile estimate

        Submit with:
        - grade: "A", "B", "C", "D", or "F"
        - numeric_score: 300-900
        - industry_percentile: 0-100
        - rating_breakdown: scores per category
        - conclusion: justification (min 100 characters)
        - confidence: 0.0 to 1.0
        """,
        exercise_type: :risk_scoring,
        difficulty: :advanced,
        estimated_minutes: 25,
        order: 3,
        tools: ["security_rating_engine", "industry_benchmark"],
        initial_data: %{
          grade_thresholds: %{
            "A" => {820, 900},
            "B" => {740, 819},
            "C" => {660, 739},
            "D" => {580, 659},
            "F" => {300, 579}
          },
          industry_average: 720,
          category_weights: %{
            vulnerability_management: 0.30,
            compliance_posture: 0.25,
            network_security: 0.20,
            application_security: 0.15,
            endpoint_security: 0.10
          }
        },
        validation_criteria: %{
          required_fields: [
            "grade",
            "numeric_score",
            "rating_breakdown",
            "conclusion",
            "confidence"
          ],
          min_confidence: 0.5,
          required_conclusion: true
        },
        hints: [
          "A critical business logic flaw should significantly impact the application security score",
          "Compliance gaps affect the rating even if not exploitable vulnerabilities",
          "Industry percentile should be based on the numeric score relative to the average"
        ],
        max_attempts: 2,
        points: 35,
        tags: ["security", "rating", "assessment", "synthesis"]
      })
    ]
  end

  # -- Quality vs Velocity Exercises --

  defp quality_exercises do
    [
      Exercise.new(%{
        id: "quality-ex-1-debt-quantification",
        case_slug: "quality-velocity-tradeoffs",
        title: "Technical Debt Quantification",
        description: "Quantify the real cost of technical debt on development velocity.",
        instructions: """
        Using the provided codebase metrics, calculate the actual cost
        of technical debt in terms of developer productivity.

        Steps:
        1. Analyze bug rate per feature delivery
        2. Calculate time spent on maintenance vs features
        3. Measure velocity degradation over past 6 months
        4. Project future velocity with and without debt reduction
        5. Express debt cost in developer-hours per sprint

        Submit with:
        - debt_cost_per_sprint: hours lost per 2-week sprint
        - velocity_degradation_rate: monthly percentage
        - break_even_point: sprints until debt payoff recovers investment
        - projection: 6-month velocity forecast with/without action
        - confidence: 0.0 to 1.0
        """,
        exercise_type: :evidence_analysis,
        difficulty: :intermediate,
        estimated_minutes: 25,
        order: 1,
        tools: ["code_metrics", "velocity_tracker"],
        initial_data: %{
          quality_score: 68,
          target_quality: 75,
          team_size: 8,
          sprint_length_days: 10,
          monthly_velocity_history: [
            %{month: "Sep", story_points: 45},
            %{month: "Oct", story_points: 42},
            %{month: "Nov", story_points: 38},
            %{month: "Dec", story_points: 35},
            %{month: "Jan", story_points: 32},
            %{month: "Feb", story_points: 29}
          ],
          bug_rates: %{
            features_with_bugs: 0.35,
            avg_bug_fix_hours: 6,
            bugs_per_sprint: 8
          },
          maintenance_ratio: 0.40
        },
        validation_criteria: %{
          required_fields: [
            "debt_cost_per_sprint",
            "velocity_degradation_rate",
            "break_even_point",
            "confidence"
          ],
          min_confidence: 0.4
        },
        hints: [
          "Velocity declining ~3 points/month suggests systemic debt impact",
          "40% maintenance ratio means 40% of team capacity goes to non-feature work",
          "Break-even requires estimating both the investment cost and the recovered velocity"
        ],
        max_attempts: 3,
        points: 25,
        tags: ["engineering", "technical-debt", "quantification"]
      }),
      Exercise.new(%{
        id: "quality-ex-2-resource-allocation",
        case_slug: "quality-velocity-tradeoffs",
        title: "Resource Allocation Strategy",
        description:
          "Design an optimal resource allocation between features and quality improvement.",
        instructions: """
        Given the debt quantification from Exercise 1, design a resource
        allocation strategy that balances business needs with quality improvement.

        Steps:
        1. Define allocation options (e.g., 80/20, 70/30, 60/40 feature/quality split)
        2. Model velocity recovery for each allocation
        3. Calculate business impact of delayed features
        4. Find the Pareto-optimal allocation
        5. Provide a formal argument for your recommendation

        Submit with:
        - recommended_split: {feature_percent: int, quality_percent: int}
        - recovery_timeline: weeks to reach target quality
        - feature_impact: features delayed and business cost
        - formal_argument: structured reasoning for the recommendation
        - confidence: 0.0 to 1.0
        - conclusion: summary justification (min 100 characters)
        """,
        exercise_type: :formal_proof,
        difficulty: :advanced,
        estimated_minutes: 30,
        order: 2,
        tools: ["resource_optimizer", "lean4_prover"],
        initial_data: %{
          business_constraints: %{
            must_ship_features: 2,
            quarterly_deadline: "2026-04-01",
            investor_demo_date: "2026-03-15",
            acceptable_delay_weeks: 3
          },
          quality_improvement_rates: %{
            "100% quality focus" => 5.0,
            "50% quality focus" => 2.5,
            "30% quality focus" => 1.5,
            "20% quality focus" => 0.8
          }
        },
        validation_criteria: %{
          required_fields: [
            "recommended_split",
            "recovery_timeline",
            "formal_argument",
            "confidence",
            "conclusion"
          ],
          min_confidence: 0.5,
          required_conclusion: true
        },
        hints: [
          "A 70/30 split is often optimal: enough quality work to stop degradation while maintaining delivery",
          "The investor demo date creates a hard constraint on feature delivery",
          "Consider phased approaches: aggressive quality first, then shift to features"
        ],
        max_attempts: 2,
        points: 35,
        tags: ["engineering", "resource-allocation", "formal-methods"]
      })
    ]
  end
end
