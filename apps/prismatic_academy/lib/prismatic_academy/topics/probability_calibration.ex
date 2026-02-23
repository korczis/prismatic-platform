defmodule PrismaticAcademy.Topics.ProbabilityCalibration do
  @moduledoc """
  Probability Calibration - Reliable Confidence Estimates

  This topic teaches learners how to transform model scores into reliable
  probability estimates using Platt scaling, isotonic regression, and
  calibration evaluation metrics.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: Calibrate real classifiers, reliability diagram construction
  - **Glossary**: Calibration, Platt scaling, isotonic regression, ECE
  - **Related Topics**: Uncertainty quantification, decision integrity
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "probability-calibration",
    title: "Probability Calibration for Reliable Predictions",
    description:
      "Transform model scores into reliable probability estimates. Master Platt scaling, isotonic regression, and calibration evaluation using Expected Calibration Error and reliability diagrams.",
    category: :engineering,
    difficulty: :intermediate,
    estimated_duration: 60,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "platt-scaling-lab",
        "isotonic-regression-lab",
        "reliability-diagram-builder",
        "calibration-evaluation-lab"
      ],
      glossary: [
        "probability-calibration",
        "platt-scaling",
        "isotonic-regression",
        "expected-calibration-error",
        "reliability-diagram",
        "brier-score"
      ],
      related_topics: [
        "uncertainty-quantification",
        "decision-integrity",
        "data-preprocessing"
      ],
      prerequisites: [
        "data-preprocessing"
      ]
    },
    content_sections: [
      "calibration_fundamentals",
      "platt_scaling",
      "isotonic_regression",
      "evaluation_metrics",
      "practical_calibration",
      "practical_exercises"
    ],
    learning_objectives: [
      "Understand why model scores are often not probabilities",
      "Apply Platt scaling for sigmoid-based calibration",
      "Apply isotonic regression for non-parametric calibration",
      "Evaluate calibration quality using ECE and reliability diagrams",
      "Choose the right calibration method for different scenarios"
    ],
    evidence_types: [
      "calibration_comparison",
      "reliability_analysis",
      "ece_computation",
      "method_selection"
    ],
    success_criteria: %{
      platt_scaling_applied: true,
      isotonic_applied: true,
      ece_computed: true,
      reliability_diagram_analyzed: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      calibration_fundamentals: %{
        title: "Why Calibration Matters",
        content: """
        ## The Probability Problem

        Most classifiers output scores, not probabilities. A score of 0.8 does
        **not** mean 80% probability of the positive class:

        ```
        Model says 80% → Actual frequency could be 60%, 80%, or 95%

        Perfect calibration: P(Y=1 | f(X)=p) = p for all p ∈ [0,1]
        ```

        ### Why Models Are Miscalibrated

        | Model Type | Typical Miscalibration |
        |------------|----------------------|
        | **Random Forest** | Underconfident (scores cluster near 0.5) |
        | **SVM** | Scores are margins, not probabilities |
        | **Neural Networks** | Overconfident (scores cluster near 0 and 1) |
        | **Boosting (XGBoost)** | Moderately calibrated but can overfit |

        ### Real-World Consequences

        **Medical diagnosis**: "90% probability of disease" must mean 9 out of 10
        patients with that score actually have the disease.

        **Financial risk**: Probability estimates drive capital allocation under
        regulatory frameworks (Basel III, Solvency II).

        **Autonomous vehicles**: Decision thresholds require calibrated
        uncertainty for safety-critical actions.
        """,
        interactive_components: [
          "calibration_gap_visualizer"
        ]
      },
      platt_scaling: %{
        title: "Platt Scaling",
        content: """
        ## Sigmoid-Based Calibration

        Platt scaling fits a logistic regression on model scores:

        ```
        P(Y=1 | f(x)) = 1 / (1 + exp(A × f(x) + B))

        Where:
        • f(x) = uncalibrated model score
        • A, B = parameters fitted by maximum likelihood
        • Result: calibrated probability in [0, 1]
        ```

        ### Fitting Procedure

        1. Split data into train (model fitting) and calibration sets
        2. Get model scores on calibration set
        3. Fit sigmoid parameters A, B using Newton-Raphson optimization
        4. Apply fitted sigmoid to transform scores → probabilities

        ```elixir
        scores = Nx.tensor([0.1, 0.3, 0.5, 0.7, 0.9])
        labels = Nx.tensor([0, 0, 1, 1, 1])

        {:ok, platt_model} = PrismaticAlgorithms.Calibration.Platt.fit(scores, labels)
        {:ok, calibrated} = PrismaticAlgorithms.Calibration.Platt.predict(platt_model, scores)
        ```

        ### When to Use Platt Scaling

        - Model outputs are approximately sigmoid-shaped
        - Sufficient calibration data (100+ samples per class)
        - Need for smooth, monotonic calibration

        ### Limitations

        - Assumes sigmoid relationship (may not hold)
        - Can overfit with small calibration sets
        - Not flexible enough for complex miscalibration patterns
        """,
        interactive_components: [
          "platt_fitting_simulator"
        ]
      },
      isotonic_regression: %{
        title: "Isotonic Regression",
        content: """
        ## Non-Parametric Calibration

        Isotonic regression fits a monotonically non-decreasing step function:

        ```
        minimize  Σᵢ wᵢ(yᵢ - ŷᵢ)²
        subject to  ŷᵢ ≤ ŷⱼ whenever f(xᵢ) ≤ f(xⱼ)

        Algorithm: Pool Adjacent Violators (PAV)
        Complexity: O(n) after sorting
        ```

        ### PAV Algorithm

        1. Sort samples by model score
        2. Scan left to right
        3. When adjacent violators found (ŷᵢ > ŷᵢ₊₁), pool and average
        4. Repeat until no violations remain

        ```elixir
        scores = Nx.tensor([0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9])
        labels = Nx.tensor([0, 0, 1, 0, 0, 1, 1, 1, 1])

        {:ok, iso_model} = PrismaticAlgorithms.Calibration.Isotonic.fit(scores, labels)
        {:ok, calibrated} = PrismaticAlgorithms.Calibration.Isotonic.apply(iso_model, scores)
        ```

        ### Advantages Over Platt Scaling

        | Aspect | Platt Scaling | Isotonic Regression |
        |--------|---------------|---------------------|
        | **Flexibility** | Parametric (sigmoid) | Non-parametric |
        | **Data requirement** | Lower | Higher (need more samples) |
        | **Assumptions** | Sigmoid relationship | Monotonicity only |
        | **Overfitting risk** | Lower | Higher with small data |
        | **Smoothness** | Smooth curve | Step function |
        """,
        interactive_components: [
          "isotonic_fitting_visualizer",
          "pav_algorithm_stepper"
        ]
      },
      evaluation_metrics: %{
        title: "Calibration Evaluation",
        content: """
        ## Measuring Calibration Quality

        ### Expected Calibration Error (ECE)

        ```
        ECE = Σₘ₌₁ᴹ (nₘ/n) |acc(Bₘ) - conf(Bₘ)|

        Where:
        • M = number of equal-width bins
        • Bₘ = set of samples in bin m
        • nₘ = number of samples in bin m
        • acc(Bₘ) = actual positive rate in bin
        • conf(Bₘ) = mean predicted probability in bin
        ```

        ECE ranges from 0 (perfect calibration) to 1 (worst calibration).

        ```elixir
        {:ok, ece} = PrismaticAlgorithms.Calibration.Metrics.expected_calibration_error(
          labels, predictions, n_bins: 10
        )
        ```

        ### Reliability Diagram

        Visual assessment of calibration quality:
        - X-axis: Mean predicted probability per bin
        - Y-axis: Actual positive fraction per bin
        - Perfect calibration: points on the diagonal

        ### Brier Score

        ```
        BS = (1/n) Σᵢ₌₁ⁿ (pᵢ - yᵢ)²

        Decomposes into: reliability + resolution - uncertainty
        ```

        | Metric | Range | Perfect Score | Measures |
        |--------|-------|---------------|----------|
        | **ECE** | [0, 1] | 0 | Calibration gap |
        | **Brier Score** | [0, 1] | 0 | Overall accuracy |
        | **Log Loss** | [0, ∞) | 0 | Information quality |
        """,
        interactive_components: [
          "reliability_diagram_builder",
          "ece_calculator"
        ]
      },
      practical_calibration: %{
        title: "Practical Calibration Strategies",
        content: """
        ## Choosing the Right Approach

        ### Decision Framework

        | Scenario | Recommended Method |
        |----------|-------------------|
        | Small calibration set (< 500) | Platt scaling |
        | Large calibration set (> 1000) | Isotonic regression |
        | Approximately sigmoid scores | Platt scaling |
        | Complex miscalibration patterns | Isotonic regression |
        | Multi-class problems | Temperature scaling |

        ### Common Pitfalls

        1. **Calibration on training data**: Always use a held-out calibration set
        2. **Ignoring class imbalance**: Adjust bin sizes for rare events
        3. **Too few bins for ECE**: 10-15 bins is standard, fewer for small data
        4. **Expecting perfect calibration**: Real-world data has irreducible noise

        ### Production Deployment

        ```
        Training Pipeline:
        1. Train model on training set
        2. Get scores on calibration set
        3. Fit calibration model (Platt or isotonic)
        4. Evaluate ECE on test set
        5. Deploy model + calibration in sequence
        ```
        """,
        interactive_components: [
          "method_selection_wizard"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Calibration",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: Platt Scaling Lab

        Calibrate a binary classifier using Platt scaling:
        - Fit the sigmoid parameters
        - Plot before and after reliability diagrams
        - Compute ECE improvement

        ### Exercise 2: Isotonic Regression Lab

        Apply isotonic regression to the same classifier:
        - Run PAV algorithm step by step
        - Compare with Platt scaling results
        - Analyze which method performs better

        ### Exercise 3: Calibration Evaluation

        Comprehensive calibration assessment:
        - Compute ECE, Brier score, and log loss
        - Build reliability diagrams for multiple models
        - Determine which model is best calibrated

        ### Exercise 4: Method Comparison

        Compare calibration methods on different classifiers:
        - Random Forest (typically underconfident)
        - Neural Network (typically overconfident)
        - Determine optimal calibration for each
        """,
        interactive_components: [
          "calibration_workspace",
          "comparison_dashboard"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "platt-scaling-lab",
        title: "Platt Scaling Application",
        description: "Fit Platt scaling and evaluate calibration improvement",
        type: "interactive",
        estimated_duration: 15,
        success_criteria: %{
          platt_fitted: true,
          ece_improved: true,
          reliability_diagram_analyzed: true
        }
      },
      %{
        id: "isotonic-regression-lab",
        title: "Isotonic Regression Application",
        description: "Apply PAV algorithm and compare with Platt scaling",
        type: "interactive",
        estimated_duration: 15,
        success_criteria: %{
          isotonic_fitted: true,
          pav_understood: true,
          comparison_completed: true
        }
      },
      %{
        id: "calibration-evaluation",
        title: "Comprehensive Calibration Assessment",
        description: "Evaluate calibration using ECE, Brier score, and reliability diagrams",
        type: "project",
        estimated_duration: 20,
        success_criteria: %{
          ece_computed: true,
          brier_score_computed: true,
          best_method_selected: true
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      reliability_diagram_builder: %{
        type: "alpine_component",
        component: "ReliabilityDiagramBuilder",
        props: %{
          n_bins: 10,
          show_diagonal: true,
          show_histogram: true,
          interactive_bins: true
        }
      },
      platt_fitting_simulator: %{
        type: "alpine_component",
        component: "PlattFittingSimulator",
        props: %{
          show_optimization_steps: true,
          parameter_sliders: true,
          live_fit: true
        }
      },
      ece_calculator: %{
        type: "liveview_component",
        component: "ECECalculator",
        props: %{
          bin_range: [5, 30],
          show_per_bin_error: true,
          live_computation: true
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "calibration_mastery",
        title: "Calibration Mastery Assessment",
        type: "rubric",
        criteria: [
          %{
            aspect: "calibration_understanding",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "method_application",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "evaluation_metrics",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "practical_judgment",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          }
        ]
      }
    ]
  end
end
