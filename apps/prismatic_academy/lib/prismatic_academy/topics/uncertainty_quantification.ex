defmodule PrismaticAcademy.Topics.UncertaintyQuantification do
  @moduledoc """
  Uncertainty Quantification - Epistemic & Aleatoric Uncertainty

  Teaches learners to distinguish between epistemic (model) uncertainty and
  aleatoric (data) uncertainty, use bootstrap methods for confidence intervals,
  and apply uncertainty decomposition for informed decision-making.
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "uncertainty-quantification",
    title: "Uncertainty Quantification for ML Models",
    description:
      "Learn to quantify and decompose uncertainty in model predictions. Master bootstrap methods, confidence intervals, and the critical distinction between epistemic and aleatoric uncertainty.",
    category: :ai,
    difficulty: :intermediate,
    estimated_duration: 75,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "bootstrap-variance-lab",
        "confidence-interval-experiment",
        "uncertainty-decomposition-lab",
        "decision-under-uncertainty-lab"
      ],
      glossary: [
        "epistemic-uncertainty",
        "aleatoric-uncertainty",
        "bootstrap-method",
        "confidence-interval",
        "variance-decomposition",
        "prediction-interval"
      ],
      related_topics: [
        "probability-calibration",
        "decision-integrity",
        "feature-attribution"
      ],
      prerequisites: [
        "probability-calibration"
      ]
    },
    content_sections: [
      "uncertainty_types",
      "bootstrap_methods",
      "confidence_intervals",
      "uncertainty_decomposition",
      "decision_making",
      "practical_exercises"
    ],
    learning_objectives: [
      "Distinguish between epistemic and aleatoric uncertainty",
      "Apply bootstrap methods for variance estimation",
      "Construct and interpret confidence intervals",
      "Decompose total uncertainty into meaningful components",
      "Make informed decisions under uncertainty"
    ],
    evidence_types: [
      "uncertainty_classification",
      "bootstrap_analysis",
      "interval_construction",
      "decomposition_evaluation"
    ],
    success_criteria: %{
      uncertainty_types_identified: true,
      bootstrap_applied: true,
      confidence_intervals_constructed: true,
      decomposition_completed: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      uncertainty_types: %{
        title: "Types of Uncertainty",
        content: """
        ## The Two Faces of Uncertainty

        ### Epistemic Uncertainty (Model Uncertainty)

        ```
        Epistemic: Uncertainty due to lack of knowledge
        • Reducible with more data or better models
        • High in data-sparse regions
        • Reflects model ignorance
        ```

        **Examples**: Predictions for rare customer segments, novel drug compounds,
        regions outside training distribution.

        ### Aleatoric Uncertainty (Data Uncertainty)

        ```
        Aleatoric: Uncertainty inherent in the data
        • Irreducible (more data won't help)
        • Exists even with perfect models
        • Reflects intrinsic randomness
        ```

        **Examples**: Measurement noise, inherent variability in human behavior,
        stochastic processes.

        ### Why This Distinction Matters

        | Action | Epistemic | Aleatoric |
        |--------|-----------|-----------|
        | **Collect more data** | Reduces | No effect |
        | **Better model** | Reduces | No effect |
        | **Defer decision** | Appropriate | Not helpful |
        | **Widen intervals** | Useful | Essential |
        | **Flag for review** | Yes | Only if too high |

        ```elixir
        {:ok, decomposition} = PrismaticAlgorithms.Uncertainty.Decomposition.epistemic_aleatoric_split(
          predictions_ensemble, labels, method: :variance_decomposition
        )
        # decomposition.epistemic - model uncertainty component
        # decomposition.aleatoric - data uncertainty component
        ```
        """,
        interactive_components: [
          "uncertainty_type_classifier"
        ]
      },
      bootstrap_methods: %{
        title: "Bootstrap Methods",
        content: """
        ## Resampling for Uncertainty Estimation

        ### Bootstrap Principle

        ```
        1. Draw B bootstrap samples (with replacement) from data
        2. Compute statistic θ̂ on each sample
        3. Estimate distribution of θ̂ from B values
        4. Use distribution for confidence intervals, variance, bias

        Key insight: The bootstrap distribution approximates the sampling distribution
        ```

        ### Implementation

        ```elixir
        data = Nx.tensor([...])  # Your predictions or scores

        {:ok, result} = PrismaticAlgorithms.Uncertainty.Bootstrap.variance_estimation(
          data,
          n_bootstrap: 1000,
          seed: 42
        )

        # result.variance - estimated variance
        # result.standard_error - bootstrap standard error
        # result.bootstrap_distribution - all B estimates
        ```

        ### Types of Bootstrap

        | Method | Description | Best For |
        |--------|-------------|----------|
        | **Non-parametric** | Resample from data directly | General purpose |
        | **Parametric** | Resample from fitted distribution | Known distribution family |
        | **Stratified** | Preserve class proportions | Imbalanced datasets |
        | **Block** | Preserve temporal ordering | Time series |

        ### How Many Bootstrap Samples?

        | Purpose | Recommended B |
        |---------|---------------|
        | Variance estimation | 200-500 |
        | Confidence intervals | 1,000-2,000 |
        | Hypothesis testing | 5,000-10,000 |
        | Publication quality | 10,000+ |
        """,
        interactive_components: [
          "bootstrap_simulator",
          "resampling_visualizer"
        ]
      },
      confidence_intervals: %{
        title: "Confidence Intervals",
        content: """
        ## Quantifying Estimation Precision

        ### Percentile Method

        ```
        CI = [θ̂_(α/2), θ̂_(1-α/2)]

        For 95% CI: [θ̂_(0.025), θ̂_(0.975)]

        Where θ̂_(q) is the q-th quantile of bootstrap distribution
        ```

        ### BCa (Bias-Corrected and Accelerated)

        More accurate intervals that correct for bias and skewness:
        ```
        Adjusted quantiles based on:
        • Bias correction: z₀ (proportion of bootstrap < original estimate)
        • Acceleration: a (rate of change of standard error)
        ```

        ```elixir
        {:ok, ci} = PrismaticAlgorithms.Uncertainty.Bootstrap.confidence_intervals(
          data,
          confidence_level: 0.95,
          method: :percentile,
          n_bootstrap: 1000,
          seed: 42
        )

        # ci.lower - lower bound
        # ci.upper - upper bound
        # ci.point_estimate - center
        ```

        ### Interpreting Confidence Intervals

        "We are 95% confident that the true parameter lies within this interval."

        **Common misconceptions**:
        - It does NOT mean 95% probability the parameter is in the interval
        - It means: if we repeat the experiment many times, 95% of intervals
          would contain the true value
        - Width indicates precision: narrow = precise, wide = uncertain
        """,
        interactive_components: [
          "confidence_interval_builder",
          "interval_interpretation_tool"
        ]
      },
      uncertainty_decomposition: %{
        title: "Uncertainty Decomposition",
        content: """
        ## Separating Signal from Noise

        ### Variance Decomposition

        ```
        Total Variance = Epistemic Variance + Aleatoric Variance

        Var[Y|X] = E[Var[Y|X,θ]] + Var[E[Y|X,θ]]
                    ⎣⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎦   ⎣⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎦
                     Aleatoric          Epistemic
        ```

        ### Ensemble-Based Decomposition

        Using M models trained on different bootstrap samples:

        ```
        Epistemic ≈ (1/M) Σₘ (ŷₘ - ȳ)²     # variance between models
        Aleatoric ≈ (1/M) Σₘ σ̂ₘ²             # average within-model variance
        ```

        ### Practical Decomposition

        ```elixir
        # Train ensemble of models
        predictions = for seed <- 1..20 do
          train_model(data, seed: seed)
          |> predict(test_data)
        end

        {:ok, decomp} = PrismaticAlgorithms.Uncertainty.Decomposition.epistemic_aleatoric_split(
          predictions,
          labels,
          method: :ensemble_variance
        )
        ```

        ### Actionable Insights

        | Finding | Interpretation | Action |
        |---------|----------------|--------|
        | High epistemic, low aleatoric | Model needs more data | Collect targeted data |
        | Low epistemic, high aleatoric | Data is inherently noisy | Accept or better features |
        | Both high | Multiple issues | Investigate root causes |
        | Both low | Well-modeled, low noise | Deploy with confidence |
        """,
        interactive_components: [
          "decomposition_visualizer"
        ]
      },
      decision_making: %{
        title: "Decision-Making Under Uncertainty",
        content: """
        ## Using Uncertainty in Practice

        ### Uncertainty-Aware Decision Rules

        ```
        Instead of: if score > threshold then positive
        Use:        if lower_bound(score, confidence) > threshold then positive
        ```

        ### Risk-Based Thresholds

        | Risk Level | Strategy | Example |
        |------------|----------|---------|
        | **Low risk** | Use point estimate | Product recommendations |
        | **Medium risk** | Use 80% CI bounds | Credit scoring |
        | **High risk** | Use 99% CI bounds | Medical diagnosis |
        | **Critical** | Require low uncertainty | Autonomous driving |

        ### Deferral Strategies

        When uncertainty is too high, defer to human judgment:
        ```
        if epistemic_uncertainty > threshold:
            defer_to_expert()
        elif prediction_interval_width > acceptable_range:
            request_additional_data()
        else:
            automated_decision()
        ```

        ### Integration with Decision Integrity

        Uncertainty quantification feeds directly into the Decision Integrity module:
        - Threshold stability analysis uses uncertainty bounds
        - Decision margins incorporate prediction intervals
        - Safety-critical applications require calibrated uncertainty
        """,
        interactive_components: [
          "decision_under_uncertainty_tool"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Uncertainty Analysis",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: Bootstrap Variance Estimation

        Estimate the variance of a model's predictions using bootstrap:
        - Generate 1000 bootstrap samples
        - Compute prediction variance across samples
        - Compare with analytical variance (if available)

        ### Exercise 2: Confidence Interval Construction

        Build confidence intervals for model accuracy:
        - Use percentile method for 90%, 95%, and 99% intervals
        - Visualize how interval width changes with confidence level
        - Analyze coverage on held-out data

        ### Exercise 3: Uncertainty Decomposition

        Separate epistemic and aleatoric uncertainty:
        - Train an ensemble of 20 models
        - Decompose total variance per prediction
        - Identify high-epistemic regions that need more data

        ### Exercise 4: Decision Under Uncertainty

        Make risk-adjusted decisions:
        - Apply different thresholds for different risk levels
        - Implement deferral strategy for high-uncertainty predictions
        - Evaluate decision quality with uncertainty-aware metrics
        """,
        interactive_components: [
          "uncertainty_workspace"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "bootstrap-variance",
        title: "Bootstrap Variance Estimation",
        description: "Estimate prediction variance using bootstrap resampling",
        type: "interactive",
        estimated_duration: 20,
        success_criteria: %{bootstrap_computed: true, variance_analyzed: true}
      },
      %{
        id: "confidence-intervals",
        title: "Confidence Interval Construction",
        description: "Build and interpret confidence intervals at multiple levels",
        type: "interactive",
        estimated_duration: 20,
        success_criteria: %{intervals_constructed: true, coverage_analyzed: true}
      },
      %{
        id: "uncertainty-decomposition",
        title: "Epistemic-Aleatoric Decomposition",
        description: "Decompose total uncertainty into epistemic and aleatoric components",
        type: "project",
        estimated_duration: 25,
        success_criteria: %{decomposition_completed: true, regions_identified: true}
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      bootstrap_simulator: %{
        type: "alpine_component",
        component: "BootstrapSimulator",
        props: %{max_samples: 5000, show_distribution: true, animate_resampling: true}
      },
      decomposition_visualizer: %{
        type: "liveview_component",
        component: "DecompositionVisualizer",
        props: %{show_epistemic: true, show_aleatoric: true, heatmap_view: true}
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "uncertainty_mastery",
        title: "Uncertainty Quantification Mastery",
        type: "rubric",
        criteria: [
          %{aspect: "type_distinction", weight: 0.25, levels: ["novice", "proficient", "expert"]},
          %{
            aspect: "bootstrap_application",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "decomposition_skill",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "decision_integration",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          }
        ]
      }
    ]
  end
end
