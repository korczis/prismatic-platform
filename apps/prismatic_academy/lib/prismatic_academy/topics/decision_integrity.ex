defmodule PrismaticAcademy.Topics.DecisionIntegrity do
  @moduledoc """
  Decision Integrity & Stability Analysis

  Teaches learners to analyze decision robustness near thresholds,
  quantify decision margins, and detect potential instabilities in
  model predictions for safety-critical applications.
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "decision-integrity",
    title: "Decision Integrity & Stability Analysis",
    description:
      "Analyze the robustness and stability of model decisions near thresholds. Learn to quantify decision margins, detect fragile predictions, and build confidence in automated decision-making.",
    category: :engineering,
    difficulty: :intermediate,
    estimated_duration: 75,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "threshold-stability-lab",
        "margin-analysis-lab",
        "batch-stability-lab",
        "decision-boundary-lab"
      ],
      glossary: [
        "decision-margin",
        "threshold-stability",
        "decision-boundary",
        "confidence-band",
        "unstable-prediction",
        "stability-score"
      ],
      related_topics: [
        "probability-calibration",
        "uncertainty-quantification",
        "multi-criteria-aggregation"
      ],
      prerequisites: [
        "probability-calibration"
      ]
    },
    content_sections: [
      "stability_foundations",
      "threshold_analysis",
      "margin_metrics",
      "batch_analysis",
      "safety_critical",
      "practical_exercises"
    ],
    learning_objectives: [
      "Understand why decision stability matters for production systems",
      "Compute threshold stability scores for individual predictions",
      "Analyze decision margins and confidence bands",
      "Perform batch stability analysis across prediction sets",
      "Design safety protocols for unstable predictions"
    ],
    evidence_types: [
      "stability_computation",
      "margin_analysis",
      "batch_assessment",
      "safety_protocol_design"
    ],
    success_criteria: %{
      stability_computed: true,
      margins_analyzed: true,
      batch_assessment_completed: true,
      safety_protocol_designed: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      stability_foundations: %{
        title: "Why Decision Stability Matters",
        content: """
        ## The Threshold Problem

        Most automated decisions use a threshold: score > T means positive.
        But what happens near the threshold?

        ```
        Score = 0.501, Threshold = 0.500 → APPROVED
        Score = 0.499, Threshold = 0.500 → DENIED

        These nearly identical scores produce opposite decisions.
        A tiny perturbation flips the outcome.
        ```

        ### Real-World Impact

        | Domain | Consequence of Instability |
        |--------|---------------------------|
        | **Credit scoring** | Loan approval fluctuates with minor data updates |
        | **Medical diagnosis** | Treatment recommendation changes on repeated tests |
        | **Criminal justice** | Risk assessment varies with minor input differences |
        | **Autonomous vehicles** | Steering decision oscillates near boundaries |

        ### Stability Score

        ```
        S = 1 - exp(-|score - threshold| / scale)

        Properties:
        • S = 0 when score = threshold (maximum uncertainty)
        • S → 1 as distance from threshold increases
        • Scale parameter controls transition sharpness
        ```

        ```elixir
        {:ok, stability} = PrismaticAlgorithms.Integrity.threshold_stability(0.55, 0.5)
        # stability ≈ 0.39 (moderate - somewhat close to threshold)

        {:ok, stability} = PrismaticAlgorithms.Integrity.threshold_stability(0.9, 0.5)
        # stability ≈ 0.98 (high - far from threshold)
        ```
        """,
        interactive_components: [
          "stability_score_explorer"
        ]
      },
      threshold_analysis: %{
        title: "Threshold Stability Analysis",
        content: """
        ## Detailed Stability Assessment

        ### Stability Result Components

        ```elixir
        {:ok, result} = PrismaticAlgorithms.Integrity.analyze_stability(score, threshold)

        result = %{
          stability: 0.39,           # Overall stability score [0, 1]
          margin: 0.05,              # Signed distance to threshold
          side: :above,              # Which side of threshold
          confidence_band: {0.48, 0.62}  # Uncertainty range
        }
        ```

        ### Interpreting Stability Scores

        | Range | Category | Recommendation |
        |-------|----------|----------------|
        | **0.0 - 0.2** | Unstable | Human review required |
        | **0.2 - 0.5** | Marginal | Flag for monitoring |
        | **0.5 - 0.8** | Stable | Standard processing |
        | **0.8 - 1.0** | Very stable | High confidence decision |

        ### Confidence Bands

        The confidence band accounts for prediction uncertainty:
        ```
        Lower = score - uncertainty_estimate
        Upper = score + uncertainty_estimate

        If band crosses threshold → decision may flip under uncertainty
        ```

        ### Scale Parameter Selection

        The scale parameter controls how quickly stability increases with distance:
        - **Small scale (0.01)**: Only very close to threshold is unstable
        - **Default scale (0.1)**: Moderate sensitivity zone
        - **Large scale (1.0)**: Wide region of instability flagging
        """,
        interactive_components: [
          "threshold_analysis_tool",
          "scale_parameter_explorer"
        ]
      },
      margin_metrics: %{
        title: "Decision Margin Analysis",
        content: """
        ## Quantifying Decision Confidence

        ### Decision Margin

        ```
        Margin(x) = f(x) - T

        Positive margin → above threshold (positive class)
        Negative margin → below threshold (negative class)
        |Margin| → distance from decision boundary
        ```

        ### Margin-Based Metrics

        | Metric | Formula | Interpretation |
        |--------|---------|----------------|
        | **Mean margin** | E[|f(x) - T|] | Average decision confidence |
        | **Min margin** | min|f(x) - T| | Worst-case stability |
        | **Margin variance** | Var[f(x) - T] | Consistency of decisions |
        | **Sub-threshold fraction** | P(|margin| < ε) | Proportion of risky decisions |

        ### Sensitivity Near Threshold

        How much does the score change per unit input change?

        ```
        Threshold sensitivity: ∂f(x)/∂xᵢ evaluated near decision boundary

        High sensitivity + small margin = recipe for instability
        ```

        This connects to the Sensitivity Analysis module: features with high
        sensitivity near the threshold are the primary sources of decision
        instability.
        """,
        interactive_components: [
          "margin_distribution_chart"
        ]
      },
      batch_analysis: %{
        title: "Batch Stability Analysis",
        content: """
        ## Analyzing Prediction Sets

        ### Batch Stability Metrics

        ```elixir
        scores = Nx.tensor([0.45, 0.51, 0.78, 0.50, 0.92, 0.48])

        {:ok, batch_result} = PrismaticAlgorithms.Integrity.batch_stability(
          scores, 0.5, scale: 0.1
        )

        batch_result = %{
          mean_stability: 0.62,        # Average stability
          min_stability: 0.0,          # Worst case (score at threshold)
          max_stability: 0.99,         # Best case
          unstable_fraction: 0.33,     # Fraction below stability threshold
          stability_distribution: ...   # Full distribution
        }
        ```

        ### Monitoring Over Time

        Track batch stability metrics across deployment:
        ```
        Time series: [mean_stability_t1, mean_stability_t2, ...]

        Alert conditions:
        • mean_stability drops below 0.5
        • unstable_fraction exceeds 20%
        • min_stability reaches 0.0 frequently
        ```

        ### Segmented Analysis

        Break down stability by subgroups:
        - By feature segments (age groups, regions)
        - By prediction score bins
        - By model version

        Uneven stability across groups may indicate fairness issues.
        """,
        interactive_components: [
          "batch_stability_dashboard"
        ]
      },
      safety_critical: %{
        title: "Safety-Critical Decision Protocols",
        content: """
        ## Designing Safe Automated Decisions

        ### Three-Zone Decision Framework

        ```
        Zone 1 (Stable):    |margin| > δ_high    → Automated decision
        Zone 2 (Marginal):  δ_low < |margin| ≤ δ_high → Enhanced review
        Zone 3 (Unstable):  |margin| ≤ δ_low      → Human decision
        ```

        ### Safety Protocol Design

        | Risk Level | δ_low | δ_high | Automation Level |
        |------------|-------|--------|------------------|
        | **Low** (recommendations) | 0.01 | 0.05 | 95% automated |
        | **Medium** (credit) | 0.05 | 0.15 | 80% automated |
        | **High** (medical) | 0.10 | 0.25 | 60% automated |
        | **Critical** (safety) | 0.15 | 0.30 | 40% automated |

        ### Escalation Workflow

        ```
        1. Score prediction
        2. Compute stability score
        3. If stable: automated decision
        4. If marginal: enhanced monitoring + automated
        5. If unstable: route to human reviewer
        6. Log all decisions with stability context
        ```

        ### Regulatory Compliance

        Many regulations require explainability for automated decisions.
        Stability analysis provides:
        - **Evidence of robustness**: Stable decisions are defensible
        - **Audit trail**: Stability scores logged per decision
        - **Human oversight**: Unstable predictions routed to humans
        """,
        interactive_components: [
          "safety_protocol_designer"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Integrity Analysis",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: Single Prediction Stability

        Analyze stability for individual predictions:
        - Compute stability scores at various distances from threshold
        - Explore scale parameter effects
        - Identify the stability transition zone

        ### Exercise 2: Batch Analysis

        Evaluate stability across a prediction set:
        - Compute batch stability metrics
        - Identify the unstable prediction fraction
        - Segment analysis by feature groups

        ### Exercise 3: Safety Protocol Design

        Design a decision protocol for a specific application:
        - Choose appropriate δ_low and δ_high
        - Implement three-zone framework
        - Estimate automation rate and human review burden
        """,
        interactive_components: [
          "integrity_workspace"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "single-stability",
        title: "Single Prediction Stability Analysis",
        description: "Compute and interpret stability scores for individual predictions",
        type: "interactive",
        estimated_duration: 20,
        success_criteria: %{stability_computed: true, scale_explored: true}
      },
      %{
        id: "batch-stability",
        title: "Batch Stability Assessment",
        description: "Analyze stability metrics across a full prediction set",
        type: "interactive",
        estimated_duration: 25,
        success_criteria: %{batch_analyzed: true, unstable_identified: true}
      },
      %{
        id: "safety-protocol",
        title: "Safety Protocol Design",
        description: "Design a three-zone decision framework for a safety-critical application",
        type: "project",
        estimated_duration: 25,
        success_criteria: %{zones_defined: true, automation_rate_estimated: true}
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      stability_score_explorer: %{
        type: "alpine_component",
        component: "StabilityScoreExplorer",
        props: %{threshold_slider: true, score_slider: true, scale_selector: true}
      },
      batch_stability_dashboard: %{
        type: "liveview_component",
        component: "BatchStabilityDashboard",
        props: %{histogram_view: true, segmentation: true, time_series: true}
      },
      safety_protocol_designer: %{
        type: "multi_step_component",
        component: "SafetyProtocolDesigner",
        props: %{risk_levels: ["low", "medium", "high", "critical"], zone_builder: true}
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "integrity_mastery",
        title: "Decision Integrity Mastery",
        type: "rubric",
        criteria: [
          %{
            aspect: "stability_understanding",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{aspect: "margin_analysis", weight: 0.25, levels: ["novice", "proficient", "expert"]},
          %{aspect: "batch_assessment", weight: 0.25, levels: ["novice", "proficient", "expert"]},
          %{aspect: "safety_design", weight: 0.25, levels: ["novice", "proficient", "expert"]}
        ]
      }
    ]
  end
end
