defmodule PrismaticAcademy.Topics.FeatureAttribution do
  @moduledoc """
  Feature Attribution - Explainable AI & Model Interpretability

  Teaches learners feature attribution methods including leave-one-out
  ablation, integrated gradients, SHAP approximations, and additive
  attribution for understanding model predictions.
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "feature-attribution",
    title: "Feature Attribution & Explainability",
    description:
      "Master feature attribution methods for explainable AI. Learn leave-one-out ablation, integrated gradients, SHAP values, and additive attribution to understand which features drive model predictions.",
    category: :ai,
    difficulty: :advanced,
    estimated_duration: 90,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "leave-one-out-lab",
        "integrated-gradients-lab",
        "shap-approximation-lab",
        "attribution-comparison-lab"
      ],
      glossary: [
        "feature-attribution",
        "shapley-value",
        "leave-one-out",
        "integrated-gradients",
        "completeness-axiom",
        "additive-attribution"
      ],
      related_topics: [
        "sensitivity-analysis",
        "counterfactual-generation",
        "uncertainty-quantification"
      ],
      prerequisites: [
        "sensitivity-analysis"
      ]
    },
    content_sections: [
      "attribution_foundations",
      "leave_one_out",
      "integrated_gradients",
      "shapley_values",
      "comparison_framework",
      "practical_exercises"
    ],
    learning_objectives: [
      "Understand the attribution problem and desirable axioms",
      "Apply leave-one-out ablation for feature importance",
      "Compute integrated gradients along interpolation paths",
      "Approximate Shapley values for cooperative game attribution",
      "Compare and choose attribution methods for different contexts"
    ],
    evidence_types: [
      "loo_analysis",
      "gradient_attribution",
      "shapley_approximation",
      "method_comparison"
    ],
    success_criteria: %{
      loo_computed: true,
      integrated_gradients_applied: true,
      shapley_approximated: true,
      methods_compared: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      attribution_foundations: %{
        title: "The Attribution Problem",
        content: """
        ## Why Attribution Matters

        Given a model prediction, we want to answer: "How much did each feature
        contribute to this prediction?"

        ```
        Model: f(x) = 0.87 (high risk)

        Attribution question: Which features are responsible?
        Answer: {income: -0.15, debt_ratio: +0.32, employment: -0.08, ...}

        Interpretation: Debt ratio is the primary driver of the high-risk prediction
        ```

        ### Desirable Properties (Axioms)

        **Completeness**: Attributions sum to the prediction difference
        ```
        Σᵢ φᵢ(f, x) = f(x) - f(x₀)
        ```

        **Symmetry**: Equal contributions → equal attribution
        ```
        If features i,j contribute identically → φᵢ = φⱼ
        ```

        **Dummy**: Non-contributing features get zero attribution
        ```
        If removing feature i never changes output → φᵢ = 0
        ```

        **Linearity**: Attribution of sum = sum of attributions
        ```
        φᵢ(f + g) = φᵢ(f) + φᵢ(g)
        ```

        ### Method Landscape

        | Method | Axioms Satisfied | Computational Cost | Model-Agnostic |
        |--------|-----------------|-------------------|----------------|
        | **Leave-One-Out** | Partial | O(n) | Yes |
        | **Integrated Gradients** | Completeness, Symmetry | O(m×n) | Gradient needed |
        | **Shapley Values** | All four | O(2ⁿ) exact | Yes |
        | **SHAP** | All four | Varies | Varies |
        """,
        interactive_components: [
          "attribution_concept_explorer"
        ]
      },
      leave_one_out: %{
        title: "Leave-One-Out Attribution",
        content: """
        ## Ablation-Based Feature Importance

        ### Method

        ```
        LOO attribution for feature i:
        φᵢ(f, x) = f(x) - f(x with feature i removed/baseline)

        Positive: Feature contributes positively to prediction
        Negative: Feature reduces the prediction
        Large |φᵢ|: Feature is important
        ```

        ### Implementation

        ```elixir
        model_fn = fn x -> my_model_predict(x) end
        input = Nx.tensor([0.5, 0.8, 0.3, 0.9])
        baseline = Nx.tensor([0.0, 0.0, 0.0, 0.0])

        {:ok, attributions} = PrismaticAlgorithms.Attribution.leave_one_out(
          model_fn, input, baseline
        )
        # attributions.per_feature - importance of each feature
        # attributions.ranking - features sorted by importance
        ```

        ### Strengths and Limitations

        | Aspect | Assessment |
        |--------|-----------|
        | **Intuitive** | Easy to explain ("what if this feature was absent?") |
        | **Model-agnostic** | Works with any model |
        | **Interaction blindness** | Misses feature interactions |
        | **Baseline dependent** | Choice of baseline affects results |
        | **Non-additive** | Attributions may not sum to prediction |

        ### Baseline Selection

        | Baseline | When to Use |
        |----------|-------------|
        | **Zero vector** | Default, interpretable as "absence" |
        | **Mean values** | When zero is not meaningful |
        | **Random sample** | For distribution-aware attribution |
        | **Domain-specific** | When domain knowledge dictates |
        """,
        interactive_components: [
          "loo_explorer"
        ]
      },
      integrated_gradients: %{
        title: "Integrated Gradients",
        content: """
        ## Path-Based Attribution

        ### Method

        ```
        IG_i(x) = (x_i - x'_i) × ∫₀¹ (∂f/∂x_i)(x' + α(x - x')) dα

        Where:
        • x' is the baseline input
        • x is the actual input
        • α ∈ [0,1] parametrizes the straight path from x' to x
        • The integral is approximated with m steps (Riemann sum)
        ```

        ### Key Property: Completeness

        ```
        Σᵢ IG_i(x) = f(x) - f(x')

        The attributions always sum to the prediction difference.
        This is guaranteed by the fundamental theorem of calculus.
        ```

        ### Approximation

        ```elixir
        {:ok, ig_attributions} = PrismaticAlgorithms.Attribution.integrated_gradients(
          model_fn, input, baseline,
          n_steps: 50  # Riemann approximation steps
        )
        # ig_attributions.per_feature - attribution per feature
        # ig_attributions.convergence_delta - approximation error
        ```

        ### Number of Steps

        | Steps | Accuracy | Cost | Recommendation |
        |-------|----------|------|----------------|
        | 20 | Low | Fast | Quick exploration |
        | 50 | Good | Moderate | Standard use |
        | 100 | High | Slow | Publication quality |
        | 300+ | Very high | Very slow | Verification only |

        ### Advantages

        - **Completeness guaranteed**: Attributions always sum correctly
        - **Sensitivity**: If changing a feature changes output, it gets attribution
        - **Implementation invariance**: Same function → same attributions
        """,
        interactive_components: [
          "integrated_gradients_visualizer",
          "path_interpolation_tool"
        ]
      },
      shapley_values: %{
        title: "Shapley Values & SHAP",
        content: """
        ## The Gold Standard for Fair Attribution

        ### Shapley Value Definition

        ```
        φᵢ(f) = Σ_{S⊆N\\{i}} |S|!(n-|S|-1)!/n! × [f(S∪{i}) - f(S)]

        Meaning: Average marginal contribution of feature i
        across all possible orderings of features
        ```

        ### Why Shapley Values Are Special

        Shapley values are the **only** attribution method satisfying all four
        desirable axioms (completeness, symmetry, dummy, linearity).

        ### Computational Challenge

        ```
        Exact computation: O(2ⁿ) - exponential in number of features
        For n=20 features: 2²⁰ = 1,048,576 evaluations

        Solutions:
        • Sampling approximation: O(m) evaluations
        • KernelSHAP: Weighted linear regression
        • TreeSHAP: O(TLD²) for tree models
        ```

        ### SHAP (SHapley Additive exPlanations)

        ```elixir
        {:ok, shap_values} = PrismaticAlgorithms.Attribution.shapley_approximation(
          model_fn, input, background_data,
          n_samples: 1000,
          seed: 42
        )
        # shap_values.per_feature - SHAP value per feature
        # shap_values.base_value - expected model output
        # shap_values.completeness_check - verify sum property
        ```

        ### SHAP Visualization

        | Plot Type | Shows | Best For |
        |-----------|-------|----------|
        | **Force plot** | Single prediction breakdown | Explaining one decision |
        | **Waterfall** | Cumulative feature effects | Feature ordering |
        | **Beeswarm** | Global importance distribution | Dataset-level patterns |
        | **Dependence** | Feature value vs SHAP value | Non-linear effects |
        """,
        interactive_components: [
          "shapley_calculator",
          "shap_force_plot"
        ]
      },
      comparison_framework: %{
        title: "Method Comparison & Selection",
        content: """
        ## Choosing the Right Attribution Method

        ### Decision Framework

        | Factor | LOO | Integrated Gradients | SHAP |
        |--------|-----|---------------------|------|
        | **Model type** | Any | Differentiable | Any |
        | **Features** | < 50 | Any | < 1000 (sampling) |
        | **Interactions** | Missed | Partial | Captured |
        | **Completeness** | No | Yes | Yes |
        | **Speed** | O(n) | O(m×n) | O(2ⁿ) or O(samples) |
        | **Interpretability** | High | Medium | High |

        ### When to Use Each

        - **LOO**: Quick feature screening, model debugging
        - **Integrated Gradients**: Neural networks, completeness required
        - **SHAP**: Regulatory compliance, fair attribution, feature interactions
        - **Combined**: Use multiple methods and check agreement

        ### Agreement Analysis

        When methods agree, have high confidence in attributions.
        When methods disagree, investigate:
        - Feature interactions (LOO misses, SHAP captures)
        - Baseline sensitivity (IG and LOO depend on baseline)
        - Approximation quality (SHAP sampling variance)

        ### Production Deployment

        ```
        Attribution Pipeline:
        1. For each prediction, compute attributions
        2. Store top-k attributions with prediction
        3. Enable user-facing explanations
        4. Monitor attribution stability over time
        5. Alert on sudden attribution distribution changes
        ```
        """,
        interactive_components: [
          "method_comparison_dashboard"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Attribution",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: Leave-One-Out Analysis

        Compute LOO attributions for a trained model:
        - Apply ablation to each feature
        - Rank features by importance
        - Visualize attribution magnitudes

        ### Exercise 2: Integrated Gradients

        Compute path-integrated attributions:
        - Choose baseline and compute IG
        - Verify completeness (attributions sum to prediction diff)
        - Explore effect of number of steps on accuracy

        ### Exercise 3: SHAP Approximation

        Approximate Shapley values:
        - Compute SHAP with sampling
        - Create force plot for a single prediction
        - Generate beeswarm plot for dataset-level insights

        ### Exercise 4: Method Comparison

        Compare all three methods on the same predictions:
        - Compute LOO, IG, and SHAP attributions
        - Measure agreement across methods
        - Identify cases where methods disagree and explain why
        """,
        interactive_components: [
          "attribution_workspace"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "loo-analysis",
        title: "Leave-One-Out Feature Analysis",
        description: "Compute ablation-based feature importance and rank features",
        type: "interactive",
        estimated_duration: 20,
        success_criteria: %{loo_computed: true, features_ranked: true}
      },
      %{
        id: "integrated-gradients",
        title: "Integrated Gradients Computation",
        description: "Compute path-integrated attributions with completeness verification",
        type: "interactive",
        estimated_duration: 25,
        success_criteria: %{ig_computed: true, completeness_verified: true}
      },
      %{
        id: "shap-approximation",
        title: "SHAP Value Approximation",
        description: "Approximate Shapley values and create explanation visualizations",
        type: "interactive",
        estimated_duration: 25,
        success_criteria: %{shap_computed: true, force_plot_created: true}
      },
      %{
        id: "method-comparison",
        title: "Attribution Method Comparison",
        description: "Compare LOO, IG, and SHAP on the same model and analyze agreement",
        type: "project",
        estimated_duration: 25,
        success_criteria: %{
          all_methods_applied: true,
          agreement_analyzed: true,
          differences_explained: true
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      loo_explorer: %{
        type: "alpine_component",
        component: "LOOExplorer",
        props: %{feature_selector: true, bar_chart: true, baseline_selector: true}
      },
      integrated_gradients_visualizer: %{
        type: "alpine_component",
        component: "IntegratedGradientsVisualizer",
        props: %{path_visualization: true, step_slider: true, completeness_check: true}
      },
      shap_force_plot: %{
        type: "liveview_component",
        component: "SHAPForcePlot",
        props: %{waterfall_view: true, force_plot: true, feature_importance_bar: true}
      },
      method_comparison_dashboard: %{
        type: "liveview_component",
        component: "MethodComparisonDashboard",
        props: %{methods: ["loo", "ig", "shap"], agreement_heatmap: true, rank_correlation: true}
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "attribution_mastery",
        title: "Feature Attribution Mastery",
        type: "rubric",
        criteria: [
          %{
            aspect: "axiom_understanding",
            weight: 0.2,
            levels: ["novice", "proficient", "expert"]
          },
          %{aspect: "loo_application", weight: 0.2, levels: ["novice", "proficient", "expert"]},
          %{aspect: "ig_computation", weight: 0.2, levels: ["novice", "proficient", "expert"]},
          %{
            aspect: "shap_understanding",
            weight: 0.2,
            levels: ["novice", "proficient", "expert"]
          },
          %{aspect: "method_selection", weight: 0.2, levels: ["novice", "proficient", "expert"]}
        ]
      }
    ]
  end
end
