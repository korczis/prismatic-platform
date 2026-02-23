defmodule PrismaticAcademy.Topics.DistributionDriftDetection do
  @moduledoc """
  Distribution Drift Detection - ML Model Monitoring

  Teaches learners to detect and monitor data and model drift using PSI,
  KL divergence, Jensen-Shannon divergence, temporal decay weighting,
  and rolling window analysis for production ML monitoring.
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "distribution-drift-detection",
    title: "Distribution Drift Detection for ML Monitoring",
    description:
      "Master distribution drift detection for production ML monitoring. Learn PSI, KL divergence, Jensen-Shannon divergence, temporal decay weighting, and rolling window analysis to detect when models degrade.",
    category: :ai,
    difficulty: :intermediate,
    estimated_duration: 75,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "psi-computation-lab",
        "divergence-comparison-lab",
        "rolling-drift-monitor-lab",
        "temporal-weighting-lab"
      ],
      glossary: [
        "population-stability-index",
        "kl-divergence",
        "jensen-shannon-divergence",
        "concept-drift",
        "data-drift",
        "model-monitoring"
      ],
      related_topics: [
        "data-preprocessing",
        "decision-integrity",
        "sensitivity-analysis"
      ],
      prerequisites: [
        "data-preprocessing"
      ]
    },
    content_sections: [
      "drift_fundamentals",
      "psi_analysis",
      "information_divergences",
      "temporal_monitoring",
      "production_patterns",
      "practical_exercises"
    ],
    learning_objectives: [
      "Understand why drift detection is critical for ML in production",
      "Compute and interpret Population Stability Index (PSI)",
      "Apply KL and Jensen-Shannon divergence for distribution comparison",
      "Implement temporal decay weighting for streaming analysis",
      "Build rolling window drift monitoring systems"
    ],
    evidence_types: [
      "psi_computation",
      "divergence_analysis",
      "temporal_monitoring",
      "alert_configuration"
    ],
    success_criteria: %{
      psi_computed: true,
      divergences_compared: true,
      rolling_monitor_built: true,
      alert_thresholds_configured: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      drift_fundamentals: %{
        title: "Why Drift Detection Matters",
        content: """
        ## The Silent Killer of ML Models

        ML models are trained on historical data but deployed on evolving data.
        When the data distribution shifts, model performance degrades silently:

        ```
        Training: P_train(X, Y)
        Production: P_prod(X, Y) ≠ P_train(X, Y)

        Types of drift:
        • Data drift: P(X) changes (feature distributions shift)
        • Concept drift: P(Y|X) changes (relationship between features and target shifts)
        • Label drift: P(Y) changes (target distribution shifts)
        ```

        ### Real-World Drift Examples

        | Domain | Drift Source | Impact |
        |--------|-------------|--------|
        | **Finance** | Economic regime change | Credit models fail |
        | **Healthcare** | New disease variants | Diagnostic accuracy drops |
        | **E-commerce** | Seasonal behavior shifts | Recommendation quality degrades |
        | **Fraud detection** | Evolving attack patterns | False negative rate increases |

        ### Detection Strategy

        ```
        Reference distribution: P (from training/validation data)
        Current distribution: Q (from production data window)

        Measure divergence: D(P ‖ Q)
        Alert if: D(P ‖ Q) > threshold
        ```

        ```elixir
        # PrismaticAlgorithms provides complete drift detection suite
        {:ok, result} = PrismaticAlgorithms.Drift.detect_drift(
          reference_distribution,
          current_distribution,
          threshold: 0.2
        )
        ```
        """,
        interactive_components: [
          "drift_concept_visualizer"
        ]
      },
      psi_analysis: %{
        title: "Population Stability Index (PSI)",
        content: """
        ## The Industry Standard for Drift Measurement

        ### PSI Definition

        ```
        PSI = Σᵢ (Pᵢ - Qᵢ) × ln(Pᵢ/Qᵢ)

        Where:
        • Pᵢ = proportion in bin i for reference distribution
        • Qᵢ = proportion in bin i for current distribution
        • Sum over all bins (typically 10-20)
        ```

        ### Industry Interpretation

        | PSI Value | Risk Level | Action |
        |-----------|------------|--------|
        | **< 0.10** | No significant change | Monitor normally |
        | **0.10 - 0.25** | Moderate change | Investigate |
        | **> 0.25** | Significant change | Model review required |

        ### Computing PSI

        ```elixir
        reference = Nx.tensor([0.1, 0.2, 0.3, 0.25, 0.15])
        current = Nx.tensor([0.12, 0.18, 0.28, 0.27, 0.15])

        {:ok, result} = PrismaticAlgorithms.Drift.psi(reference, current)
        # result.psi_value - the PSI score
        # result.risk_level - :low, :moderate, or :high
        # result.per_bin_contributions - PSI contribution per bin
        ```

        ### Properties

        - **Symmetric**: PSI(P,Q) = PSI(Q,P) (unlike KL divergence)
        - **Non-negative**: PSI ≥ 0, equality iff P = Q
        - **Interpretable**: Industry-standard thresholds
        - **Limitation**: Requires binning (continuous → discrete)

        ### Binning Strategy

        ```elixir
        # Create bins from continuous data
        {:ok, binned} = PrismaticAlgorithms.Drift.bin_data(
          continuous_data,
          n_bins: 10,
          method: :equal_width  # or :equal_frequency
        )
        ```
        """,
        interactive_components: [
          "psi_calculator",
          "binning_explorer"
        ]
      },
      information_divergences: %{
        title: "Information-Theoretic Divergences",
        content: """
        ## KL and Jensen-Shannon Divergence

        ### KL Divergence

        ```
        D_KL(P ‖ Q) = Σᵢ Pᵢ × ln(Pᵢ/Qᵢ)

        Properties:
        • Non-negative: D_KL ≥ 0
        • Asymmetric: D_KL(P‖Q) ≠ D_KL(Q‖P)
        • Not a true metric (violates triangle inequality)
        • Measures "information lost" using Q instead of P
        ```

        ```elixir
        {:ok, kl} = PrismaticAlgorithms.Drift.kl_divergence(p, q)
        # kl.divergence - the KL divergence value
        # kl.interpretation - :negligible, :small, :moderate, :large, :extreme
        ```

        ### Jensen-Shannon Divergence

        ```
        JSD(P ‖ Q) = 0.5 × D_KL(P ‖ M) + 0.5 × D_KL(Q ‖ M)
        where M = 0.5 × (P + Q)

        Properties:
        • Symmetric: JSD(P‖Q) = JSD(Q‖P)
        • Bounded: 0 ≤ JSD ≤ ln(2) ≈ 0.693
        • √JSD is a true metric
        • Always defined (no division by zero)
        ```

        ```elixir
        {:ok, js} = PrismaticAlgorithms.Drift.js_divergence(p, q)
        # js.divergence - the JS divergence value
        # js.similarity_percentage - (1 - JSD/ln(2)) × 100
        ```

        ### Comparison

        | Metric | Symmetric | Bounded | Metric | Best For |
        |--------|-----------|---------|--------|----------|
        | **KL** | No | No | No | Information theory analysis |
        | **JS** | Yes | Yes | √JSD yes | General comparison |
        | **PSI** | Yes | No | No | Industry reporting |
        """,
        interactive_components: [
          "divergence_comparison_tool"
        ]
      },
      temporal_monitoring: %{
        title: "Temporal Drift Monitoring",
        content: """
        ## Monitoring Drift Over Time

        ### Exponential Decay Weighting

        Recent data matters more than old data:

        ```
        w(t) = exp(-λt)

        Where:
        • t = time since observation
        • λ = decay rate (higher = faster forgetting)
        ```

        ```elixir
        {:ok, weights} = PrismaticAlgorithms.Drift.exponential_decay_weights(
          n_points: 100,
          decay_rate: 0.05
        )
        ```

        ### Half-Life Parameterization

        More intuitive: specify when observations lose half their weight:

        ```
        w(t) = 2^(-t/half_life)

        half_life = ln(2)/λ
        ```

        ```elixir
        {:ok, weights} = PrismaticAlgorithms.Drift.half_life_weights(
          n_points: 100,
          half_life: 30  # 30 time steps to lose half weight
        )
        ```

        ### Rolling Window PSI

        Monitor drift continuously using sliding windows:

        ```elixir
        {:ok, rolling_results} = PrismaticAlgorithms.Drift.rolling_psi(
          reference_distribution,
          time_series_data,
          window_size: 50,
          step_size: 10
        )
        # rolling_results contains PSI at each window position
        # with drift alerts when thresholds exceeded
        ```

        ### Alert Configuration

        | Alert Level | Trigger | Response |
        |-------------|---------|----------|
        | **Info** | PSI > 0.05 | Log and monitor |
        | **Warning** | PSI > 0.10 | Investigate |
        | **Critical** | PSI > 0.25 | Model review |
        | **Emergency** | PSI > 0.50 | Model retraining |
        """,
        interactive_components: [
          "rolling_drift_monitor",
          "temporal_weight_visualizer"
        ]
      },
      production_patterns: %{
        title: "Production Monitoring Patterns",
        content: """
        ## Building a Drift Monitoring System

        ### Architecture

        ```
        Data Pipeline → Feature Store → Drift Detector → Alert System
                                              ↓
                                        Dashboard/Metrics
        ```

        ### Multi-Feature Monitoring

        Monitor each feature independently and aggregate:
        ```
        For each feature:
          1. Compute reference distribution from training data
          2. Compute current distribution from production window
          3. Calculate PSI/JS divergence
          4. Flag if threshold exceeded

        Aggregate:
          - Max PSI across features (worst-case)
          - Mean PSI (average drift)
          - Count of drifted features
        ```

        ### Integration with Other Modules

        | Module | Integration |
        |--------|-------------|
        | **Preprocessing** | Drift in input features |
        | **Calibration** | Calibration drift over time |
        | **Integrity** | Decision stability under drift |
        | **Sensitivity** | Sensitivity changes indicate concept drift |
        | **Attribution** | Feature importance shifts |
        """,
        interactive_components: [
          "monitoring_architecture_diagram"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Drift Detection",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: PSI Computation

        Compute PSI between reference and shifted distributions:
        - Bin continuous data using equal-width and equal-frequency methods
        - Compute PSI and interpret the risk level
        - Identify which bins contribute most to drift

        ### Exercise 2: Divergence Comparison

        Compare KL, JS, and PSI on the same distribution pair:
        - Compute all three metrics
        - Understand when they agree and disagree
        - Choose the best metric for your use case

        ### Exercise 3: Rolling Monitor

        Build a rolling drift monitoring system:
        - Configure window size and step size
        - Monitor a time series with known drift point
        - Set alert thresholds and evaluate detection latency

        ### Exercise 4: Temporal Weighting

        Apply temporal decay to drift analysis:
        - Compare flat vs exponential weighting
        - Tune half-life for different drift speeds
        - Compute weighted drift scores
        """,
        interactive_components: [
          "drift_workspace"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "psi-computation",
        title: "PSI Computation and Interpretation",
        description: "Compute PSI with different binning strategies and interpret risk levels",
        type: "interactive",
        estimated_duration: 20,
        success_criteria: %{psi_computed: true, bins_compared: true, risk_interpreted: true}
      },
      %{
        id: "divergence-comparison",
        title: "Divergence Metric Comparison",
        description: "Compare KL, JS, and PSI on distribution pairs",
        type: "interactive",
        estimated_duration: 20,
        success_criteria: %{metrics_computed: true, differences_understood: true}
      },
      %{
        id: "rolling-monitor",
        title: "Rolling Drift Monitor",
        description: "Build and configure a rolling window drift monitoring system",
        type: "project",
        estimated_duration: 25,
        success_criteria: %{monitor_built: true, alerts_configured: true, drift_detected: true}
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      psi_calculator: %{
        type: "alpine_component",
        component: "PSICalculator",
        props: %{bin_selector: true, risk_gauge: true, bin_contribution_chart: true}
      },
      divergence_comparison_tool: %{
        type: "alpine_component",
        component: "DivergenceComparisonTool",
        props: %{metrics: ["psi", "kl", "js"], side_by_side: true}
      },
      rolling_drift_monitor: %{
        type: "liveview_component",
        component: "RollingDriftMonitor",
        props: %{time_series: true, alert_lines: true, window_control: true}
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "drift_mastery",
        title: "Drift Detection Mastery",
        type: "rubric",
        criteria: [
          %{
            aspect: "psi_understanding",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "divergence_metrics",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "temporal_monitoring",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "production_readiness",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          }
        ]
      }
    ]
  end
end
