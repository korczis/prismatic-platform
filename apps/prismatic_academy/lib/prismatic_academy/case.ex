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
      # Beginner Cases
      %{
        slug: "basic-whois-analysis",
        title: "Basic WHOIS Domain Analysis",
        description:
          "Learn fundamental WHOIS data interpretation and domain reputation assessment techniques.",
        category: :osint,
        difficulty: :beginner,
        estimated_duration: 30,
        lab_type: "playbook",
        tags: ["osint", "whois", "domains", "beginner"]
      },
      %{
        slug: "intro-security-scanning",
        title: "Introduction to Security Scanning",
        description:
          "Learn basics of vulnerability scanning with practical examples and tool comparisons.",
        category: :security,
        difficulty: :beginner,
        estimated_duration: 25,
        lab_type: "blackboard",
        tags: ["security", "scanning", "vulnerabilities", "beginner"]
      },
      %{
        slug: "code-quality-basics",
        title: "Code Quality Fundamentals",
        description:
          "Understanding basic quality metrics, linting rules, and testing coverage principles.",
        category: :engineering,
        difficulty: :beginner,
        estimated_duration: 35,
        lab_type: "playbook",
        tags: ["quality", "testing", "metrics", "beginner"]
      },

      # Intermediate Cases (existing + new)
      %{
        slug: "osint-signal-synthesis",
        title: "OSINT Signal Synthesis under Uncertainty",
        description:
          "Learn to correlate intelligence signals when sources conflict and evidence is incomplete.",
        category: :osint,
        difficulty: :intermediate,
        estimated_duration: 45,
        lab_type: "playbook",
        tags: ["osint", "intelligence", "uncertainty", "correlation"]
      },
      %{
        slug: "security-assessment-partial-data",
        title: "Security Assessment with Partial Data",
        description: "Evaluate security posture when scan results conflict with manual analysis.",
        category: :security,
        difficulty: :intermediate,
        estimated_duration: 60,
        lab_type: "blackboard",
        tags: ["security", "assessment", "easm", "uncertainty"]
      },
      %{
        slug: "api-security-analysis",
        title: "API Security Analysis with OpenAPI Specs",
        description:
          "Analyze REST API security using OpenAPI specifications and automated testing tools.",
        category: :security,
        difficulty: :intermediate,
        estimated_duration: 55,
        lab_type: "blackboard",
        tags: ["api", "security", "openapi", "automation"]
      },
      %{
        slug: "social-media-osint",
        title: "Social Media Intelligence Gathering",
        description:
          "Extract and correlate intelligence from multiple social media platforms with privacy awareness.",
        category: :osint,
        difficulty: :intermediate,
        estimated_duration: 50,
        lab_type: "playbook",
        tags: ["osint", "social-media", "privacy", "correlation"]
      },
      %{
        slug: "compliance-framework-mapping",
        title: "Multi-Framework Compliance Mapping",
        description:
          "Map security controls across NIS2, ISO 27001, and NIST frameworks with gap analysis.",
        category: :compliance,
        difficulty: :intermediate,
        estimated_duration: 75,
        lab_type: "blackboard",
        tags: ["compliance", "frameworks", "nis2", "iso27001"]
      },

      # Advanced Cases
      %{
        slug: "quality-velocity-tradeoffs",
        title: "Quality Debt vs. Feature Velocity Trade-offs",
        description:
          "Navigate technical debt decisions under business pressure and user demands.",
        category: :engineering,
        difficulty: :advanced,
        estimated_duration: 90,
        lab_type: "lean4",
        tags: ["engineering", "quality", "tradeoffs", "decision-making"]
      },
      %{
        slug: "advanced-threat-hunting",
        title: "Advanced Persistent Threat (APT) Hunting",
        description:
          "Hunt sophisticated adversaries using behavioral analysis and machine learning techniques.",
        category: :security,
        difficulty: :advanced,
        estimated_duration: 120,
        lab_type: "playbook",
        tags: ["threat-hunting", "apt", "machine-learning", "behavioral-analysis"]
      },
      %{
        slug: "formal-security-proofs",
        title: "Formal Security Property Verification",
        description:
          "Use formal methods to prove security properties of cryptographic protocols and systems.",
        category: :security,
        difficulty: :advanced,
        estimated_duration: 150,
        lab_type: "lean4",
        tags: ["formal-methods", "cryptography", "verification", "security-proofs"]
      },
      %{
        slug: "distributed-system-analysis",
        title: "Distributed System Security Analysis",
        description:
          "Analyze security properties of distributed systems under network partitions and Byzantine faults.",
        category: :engineering,
        difficulty: :advanced,
        estimated_duration: 135,
        lab_type: "lean4",
        tags: ["distributed-systems", "byzantine-faults", "consensus", "formal-analysis"]
      },
      %{
        slug: "ai-adversarial-analysis",
        title: "AI Model Adversarial Attack Analysis",
        description:
          "Analyze adversarial attacks against machine learning models and develop defense strategies.",
        category: :ai,
        difficulty: :advanced,
        estimated_duration: 110,
        lab_type: "blackboard",
        tags: ["ai-security", "adversarial-attacks", "machine-learning", "defense"]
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
      category: :osint,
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
      category: :security,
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
      category: :engineering,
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

  def get_by_slug("basic-whois-analysis") do
    case_config = %{
      slug: "basic-whois-analysis",
      title: "Basic WHOIS Domain Analysis",
      category: :osint,
      description:
        "Learn fundamental WHOIS data interpretation and domain reputation assessment techniques.",
      narrative: """
      # Basic WHOIS Domain Analysis

      ## Scenario

      You're investigating a newly discovered domain `example-analysis.com` that appeared
      in your monitoring systems. Your task is to gather basic intelligence using WHOIS data.

      ## Your Challenge

      Learn to extract and interpret key information from WHOIS records:

      1. **Registration details** - Who, when, where was the domain registered?
      2. **DNS infrastructure** - What nameservers and hosting providers are used?
      3. **Historical patterns** - Has registration information changed recently?
      4. **Reputation signals** - Does the domain show suspicious patterns?

      ## What You'll Learn

      - WHOIS data structure and interpretation
      - Domain reputation assessment techniques
      - DNS infrastructure analysis
      - Registration pattern recognition

      ## Success Criteria

      - Extract complete WHOIS information
      - Assess domain reputation score
      - Identify potential risk indicators
      - Document findings with confidence levels
      """,
      difficulty: :beginner,
      estimated_duration: 30,
      lab_type: "playbook",
      lab_config: %{
        timeout_ms: 2_700_000,
        classification_level: "public"
      },
      learning_objectives: [
        "Master WHOIS data interpretation",
        "Learn domain reputation techniques",
        "Understand DNS infrastructure",
        "Practice evidence documentation"
      ],
      prerequisites: [],
      tags: ["osint", "whois", "domains", "beginner"],
      evidence_types: ["whois_analysis", "reputation_assessment"],
      success_criteria: %{
        whois_extraction_complete: true,
        reputation_score_provided: true,
        risk_indicators_identified: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("intro-security-scanning") do
    case_config = %{
      slug: "intro-security-scanning",
      title: "Introduction to Security Scanning",
      category: :security,
      description:
        "Learn basics of vulnerability scanning with practical examples and tool comparisons.",
      narrative: """
      # Introduction to Security Scanning

      ## Scenario

      You're conducting your first security assessment of a web application.
      Multiple scanning tools are available, each with different strengths and weaknesses.

      ## Your Challenge

      Learn to use and compare different security scanning approaches:

      1. **Automated scanners** - Understand tool capabilities and limitations
      2. **Manual verification** - Learn when and how to verify findings
      3. **False positive identification** - Distinguish real issues from noise
      4. **Risk prioritization** - Rank findings by actual business impact

      ## What You'll Learn

      - Security scanner tool comparison
      - Manual verification techniques
      - False positive identification
      - Risk-based vulnerability prioritization

      ## Success Criteria

      - Run multiple scanning tools successfully
      - Verify at least 3 findings manually
      - Identify and dismiss false positives
      - Create prioritized vulnerability report
      """,
      difficulty: :beginner,
      estimated_duration: 25,
      lab_type: "blackboard",
      lab_config: %{
        timeout_ms: 2_400_000,
        classification_level: "public"
      },
      learning_objectives: [
        "Master security scanning basics",
        "Learn tool comparison methods",
        "Practice manual verification",
        "Develop risk prioritization skills"
      ],
      prerequisites: [],
      tags: ["security", "scanning", "vulnerabilities", "beginner"],
      evidence_types: ["scan_results", "manual_verification", "risk_assessment"],
      success_criteria: %{
        multiple_scans_completed: true,
        manual_verification_done: true,
        false_positives_identified: true,
        risk_prioritization_complete: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("code-quality-basics") do
    case_config = %{
      slug: "code-quality-basics",
      title: "Code Quality Fundamentals",
      category: :engineering,
      description:
        "Understanding basic quality metrics, linting rules, and testing coverage principles.",
      narrative: """
      # Code Quality Fundamentals

      ## Scenario

      You're joining a development team and need to understand their quality standards.
      The codebase has various quality tools and metrics that you must learn to interpret.

      ## Your Challenge

      Master the fundamentals of code quality assessment:

      1. **Quality metrics** - Understand complexity, coverage, and maintainability scores
      2. **Linting rules** - Learn to interpret and fix static analysis findings
      3. **Test coverage** - Analyze coverage reports and identify gaps
      4. **Quality gates** - Understand pass/fail criteria for deployments

      ## What You'll Learn

      - Quality metric interpretation
      - Static analysis tool usage
      - Test coverage analysis
      - Quality gate configuration

      ## Success Criteria

      - Analyze quality metrics for sample code
      - Fix linting violations
      - Improve test coverage above threshold
      - Configure quality gate rules
      """,
      difficulty: :beginner,
      estimated_duration: 35,
      lab_type: "playbook",
      lab_config: %{
        timeout_ms: 3_000_000,
        classification_level: "public"
      },
      learning_objectives: [
        "Master quality metrics interpretation",
        "Learn static analysis usage",
        "Practice test coverage improvement",
        "Understand quality gate principles"
      ],
      prerequisites: ["basic-programming"],
      tags: ["quality", "testing", "metrics", "beginner"],
      evidence_types: ["quality_analysis", "coverage_improvement", "linting_fixes"],
      success_criteria: %{
        metrics_analyzed: true,
        linting_violations_fixed: true,
        coverage_threshold_met: true,
        quality_gates_configured: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("api-security-analysis") do
    case_config = %{
      slug: "api-security-analysis",
      title: "API Security Analysis with OpenAPI Specs",
      category: :security,
      description:
        "Analyze REST API security using OpenAPI specifications and automated testing tools.",
      narrative: """
      # API Security Analysis with OpenAPI Specs

      ## Scenario

      You're tasked with security assessment of a REST API documented with OpenAPI 3.0.
      The API handles sensitive user data and financial transactions.

      ## Your Challenge

      Conduct comprehensive API security analysis:

      1. **Specification analysis** - Review OpenAPI spec for security gaps
      2. **Authentication testing** - Verify auth mechanisms and session handling
      3. **Authorization testing** - Test access controls and privilege escalation
      4. **Input validation** - Find injection vulnerabilities and data validation issues
      5. **Rate limiting** - Test DoS protection and abuse prevention

      ## What You'll Learn

      - OpenAPI specification security review
      - API authentication and authorization testing
      - Automated API security testing tools
      - REST API vulnerability patterns

      ## Success Criteria

      - Complete OpenAPI security review
      - Test all authentication mechanisms
      - Verify authorization controls
      - Identify input validation gaps
      - Document rate limiting effectiveness
      """,
      difficulty: :intermediate,
      estimated_duration: 55,
      lab_type: "blackboard",
      lab_config: %{
        timeout_ms: 4_800_000,
        classification_level: "public"
      },
      learning_objectives: [
        "Master OpenAPI security analysis",
        "Learn API authentication testing",
        "Practice authorization verification",
        "Develop input validation skills"
      ],
      prerequisites: ["basic-security-knowledge", "rest-api-fundamentals"],
      tags: ["api", "security", "openapi", "automation"],
      evidence_types: ["spec_analysis", "auth_testing", "input_validation"],
      success_criteria: %{
        spec_review_complete: true,
        auth_mechanisms_tested: true,
        authorization_verified: true,
        input_validation_tested: true,
        rate_limiting_assessed: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("social-media-osint") do
    case_config = %{
      slug: "social-media-osint",
      title: "Social Media Intelligence Gathering",
      category: :osint,
      description:
        "Extract and correlate intelligence from multiple social media platforms with privacy awareness.",
      narrative: """
      # Social Media Intelligence Gathering

      ## Scenario

      You're investigating a potential insider threat. The subject has presence
      across multiple social media platforms with varying privacy settings.

      ## Your Challenge

      Conduct ethical social media intelligence gathering:

      1. **Platform reconnaissance** - Map subject's digital footprint across platforms
      2. **Content analysis** - Extract relevant intelligence while respecting privacy
      3. **Network analysis** - Identify connections and influence patterns
      4. **Timeline construction** - Build chronological activity timeline
      5. **Correlation analysis** - Cross-reference information across sources

      ## What You'll Learn

      - Ethical OSINT collection techniques
      - Multi-platform intelligence correlation
      - Social network analysis methods
      - Privacy-aware investigation practices

      ## Success Criteria

      - Map complete digital footprint
      - Extract intelligence ethically
      - Build comprehensive timeline
      - Identify key network connections
      - Correlate information across platforms
      """,
      difficulty: :intermediate,
      estimated_duration: 50,
      lab_type: "playbook",
      lab_config: %{
        timeout_ms: 4_200_000,
        classification_level: "public"
      },
      learning_objectives: [
        "Master ethical OSINT techniques",
        "Learn multi-platform correlation",
        "Practice network analysis",
        "Develop privacy awareness"
      ],
      prerequisites: ["osint-fundamentals"],
      tags: ["osint", "social-media", "privacy", "correlation"],
      evidence_types: ["platform_mapping", "content_analysis", "network_analysis"],
      success_criteria: %{
        digital_footprint_mapped: true,
        ethical_collection_maintained: true,
        timeline_constructed: true,
        network_analyzed: true,
        correlation_complete: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("compliance-framework-mapping") do
    case_config = %{
      slug: "compliance-framework-mapping",
      title: "Multi-Framework Compliance Mapping",
      category: :compliance,
      description:
        "Map security controls across NIS2, ISO 27001, and NIST frameworks with gap analysis.",
      narrative: """
      # Multi-Framework Compliance Mapping

      ## Scenario

      Your organization must comply with multiple regulatory frameworks simultaneously:
      NIS2 (EU), ISO 27001 (International), and NIST Cybersecurity Framework (US).

      ## Your Challenge

      Create unified compliance mapping strategy:

      1. **Framework analysis** - Understand requirements across all frameworks
      2. **Control mapping** - Identify overlapping and unique controls
      3. **Gap analysis** - Find areas lacking coverage
      4. **Implementation planning** - Prioritize controls by impact and effort
      5. **Compliance reporting** - Design unified reporting structure

      ## What You'll Learn

      - Multi-framework compliance strategies
      - Control mapping methodologies
      - Gap analysis techniques
      - Compliance reporting best practices

      ## Success Criteria

      - Complete framework requirement analysis
      - Create comprehensive control mapping
      - Identify all compliance gaps
      - Develop implementation roadmap
      - Design unified reporting structure
      """,
      difficulty: :intermediate,
      estimated_duration: 75,
      lab_type: "blackboard",
      lab_config: %{
        timeout_ms: 5_400_000,
        classification_level: "internal"
      },
      learning_objectives: [
        "Master multi-framework compliance",
        "Learn control mapping techniques",
        "Practice gap analysis",
        "Develop implementation strategies"
      ],
      prerequisites: ["compliance-fundamentals"],
      tags: ["compliance", "frameworks", "nis2", "iso27001"],
      evidence_types: ["framework_analysis", "control_mapping", "gap_analysis"],
      success_criteria: %{
        framework_analysis_complete: true,
        control_mapping_done: true,
        gaps_identified: true,
        implementation_plan_ready: true,
        reporting_structure_designed: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("advanced-threat-hunting") do
    case_config = %{
      slug: "advanced-threat-hunting",
      title: "Advanced Persistent Threat (APT) Hunting",
      category: :security,
      description:
        "Hunt sophisticated adversaries using behavioral analysis and machine learning techniques.",
      narrative: """
      # Advanced Persistent Threat (APT) Hunting

      ## Scenario

      Your organization has indicators suggesting APT presence in the network.
      Traditional signature-based detection has failed to identify the adversary.

      ## Your Challenge

      Hunt sophisticated adversaries using advanced techniques:

      1. **Behavioral analysis** - Identify anomalous patterns in normal operations
      2. **Machine learning detection** - Use ML models to find subtle indicators
      3. **Threat modeling** - Model adversary tactics, techniques, and procedures
      4. **IOC development** - Create custom indicators of compromise
      5. **Attribution analysis** - Attempt adversary attribution using TTPs

      ## What You'll Learn

      - Advanced threat hunting methodologies
      - Machine learning for security analysis
      - Behavioral anomaly detection
      - APT attribution techniques

      ## Success Criteria

      - Identify behavioral anomalies
      - Deploy ML detection models
      - Develop custom IOCs
      - Complete TTP analysis
      - Provide attribution assessment
      """,
      difficulty: :advanced,
      estimated_duration: 120,
      lab_type: "playbook",
      lab_config: %{
        timeout_ms: 7_200_000,
        classification_level: "internal"
      },
      learning_objectives: [
        "Master advanced threat hunting",
        "Learn ML-based detection",
        "Practice behavioral analysis",
        "Develop attribution skills"
      ],
      prerequisites: ["threat-hunting-basics", "machine-learning-fundamentals"],
      tags: ["threat-hunting", "apt", "machine-learning", "behavioral-analysis"],
      evidence_types: ["behavioral_analysis", "ml_detection", "ttp_analysis"],
      success_criteria: %{
        anomalies_identified: true,
        ml_models_deployed: true,
        custom_iocs_created: true,
        ttp_analysis_complete: true,
        attribution_assessed: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("formal-security-proofs") do
    case_config = %{
      slug: "formal-security-proofs",
      title: "Formal Security Property Verification",
      category: :security,
      description:
        "Use formal methods to prove security properties of cryptographic protocols and systems.",
      narrative: """
      # Formal Security Property Verification

      ## Scenario

      Your team is implementing a new cryptographic protocol for secure communications.
      You must formally prove that the protocol maintains confidentiality and authenticity.

      ## Your Challenge

      Use formal methods to prove security properties:

      1. **Protocol modeling** - Model the cryptographic protocol in Lean4
      2. **Security properties** - Define confidentiality, authenticity, and integrity formally
      3. **Adversary modeling** - Model realistic adversary capabilities
      4. **Proof construction** - Prove security properties hold under adversary model
      5. **Verification** - Verify proofs are complete and correct

      ## What You'll Learn

      - Formal cryptographic protocol modeling
      - Security property formalization
      - Adversary capability modeling
      - Mathematical proof construction in Lean4

      ## Success Criteria

      - Complete protocol model in Lean4
      - Formally define all security properties
      - Model adversary capabilities
      - Construct complete security proofs
      - Verify proof correctness
      """,
      difficulty: :advanced,
      estimated_duration: 150,
      lab_type: "lean4",
      lab_config: %{
        timeout_ms: 9_000_000,
        classification_level: "internal"
      },
      learning_objectives: [
        "Master formal protocol modeling",
        "Learn security property formalization",
        "Practice proof construction",
        "Develop verification skills"
      ],
      prerequisites: ["formal-methods-basics", "cryptography-fundamentals", "lean4-intermediate"],
      tags: ["formal-methods", "cryptography", "verification", "security-proofs"],
      evidence_types: ["protocol_model", "security_proofs", "verification_results"],
      success_criteria: %{
        protocol_modeled: true,
        properties_defined: true,
        adversary_modeled: true,
        proofs_constructed: true,
        verification_complete: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("distributed-system-analysis") do
    case_config = %{
      slug: "distributed-system-analysis",
      title: "Distributed System Security Analysis",
      category: :engineering,
      description:
        "Analyze security properties of distributed systems under network partitions and Byzantine faults.",
      narrative: """
      # Distributed System Security Analysis

      ## Scenario

      Your organization operates a distributed blockchain system that must maintain
      security properties even when some nodes are compromised or network partitions occur.

      ## Your Challenge

      Formally analyze distributed system security:

      1. **System modeling** - Model the distributed system with all components
      2. **Fault modeling** - Model Byzantine failures and network partitions
      3. **Security invariants** - Define security properties that must hold
      4. **Consensus analysis** - Analyze consensus algorithm security properties
      5. **Formal verification** - Prove system maintains security under faults

      ## What You'll Learn

      - Distributed system formal modeling
      - Byzantine fault tolerance analysis
      - Consensus algorithm verification
      - Network partition tolerance proofs

      ## Success Criteria

      - Complete distributed system model
      - Model all failure scenarios
      - Define security invariants
      - Prove consensus security
      - Verify fault tolerance properties
      """,
      difficulty: :advanced,
      estimated_duration: 135,
      lab_type: "lean4",
      lab_config: %{
        timeout_ms: 8_100_000,
        classification_level: "internal"
      },
      learning_objectives: [
        "Master distributed system modeling",
        "Learn Byzantine fault analysis",
        "Practice consensus verification",
        "Develop partition tolerance proofs"
      ],
      prerequisites: [
        "distributed-systems-fundamentals",
        "formal-methods-advanced",
        "lean4-advanced"
      ],
      tags: ["distributed-systems", "byzantine-faults", "consensus", "formal-analysis"],
      evidence_types: ["system_model", "fault_analysis", "consensus_proofs"],
      success_criteria: %{
        system_modeled: true,
        faults_analyzed: true,
        invariants_defined: true,
        consensus_verified: true,
        tolerance_proven: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug("ai-adversarial-analysis") do
    case_config = %{
      slug: "ai-adversarial-analysis",
      title: "AI Model Adversarial Attack Analysis",
      category: :ai,
      description:
        "Analyze adversarial attacks against machine learning models and develop defense strategies.",
      narrative: """
      # AI Model Adversarial Attack Analysis

      ## Scenario

      Your organization has deployed machine learning models for critical decision-making.
      Recent research shows these models may be vulnerable to adversarial attacks.

      ## Your Challenge

      Analyze and defend against adversarial attacks:

      1. **Attack modeling** - Understand different types of adversarial attacks
      2. **Vulnerability assessment** - Test model robustness against attacks
      3. **Defense development** - Implement defense mechanisms
      4. **Robustness verification** - Formally verify defense effectiveness
      5. **Monitoring deployment** - Deploy attack detection systems

      ## What You'll Learn

      - Adversarial attack taxonomy and methods
      - ML model vulnerability assessment
      - Adversarial defense techniques
      - Robustness verification methods

      ## Success Criteria

      - Classify different attack types
      - Assess model vulnerabilities
      - Implement defense mechanisms
      - Verify robustness improvements
      - Deploy attack monitoring
      """,
      difficulty: :advanced,
      estimated_duration: 110,
      lab_type: "blackboard",
      lab_config: %{
        timeout_ms: 6_600_000,
        classification_level: "internal"
      },
      learning_objectives: [
        "Master adversarial attack analysis",
        "Learn vulnerability assessment",
        "Practice defense implementation",
        "Develop monitoring systems"
      ],
      prerequisites: ["machine-learning-fundamentals", "security-analysis-basics"],
      tags: ["ai-security", "adversarial-attacks", "machine-learning", "defense"],
      evidence_types: ["attack_analysis", "vulnerability_assessment", "defense_implementation"],
      success_criteria: %{
        attacks_classified: true,
        vulnerabilities_assessed: true,
        defenses_implemented: true,
        robustness_verified: true,
        monitoring_deployed: true
      }
    }

    {:ok, case_config}
  end

  def get_by_slug(_unknown_slug) do
    {:error, :not_found}
  end

  @doc """
  List cases with filtering, sorting, and pagination.
  """
  @spec list_filtered(map()) :: {:ok, map()}
  def list_filtered(options \\ %{}) do
    {:ok, all_cases} = list_all()

    # Apply filters
    filtered_cases =
      all_cases
      |> filter_by_search(Map.get(options, :search))
      |> filter_by_difficulty(Map.get(options, :difficulty))
      |> filter_by_lab_type(Map.get(options, :lab_type))
      |> filter_by_duration_range(Map.get(options, :duration_range))
      |> filter_by_tags(Map.get(options, :tags))

    # Apply sorting
    sorted_cases =
      sort_cases(filtered_cases, Map.get(options, :sort_by), Map.get(options, :sort_order, "asc"))

    # Apply pagination
    page = Map.get(options, :page, 1)
    per_page = Map.get(options, :per_page, 20)
    total_count = length(sorted_cases)
    total_pages = max(1, ceil(total_count / per_page))

    paginated_cases = paginate_cases(sorted_cases, page, per_page)

    result = %{
      cases: paginated_cases,
      pagination: %{
        page: page,
        per_page: per_page,
        total_count: total_count,
        total_pages: total_pages,
        has_next: page < total_pages,
        has_prev: page > 1
      },
      filters_applied: options
    }

    {:ok, result}
  end

  @doc """
  Search cases by query string.
  """
  @spec search(String.t()) :: {:ok, [map()]}
  def search(query) when is_binary(query) do
    {:ok, all_cases} = list_all()

    query_lower = String.downcase(query)

    matching_cases =
      Enum.filter(all_cases, fn case_item ->
        searchable_text =
          [
            case_item.title,
            case_item.description,
            Enum.join(case_item.tags, " ")
          ]
          |> Enum.join(" ")
          |> String.downcase()

        String.contains?(searchable_text, query_lower)
      end)

    {:ok, matching_cases}
  end

  @doc """
  Get available filter options.
  """
  @spec get_filter_options() :: {:ok, map()}
  def get_filter_options do
    {:ok, all_cases} = list_all()

    difficulties =
      all_cases
      |> Enum.map(& &1.difficulty)
      |> Enum.uniq()
      |> Enum.sort()

    lab_types =
      all_cases
      |> Enum.map(& &1.lab_type)
      |> Enum.uniq()
      |> Enum.sort()

    all_tags =
      all_cases
      |> Enum.flat_map(& &1.tags)
      |> Enum.uniq()
      |> Enum.sort()

    duration_ranges = [
      %{label: "Short (< 60 min)", value: "short", min: 0, max: 59},
      %{label: "Medium (60-120 min)", value: "medium", min: 60, max: 120},
      %{label: "Long (> 120 min)", value: "long", min: 121, max: 999}
    ]

    {:ok,
     %{
       difficulties: Enum.map(difficulties, &Atom.to_string/1),
       lab_types: lab_types,
       tags: all_tags,
       duration_ranges: duration_ranges
     }}
  end

  @doc """
  Get case statistics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    {:ok, all_cases} = list_all()

    total_cases = length(all_cases)

    difficulty_distribution =
      all_cases
      |> Enum.group_by(& &1.difficulty)
      |> Enum.map(fn {difficulty, cases} ->
        {Atom.to_string(difficulty), length(cases)}
      end)
      |> Enum.into(%{})

    lab_type_distribution =
      all_cases
      |> Enum.group_by(& &1.lab_type)
      |> Enum.map(fn {lab_type, cases} ->
        {lab_type, length(cases)}
      end)
      |> Enum.into(%{})

    avg_duration =
      all_cases
      |> Enum.map(& &1.estimated_duration)
      |> Enum.sum()
      |> div(max(total_cases, 1))

    {:ok,
     %{
       total_cases: total_cases,
       difficulty_distribution: difficulty_distribution,
       lab_type_distribution: lab_type_distribution,
       average_duration: avg_duration,
       total_duration: Enum.sum(Enum.map(all_cases, & &1.estimated_duration))
     }}
  end

  # Private helper functions

  defp filter_by_search(cases, nil), do: cases
  defp filter_by_search(cases, ""), do: cases

  defp filter_by_search(cases, query) do
    query_lower = String.downcase(query)

    Enum.filter(cases, fn case_item ->
      searchable_text =
        [
          case_item.title,
          case_item.description,
          Enum.join(case_item.tags, " ")
        ]
        |> Enum.join(" ")
        |> String.downcase()

      String.contains?(searchable_text, query_lower)
    end)
  end

  defp filter_by_difficulty(cases, nil), do: cases
  defp filter_by_difficulty(cases, "all"), do: cases

  defp filter_by_difficulty(cases, difficulty) when is_binary(difficulty) do
    difficulty_atom = String.to_existing_atom(difficulty)
    Enum.filter(cases, &(&1.difficulty == difficulty_atom))
  rescue
    # Invalid difficulty, return all
    ArgumentError -> cases
  end

  defp filter_by_lab_type(cases, nil), do: cases
  defp filter_by_lab_type(cases, "all"), do: cases

  defp filter_by_lab_type(cases, lab_type) when is_binary(lab_type) do
    Enum.filter(cases, &(&1.lab_type == lab_type))
  end

  defp filter_by_duration_range(cases, nil), do: cases
  defp filter_by_duration_range(cases, "all"), do: cases

  defp filter_by_duration_range(cases, "short") do
    Enum.filter(cases, &(&1.estimated_duration < 60))
  end

  defp filter_by_duration_range(cases, "medium") do
    Enum.filter(cases, &(&1.estimated_duration >= 60 and &1.estimated_duration <= 120))
  end

  defp filter_by_duration_range(cases, "long") do
    Enum.filter(cases, &(&1.estimated_duration > 120))
  end

  defp filter_by_tags(cases, nil), do: cases
  defp filter_by_tags(cases, []), do: cases

  defp filter_by_tags(cases, tags) when is_list(tags) do
    Enum.filter(cases, fn case_item ->
      # Check if case has any of the specified tags
      Enum.any?(tags, fn tag -> tag in case_item.tags end)
    end)
  end

  defp sort_cases(cases, nil, _order), do: cases

  defp sort_cases(cases, "title", "asc") do
    Enum.sort_by(cases, & &1.title)
  end

  defp sort_cases(cases, "title", "desc") do
    Enum.sort_by(cases, & &1.title, :desc)
  end

  defp sort_cases(cases, "difficulty", "asc") do
    difficulty_order = %{beginner: 1, intermediate: 2, advanced: 3}
    Enum.sort_by(cases, &Map.get(difficulty_order, &1.difficulty, 99))
  end

  defp sort_cases(cases, "difficulty", "desc") do
    difficulty_order = %{beginner: 1, intermediate: 2, advanced: 3}
    Enum.sort_by(cases, &Map.get(difficulty_order, &1.difficulty, 99), :desc)
  end

  defp sort_cases(cases, "duration", "asc") do
    Enum.sort_by(cases, & &1.estimated_duration)
  end

  defp sort_cases(cases, "duration", "desc") do
    Enum.sort_by(cases, & &1.estimated_duration, :desc)
  end

  defp sort_cases(cases, _sort_by, _order), do: cases

  defp paginate_cases(cases, page, per_page) do
    start_index = (page - 1) * per_page
    Enum.slice(cases, start_index, per_page)
  end
end
