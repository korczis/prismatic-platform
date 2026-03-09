defmodule PrismaticAcademy.Topics.OSINTSignalSynthesis do
  @moduledoc """
  OSINT Signal Synthesis under Uncertainty - Advanced Intelligence Analysis

  This topic teaches learners how to synthesize intelligence from multiple,
  potentially conflicting sources while maintaining appropriate confidence levels
  and uncertainty assessment.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: WHOIS analysis, signal correlation experiments
  - **Glossary**: Signal synthesis, uncertainty management, OSINT fundamentals
  - **Related Topics**: Social media OSINT, threat hunting, formal verification

  ## Interactive Components

  - Real-time confidence tracking
  - Signal correlation matrix
  - Source reliability assessment
  - Evidence synthesis dashboard
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "osint-signal-synthesis",
    title: "OSINT Signal Synthesis under Uncertainty",
    description:
      "Master the art of correlating intelligence signals when sources conflict and evidence is incomplete. Learn to navigate uncertainty while building defensible assessments.",
    category: :osint,
    difficulty: :intermediate,
    estimated_duration: 45,
    lab_type: "playbook",
    interconnections: %{
      labs: [
        "whois-domain-analysis",
        "signal-correlation-matrix",
        "source-reliability-assessment",
        "confidence-tracking-experiment"
      ],
      glossary: [
        "signal-synthesis",
        "uncertainty-management",
        "osint-fundamentals",
        "source-reliability",
        "confidence-tracking",
        "evidence-correlation"
      ],
      related_topics: [
        "social-media-osint",
        "advanced-threat-hunting",
        "formal-security-proofs"
      ],
      prerequisites: [
        "basic-whois-analysis"
      ],
      dd_cases: [
        "person-investigation-conflicting-sources",
        "domain-threat-assessment",
        "multi-source-entity-correlation"
      ],
      dd_investigation_types: [
        :person_investigation,
        :domain_investigation,
        :threat_assessment
      ]
    },
    content_sections: [
      "scenario_overview",
      "signal_identification",
      "conflict_analysis",
      "synthesis_methodology",
      "confidence_assessment",
      "practical_exercises"
    ],
    learning_objectives: [
      "Master conflicting signal analysis techniques",
      "Develop systematic confidence tracking skills",
      "Practice evidence-based reasoning under uncertainty",
      "Learn advanced uncertainty management methods",
      "Build defensible intelligence assessments"
    ],
    evidence_types: [
      "signal_correlation",
      "confidence_assessment",
      "source_reliability_analysis",
      "synthesis_methodology"
    ],
    success_criteria: %{
      min_conflicts_identified: 3,
      min_confidence_entries: 5,
      evidence_quality_threshold: 0.7,
      final_assessment_required: true,
      methodology_documented: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      scenario_overview: %{
        title: "The Intelligence Challenge",
        content: """
        ## The Scenario

        You're investigating the suspicious domain `suspicious-domain.example` that has appeared
        in multiple threat intelligence feeds. However, your sources are providing conflicting information:

        ### Conflicting Intelligence Signals

        | Source | Assessment | Confidence | Notes |
        |--------|------------|------------|-------|
        | **WHOIS Analysis** | HIGH RISK | 85% | Recently registered, privacy protection |
        | **Social Signals** | LOW RISK | 70% | Referenced in legitimate security discussions |
        | **Technical Indicators** | MEDIUM RISK | 60% | Mixed SSL certificate patterns |
        | **Behavioral Analysis** | HIGH RISK | 90% | Unusual DNS resolution patterns |

        ### Your Mission

        Synthesize these conflicting signals into a coherent, defensible risk assessment
        while maintaining appropriate uncertainty levels.
        """,
        interactive_components: [
          "signal_matrix_visualization",
          "confidence_tracker"
        ]
      },
      signal_identification: %{
        title: "Signal Identification & Classification",
        content: """
        ## Understanding Intelligence Signals

        Not all intelligence signals are created equal. Learn to classify and evaluate:

        ### Signal Types

        1. **Primary Signals**: Direct observations from the target
        2. **Secondary Signals**: Reports from other analysts or systems
        3. **Tertiary Signals**: Community discussions and third-party assessments

        ### Signal Quality Indicators

        - **Freshness**: How recent is the information?
        - **Source Credibility**: Track record of the reporting source
        - **Collection Method**: How was the information gathered?
        - **Corroboration**: Is the signal supported by independent sources?

        ### Practical Exercise

        Classify the signals in our case study using the framework above.
        """,
        interactive_components: [
          "signal_classifier_tool",
          "quality_assessment_matrix"
        ]
      },
      conflict_analysis: %{
        title: "Conflict Analysis & Resolution",
        content: """
        ## When Sources Disagree

        Conflicting signals are the norm in intelligence work. Learn systematic approaches:

        ### Types of Conflicts

        1. **Direct Contradictions**: Sources making opposite claims
        2. **Scope Differences**: Sources analyzing different aspects
        3. **Temporal Misalignment**: Sources from different time periods
        4. **Methodology Variations**: Different collection or analysis methods

        ### Resolution Strategies

        - **Weight by Reliability**: Prioritize more credible sources
        - **Temporal Sequence**: Consider information chronology
        - **Cross-Validation**: Seek independent confirmation
        - **Uncertainty Acknowledgment**: Document unresolved conflicts

        ### Case Study Analysis

        In our domain investigation:
        - WHOIS vs. Social Signals: Direct contradiction on risk level
        - Technical vs. Behavioral: Different analytical focuses
        - Time-based factors: Some data may be outdated
        """,
        interactive_components: [
          "conflict_resolution_tree",
          "reliability_weighting_tool"
        ]
      },
      synthesis_methodology: %{
        title: "Intelligence Synthesis Methodology",
        content: """
        ## Systematic Synthesis Approach

        ### The GRACE Framework

        **G**ather all available signals
        **R**eliability assessment for each source
        **A**nalyze conflicts and contradictions
        **C**orrelate complementary information
        **E**valuate final assessment with confidence bounds

        ### Weighted Synthesis Model

        ```
        Final_Assessment = Σ(Signal_Value × Source_Weight × Temporal_Factor)
        Confidence = f(Source_Agreement, Historical_Accuracy, Sample_Size)
        ```

        ### Documentation Requirements

        - Source evaluation rationale
        - Conflict resolution decisions
        - Confidence calculation methodology
        - Alternative interpretations considered
        """,
        interactive_components: [
          "grace_framework_wizard",
          "synthesis_calculator",
          "methodology_documenter"
        ]
      },
      confidence_assessment: %{
        title: "Confidence Tracking & Uncertainty Management",
        content: """
        ## Quantifying Uncertainty

        ### Confidence Levels

        - **90-100%**: High confidence, multiple corroborating sources
        - **70-89%**: Moderate confidence, some source agreement
        - **50-69%**: Low confidence, significant uncertainty
        - **<50%**: Insufficient data, investigation required

        ### Factors Affecting Confidence

        1. **Source Reliability**: Track record and credibility
        2. **Source Independence**: Avoid echo chamber effects
        3. **Information Freshness**: Temporal relevance
        4. **Corroboration Level**: Multiple independent confirmations

        ### Dynamic Confidence Updates

        Confidence levels should evolve as new information becomes available.
        Maintain a confidence evolution timeline for each assessment.
        """,
        interactive_components: [
          "confidence_evolution_chart",
          "uncertainty_quantifier",
          "confidence_justification_tool"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Intelligence Synthesis",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: Source Reliability Matrix

        Evaluate each intelligence source using multiple criteria:
        - Historical accuracy rate
        - Collection methodology
        - Potential biases
        - Temporal relevance

        ### Exercise 2: Conflict Resolution Tree

        Map out the decision process for resolving each conflict:
        - Identify the specific disagreement
        - Evaluate potential causes
        - Choose resolution strategy
        - Document rationale

        ### Exercise 3: Final Synthesis

        Produce a comprehensive intelligence assessment including:
        - Risk level with confidence bounds
        - Key evidence supporting the assessment
        - Unresolved uncertainties and their impact
        - Recommended follow-up actions

        ### Success Metrics

        Your synthesis will be evaluated on:
        - Logical consistency
        - Appropriate uncertainty handling
        - Clear documentation of methodology
        - Defensible conclusions
        """,
        interactive_components: [
          "synthesis_workspace",
          "assessment_validator",
          "peer_review_system"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "signal-classification",
        title: "Signal Classification Exercise",
        description: "Classify intelligence signals by type, quality, and reliability",
        type: "interactive",
        estimated_duration: 10,
        success_criteria: %{
          signals_classified: 5,
          accuracy_threshold: 0.8
        }
      },
      %{
        id: "conflict-resolution",
        title: "Conflict Resolution Challenge",
        description: "Resolve conflicts between contradicting intelligence sources",
        type: "decision_tree",
        estimated_duration: 15,
        success_criteria: %{
          conflicts_resolved: 3,
          methodology_documented: true
        }
      },
      %{
        id: "synthesis-assessment",
        title: "Complete Intelligence Synthesis",
        description: "Produce final assessment with confidence bounds and documentation",
        type: "synthesis",
        estimated_duration: 20,
        success_criteria: %{
          assessment_completed: true,
          confidence_documented: true,
          alternative_scenarios_considered: 2
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      signal_matrix_visualization: %{
        type: "alpine_component",
        component: "SignalMatrix",
        props: %{
          signals: ["whois", "social", "technical", "behavioral"],
          conflicts_highlighted: true,
          real_time_updates: true
        }
      },
      confidence_tracker: %{
        type: "liveview_component",
        component: "ConfidenceTracker",
        props: %{
          initial_confidence: 0.5,
          update_frequency: "real_time",
          evolution_chart: true
        }
      },
      grace_framework_wizard: %{
        type: "multi_step_component",
        component: "GraceFrameworkWizard",
        props: %{
          steps: ["gather", "reliability", "analyze", "correlate", "evaluate"],
          progress_tracking: true,
          methodology_export: true
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "methodology_assessment",
        title: "Synthesis Methodology Evaluation",
        type: "rubric",
        criteria: [
          %{
            aspect: "source_evaluation",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "conflict_resolution",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "confidence_tracking",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "documentation_quality",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          }
        ]
      },
      %{
        id: "practical_synthesis",
        title: "Practical Synthesis Challenge",
        type: "scenario_based",
        scenario: %{
          context: "Real-time intelligence analysis scenario",
          time_pressure: true,
          incomplete_information: true,
          stakeholder_pressure: "moderate"
        },
        evaluation: %{
          decision_quality: 0.4,
          process_adherence: 0.3,
          uncertainty_handling: 0.3
        }
      }
    ]
  end
end
