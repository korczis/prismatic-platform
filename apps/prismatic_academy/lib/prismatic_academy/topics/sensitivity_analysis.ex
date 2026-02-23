defmodule PrismaticAcademy.Topics.SensitivityAnalysis do
  @moduledoc """
  Sensitivity Analysis - Model Interpretability & Feature Importance

  Teaches gradient-based and perturbation-based sensitivity analysis methods
  for understanding which features drive model predictions and how robust
  decisions are to input variations.
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "sensitivity-analysis",
    title: "Sensitivity Analysis for Model Interpretability",
    description:
      "Understand how model predictions change with input perturbations. Master finite difference methods, gradient estimation, Sobol indices, and local sensitivity analysis for model interpretability.",
    category: :ai,
    difficulty: :advanced,
    estimated_duration: 75,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "finite-difference-lab",
        "gradient-estimation-lab",
        "sobol-indices-lab",
        "robustness-analysis-lab"
      ],
      glossary: [
        "sensitivity-analysis",
        "finite-differences",
        "sobol-indices",
        "partial-derivative",
        "perturbation-method",
        "feature-importance"
      ],
      related_topics: [
        "feature-attribution",
        "counterfactual-generation",
        "decision-integrity"
      ],
      prerequisites: [
        "data-preprocessing",
        "uncertainty-quantification"
      ]
    },
    content_sections: [
      "sensitivity_foundations",
      "finite_difference_methods",
      "global_sensitivity",
      "robustness_analysis",
      "integration_patterns",
      "practical_exercises"
    ],
    learning_objectives: [
      "Understand local vs global sensitivity analysis",
      "Apply finite difference methods for gradient approximation",
      "Compute Sobol indices for global feature importance",
      "Assess model robustness to input perturbations",
      "Integrate sensitivity analysis into model development workflows"
    ],
    evidence_types: [
      "gradient_estimation",
      "sobol_computation",
      "robustness_assessment",
      "feature_ranking"
    ],
    success_criteria: %{
      finite_differences_applied: true,
      sobol_indices_computed: true,
      robustness_analyzed: true,
      feature_ranking_produced: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      sensitivity_foundations: %{
        title: "Sensitivity Analysis Foundations",
        content: """
        ## Understanding Model Behavior

        Sensitivity analysis answers: "How much does the output change when
        we perturb the input?"

        ### Local Sensitivity

        ```
        Sᵢ(x) = ∂f(x)/∂xᵢ ≈ [f(x + εeᵢ) - f(x)] / ε

        Where:
        • f: ℝⁿ → ℝ is the model
        • x is the input point
        • eᵢ is the i-th unit vector
        • ε is a small perturbation
        ```

        Measures feature importance **at a specific point** in input space.

        ### Global Sensitivity

        ```
        Sᵢ = Var[E[f(X)|Xᵢ]] / Var[f(X)]

        Measures how much total output variance is due to feature i
        across the entire input distribution.
        ```

        ### When to Use Each

        | Approach | Best For | Limitation |
        |----------|----------|------------|
        | **Local** | Explaining specific predictions | Point-dependent |
        | **Global** | Overall feature importance | Computationally expensive |
        | **Semi-global** | Regional behavior | Requires careful sampling |
        """,
        interactive_components: [
          "sensitivity_explorer"
        ]
      },
      finite_difference_methods: %{
        title: "Finite Difference Methods",
        content: """
        ## Numerical Gradient Approximation

        ### Forward Difference

        ```
        ∂f/∂xᵢ ≈ [f(x + εeᵢ) - f(x)] / ε

        Error: O(ε) - first order accurate
        Cost: n+1 function evaluations for n features
        ```

        ### Central Difference

        ```
        ∂f/∂xᵢ ≈ [f(x + εeᵢ) - f(x - εeᵢ)] / (2ε)

        Error: O(ε²) - second order accurate
        Cost: 2n function evaluations for n features
        ```

        ### Choosing ε

        ```
        Too small: Numerical cancellation errors dominate
        Too large: Truncation errors dominate
        Optimal: ε ≈ √(machine_epsilon) ≈ 1.5e-8 for float64
        ```

        ```elixir
        {:ok, sensitivities} = PrismaticAlgorithms.Sensitivity.local_sensitivity(
          model_fn, input,
          method: :central_difference,
          epsilon: 1.0e-5
        )
        # Returns sensitivity for each feature
        ```

        ### Feature Importance Ranking

        Sort features by |∂f/∂xᵢ| to identify most influential inputs.
        """,
        interactive_components: [
          "finite_difference_stepper",
          "epsilon_sensitivity_tool"
        ]
      },
      global_sensitivity: %{
        title: "Global Sensitivity Analysis",
        content: """
        ## Sobol Indices

        ### First-Order Sobol Index

        ```
        Sᵢ = Var[E[Y|Xᵢ]] / Var[Y]

        Measures main effect of feature i
        Σᵢ Sᵢ ≤ 1 (equality only if no interactions)
        ```

        ### Total-Effect Sobol Index

        ```
        STᵢ = E[Var[Y|X₋ᵢ]] / Var[Y]

        Measures total effect including all interactions
        STᵢ ≥ Sᵢ always
        STᵢ - Sᵢ = interaction contribution
        ```

        ### Interpretation

        | Case | Meaning |
        |------|---------|
        | Sᵢ ≈ STᵢ | Feature acts independently |
        | Sᵢ ≪ STᵢ | Feature mostly interacts with others |
        | Sᵢ ≈ 0, STᵢ ≈ 0 | Feature is unimportant |
        | Σ Sᵢ ≈ 1 | Additive model (no interactions) |
        | Σ Sᵢ ≪ 1 | Strong interaction effects |

        ### Morris Method (Screening)

        For high-dimensional problems (50+ features), use Morris method first:
        ```
        Compute elementary effects: EEᵢ = [f(x + Δeᵢ) - f(x)] / Δ
        Classify features by mean(|EEᵢ|) and std(EEᵢ)
        ```
        """,
        interactive_components: [
          "sobol_index_calculator",
          "interaction_heatmap"
        ]
      },
      robustness_analysis: %{
        title: "Robustness Analysis",
        content: """
        ## How Stable Are Model Decisions?

        ### Perturbation Robustness

        ```
        Robustness(x, ε) = P(f(x + δ) maintains decision | ‖δ‖ ≤ ε)

        High robustness: Small perturbations don't change the decision
        Low robustness: Decision is fragile, easily flipped
        ```

        ### Adversarial Sensitivity

        Find the smallest perturbation that changes the decision:
        ```
        Adversarial distance: d* = min ‖δ‖ such that decision(f(x + δ)) ≠ decision(f(x))
        ```

        Large d* = robust decision, small d* = vulnerable decision.

        ### Feature-Level Robustness

        Identify which features, when perturbed, most easily change decisions:
        ```elixir
        {:ok, robustness} = PrismaticAlgorithms.Sensitivity.robustness_analysis(
          model_fn, input,
          perturbation_budget: 0.1,
          n_samples: 100,
          seed: 42
        )
        # robustness.overall_score - aggregate robustness
        # robustness.per_feature - per-feature vulnerability
        ```

        ### Applications

        - **Regulatory compliance**: Demonstrate model stability
        - **Safety-critical systems**: Ensure decisions survive noise
        - **Fairness analysis**: Check sensitivity to protected attributes
        """,
        interactive_components: [
          "robustness_analyzer"
        ]
      },
      integration_patterns: %{
        title: "Integration with ML Workflows",
        content: """
        ## Production Sensitivity Analysis

        ### During Model Development

        ```
        1. Train model
        2. Compute local sensitivities on validation set
        3. Identify high-sensitivity features
        4. Verify features align with domain knowledge
        5. Check for unexpected sensitivities (potential data leakage)
        ```

        ### During Model Monitoring

        ```
        Sensitivity drift detection:
        - Compute sensitivities periodically on production data
        - Compare with baseline sensitivities from training
        - Alert if feature importance ranking changes significantly
        ```

        ### Integration with Other Modules

        | Module | Integration |
        |--------|-------------|
        | **Attribution** | Sensitivity provides local gradients for attribution methods |
        | **Drift Detection** | Sensitivity changes indicate concept drift |
        | **Integrity** | Sensitivity near thresholds reveals decision fragility |
        | **Counterfactual** | Sensitivity identifies features to perturb |
        """,
        interactive_components: [
          "workflow_integration_diagram"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Sensitivity Analysis",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: Finite Difference Gradient Estimation

        Approximate gradients using forward and central differences:
        - Compare accuracy with true gradients (for known functions)
        - Explore effect of ε on estimation quality
        - Rank features by estimated importance

        ### Exercise 2: Sobol Index Computation

        Compute first-order and total-effect Sobol indices:
        - Identify additive vs interactive features
        - Verify index properties (Σ Sᵢ ≤ 1)
        - Compare with local sensitivity rankings

        ### Exercise 3: Robustness Assessment

        Evaluate model robustness to input perturbations:
        - Compute perturbation robustness scores
        - Identify most vulnerable predictions
        - Propose robustness improvements
        """,
        interactive_components: [
          "sensitivity_workspace"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "finite-difference-gradients",
        title: "Gradient Estimation via Finite Differences",
        description: "Approximate gradients and compare forward vs central differences",
        type: "interactive",
        estimated_duration: 20,
        success_criteria: %{
          gradients_estimated: true,
          epsilon_explored: true,
          features_ranked: true
        }
      },
      %{
        id: "sobol-indices",
        title: "Sobol Index Analysis",
        description: "Compute global sensitivity indices and identify feature interactions",
        type: "interactive",
        estimated_duration: 25,
        success_criteria: %{
          first_order_computed: true,
          total_effect_computed: true,
          interactions_identified: true
        }
      },
      %{
        id: "robustness-assessment",
        title: "Model Robustness Evaluation",
        description: "Assess decision stability under input perturbations",
        type: "project",
        estimated_duration: 25,
        success_criteria: %{robustness_scored: true, vulnerabilities_identified: true}
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      sensitivity_explorer: %{
        type: "alpine_component",
        component: "SensitivityExplorer",
        props: %{show_local: true, show_global: true, comparison_mode: true}
      },
      sobol_index_calculator: %{
        type: "liveview_component",
        component: "SobolIndexCalculator",
        props: %{first_order: true, total_effect: true, interaction_heatmap: true}
      },
      robustness_analyzer: %{
        type: "alpine_component",
        component: "RobustnessAnalyzer",
        props: %{perturbation_slider: true, decision_boundary_view: true}
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "sensitivity_mastery",
        title: "Sensitivity Analysis Mastery",
        type: "rubric",
        criteria: [
          %{
            aspect: "method_understanding",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "gradient_computation",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{aspect: "global_analysis", weight: 0.25, levels: ["novice", "proficient", "expert"]},
          %{
            aspect: "practical_application",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          }
        ]
      }
    ]
  end
end
