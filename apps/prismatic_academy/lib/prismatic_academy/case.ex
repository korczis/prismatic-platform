defmodule PrismaticAcademy.Case do
  @moduledoc """
  Academy Case management and metadata.

  Cases are the core learning units of Academy. Each case represents
  a real-world scenario with ambiguous signals, conflicting evidence,
  and measurable outcomes.
  """

  @type case_config :: %{
          slug: String.t(),
          title: String.t(),
          description: String.t(),
          narrative: String.t(),
          difficulty: :beginner | :intermediate | :advanced,
          estimated_duration: pos_integer(),
          lab_type: String.t(),
          lab_config: map(),
          learning_objectives: [String.t()],
          prerequisites: [String.t()],
          tags: [String.t()],
          evidence_types: [String.t()],
          success_criteria: map()
        }

  @doc """
  List all available Academy cases.

  Returns case summaries ordered by recommended learning progression.
  """
  @spec list_all() :: {:ok, [map()]} | {:error, atom()}
  def list_all do
    cases = [
      %{
        slug: "osint-signal-synthesis",
        title: "OSINT Signal Synthesis under Uncertainty",
        description:
          "Learn to correlate intelligence signals when sources conflict and evidence is incomplete.",
        difficulty: :intermediate,
        estimated_duration: 45,
        lab_type: "playbook",
        tags: ["osint", "intelligence", "uncertainty", "correlation"]
      },
      %{
        slug: "security-assessment-partial-data",
        title: "Security Assessment with Partial Data",
        description: "Evaluate security posture when scan results conflict with manual analysis.",
        difficulty: :intermediate,
        estimated_duration: 60,
        lab_type: "blackboard",
        tags: ["security", "assessment", "easm", "uncertainty"]
      },
      %{
        slug: "quality-velocity-tradeoffs",
        title: "Quality Debt vs. Feature Velocity Trade-offs",
        description:
          "Navigate technical debt decisions under business pressure and user demands.",
        difficulty: :advanced,
        estimated_duration: 90,
        lab_type: "lean4",
        tags: ["engineering", "quality", "tradeoffs", "decision-making"]
      }
    ]

    {:ok, cases}
  end

  @doc """
  Get detailed case information by slug.
  """
  @spec get_by_slug(String.t()) :: {:ok, case_config()} | {:error, :not_found}
  def get_by_slug("osint-signal-synthesis") do
    case_config = %{
      slug: "osint-signal-synthesis",
      title: "OSINT Signal Synthesis under Uncertainty",
      description:
        "Learn to correlate intelligence signals when sources conflict and evidence is incomplete.",
      narrative: """
      # OSINT Signal Synthesis under Uncertainty

      ## Scenario

      You are investigating a suspicious domain `suspicious-domain.example` that has been
      flagged in multiple threat intelligence feeds. However, the sources provide
      conflicting information:

      - **WHOIS data**: Recently registered (high risk)
      - **Social signals**: References in legitimate security discussions (low risk)
      - **Technical indicators**: Mixed SSL certificate patterns (medium risk)
      - **Behavioral analysis**: Unusual DNS resolution patterns (high risk)

      ## Your Challenge

      Synthesize these conflicting signals into a coherent risk assessment.
      You must:

      1. **Evaluate source reliability** - Not all intelligence sources are equal
      2. **Identify signal conflicts** - Where do sources disagree and why?
      3. **Weight evidence appropriately** - Some indicators are more reliable than others
      4. **Make decisions under uncertainty** - You won't have perfect information
      5. **Document confidence levels** - Track how certain you are about each conclusion

      ## What You'll Learn

      - How to handle conflicting intelligence signals
      - Techniques for source reliability assessment
      - Confidence tracking and uncertainty management
      - Evidence synthesis methodologies
      - Decision-making under incomplete information

      ## Success Criteria

      - Identify at least 3 signal conflicts
      - Provide confidence scores for each major conclusion
      - Demonstrate evidence-based reasoning
      - Reach a defensible final assessment
      """,
      difficulty: :intermediate,
      estimated_duration: 45,
      lab_type: "playbook",
      lab_config: %{
        timeout_ms: 3_600_000,
        classification_level: "public",
        initial_dataset: %{
          whois_data: %{
            registration_date: "2024-01-15",
            registrar: "NameCheap",
            owner: "Private Registration"
          },
          social_signals: [
            %{source: "security_blog", sentiment: "neutral", reliability: 0.8},
            %{source: "threat_feed", sentiment: "negative", reliability: 0.9}
          ],
          technical_indicators: %{
            ssl_score: 0.6,
            dns_patterns: 0.3,
            content_analysis: 0.7
          }
        }
      },
      learning_objectives: [
        "Master conflicting signal analysis",
        "Develop confidence tracking skills",
        "Practice evidence-based reasoning",
        "Learn uncertainty management techniques"
      ],
      prerequisites: [],
      tags: ["osint", "intelligence", "uncertainty", "correlation"],
      evidence_types: ["signal_correlation", "confidence_assessment", "source_reliability"],
      success_criteria: %{
        min_conflicts_identified: 3,
        min_confidence_entries: 5,
        evidence_quality_threshold: 0.7,
        final_assessment_required: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("security-assessment-partial-data") do
    case_config = %{
      slug: "security-assessment-partial-data",
      title: "Security Assessment with Partial Data",
      description: "Evaluate security posture when scan results conflict with manual analysis.",
      narrative: """
      # Security Assessment with Partial Data

      ## Scenario

      You're conducting an External Attack Surface Management (EASM) assessment
      for `target-company.com`. Your automated security scanners have completed
      their analysis, but the results are inconsistent:

      - **Vulnerability Scanner A**: 12 high-risk vulnerabilities found
      - **Vulnerability Scanner B**: 3 medium-risk vulnerabilities found
      - **Manual Analysis**: Identified 1 critical business logic flaw
      - **Compliance Framework**: NIS2 requirements indicate 85% compliance
      - **ZKB Assessment**: Czech framework shows 78% compliance

      ## Your Challenge

      Synthesize these conflicting assessment results into a unified security rating
      and risk profile. Consider:

      1. **Scanner reliability** - Different tools have different accuracy rates
      2. **False positive rates** - Some findings may not be exploitable
      3. **Business context** - Not all vulnerabilities have equal business impact
      4. **Compliance requirements** - Regulatory frameworks have specific weights
      5. **Manual analysis insights** - Human expertise vs. automated findings

      ## What You'll Learn

      - Multi-scanner result correlation techniques
      - Risk scoring with incomplete information
      - Compliance framework integration
      - Business impact assessment methods
      - Security rating methodology

      ## Success Criteria

      - Produce unified security rating (A-F grade)
      - Justify scanner result discrepancies
      - Map findings to compliance frameworks
      - Provide confidence intervals for assessments
      """,
      difficulty: :intermediate,
      estimated_duration: 60,
      lab_type: "blackboard",
      lab_config: %{
        timeout_ms: 4_200_000,
        classification_level: "public",
        shared_memory: %{
          scanner_results: %{
            "scanner_a" => [
              %{type: "sql_injection", severity: "high", confidence: 0.9},
              %{type: "xss", severity: "high", confidence: 0.7}
            ],
            "scanner_b" => [
              %{type: "outdated_software", severity: "medium", confidence: 0.8}
            ]
          },
          manual_findings: [
            %{
              type: "business_logic",
              severity: "critical",
              description: "Authorization bypass in admin panel"
            }
          ],
          compliance_scores: %{
            nis2: 0.85,
            zkb: 0.78
          }
        }
      },
      learning_objectives: [
        "Master multi-source security assessment",
        "Learn risk scoring under uncertainty",
        "Practice compliance framework integration",
        "Develop business impact analysis skills"
      ],
      prerequisites: ["basic-security-knowledge"],
      tags: ["security", "assessment", "easm", "uncertainty", "compliance"],
      evidence_types: ["risk_correlation", "compliance_mapping", "business_impact"],
      success_criteria: %{
        security_rating_provided: true,
        min_discrepancy_explanations: 3,
        compliance_mapping_complete: true,
        confidence_intervals_provided: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("quality-velocity-tradeoffs") do
    case_config = %{
      slug: "quality-velocity-tradeoffs",
      title: "Quality Debt vs. Feature Velocity Trade-offs",
      description: "Navigate technical debt decisions under business pressure and user demands.",
      narrative: """
      # Quality Debt vs. Feature Velocity Trade-offs

      ## Scenario

      Your platform has accumulated significant technical debt while delivering
      rapid feature development. You now face conflicting pressures:

      - **Business pressure**: "We need 3 new features shipped this quarter"
      - **Technical reality**: Current quality score is 68/100 (below 75 threshold)
      - **User feedback**: Performance complaints increasing 15% monthly
      - **Team velocity**: 40% slower due to debugging and maintenance
      - **Investor expectations**: Growth metrics must show improvement

      ## Your Challenge

      Make strategic decisions about quality vs. velocity trade-offs using
      formal reasoning and evidence-based analysis. Consider:

      1. **Quantify technical debt** - Measure real impact on velocity
      2. **Business risk assessment** - What's the cost of quality issues?
      3. **User impact analysis** - How do quality problems affect adoption?
      4. **Resource allocation** - Balance feature work vs. quality improvement
      5. **Formal verification** - Use Lean4 to prove your reasoning

      ## What You'll Learn

      - Formal reasoning about engineering trade-offs
      - Technical debt quantification methods
      - Business impact analysis techniques
      - Evidence-based decision making
      - Mathematical proof construction for business logic

      ## Success Criteria

      - Formal proof of your reasoning using Lean4
      - Quantified business impact assessment
      - Resource allocation strategy with confidence intervals
      - Measurable quality improvement plan
      """,
      difficulty: :advanced,
      estimated_duration: 90,
      lab_type: "lean4",
      lab_config: %{
        timeout_ms: 5_400_000,
        classification_level: "internal",
        formal_constraints: %{
          quality_threshold: 75,
          velocity_target: 1.2,
          business_risk_tolerance: 0.1
        },
        proof_requirements: [
          "quality_velocity_relationship",
          "business_impact_bounds",
          "resource_allocation_optimality"
        ]
      },
      learning_objectives: [
        "Master formal reasoning about trade-offs",
        "Learn quantitative quality assessment",
        "Practice business impact analysis",
        "Develop mathematical proof skills"
      ],
      prerequisites: ["basic-lean4", "engineering-fundamentals"],
      tags: ["engineering", "quality", "tradeoffs", "decision-making", "formal-methods"],
      evidence_types: ["formal_proof", "quantitative_analysis", "business_impact"],
      success_criteria: %{
        formal_proof_complete: true,
        quantified_impact_provided: true,
        resource_strategy_defined: true,
        confidence_bounds_calculated: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug(_unknown_slug) do
    {:error, :not_found}
  end
end
