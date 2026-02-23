defmodule PrismaticAcademy.Topics.CounterfactualGeneration do
  @moduledoc """
  Counterfactual Generation - Explainable AI through "What-If" Analysis

  Teaches learners to generate minimal-change counterfactual explanations
  that reveal how to change a model's decision, with actionability
  constraints and plausibility validation.
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "counterfactual-generation",
    title: "Counterfactual Explanations for Explainable AI",
    description:
      "Learn to generate 'what-if' explanations that show the minimal changes needed to flip a model's decision. Master constrained optimization, actionability constraints, and plausibility validation.",
    category: :ai,
    difficulty: :advanced,
    estimated_duration: 90,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "minimal-change-counterfactual-lab",
        "actionability-constraints-lab",
        "plausibility-validation-lab",
        "diverse-counterfactual-lab"
      ],
      glossary: [
        "counterfactual-explanation",
        "minimal-perturbation",
        "actionability-constraint",
        "plausibility-check",
        "projected-gradient-descent",
        "recourse"
      ],
      related_topics: [
        "sensitivity-analysis",
        "feature-attribution",
        "decision-integrity"
      ],
      prerequisites: [
        "sensitivity-analysis"
      ]
    },
    content_sections: [
      "counterfactual_foundations",
      "optimization_approach",
      "actionability_constraints",
      "plausibility_validation",
      "diversity_and_recourse",
      "practical_exercises"
    ],
    learning_objectives: [
      "Understand counterfactual explanations as a form of explainability",
      "Formulate counterfactual generation as constrained optimization",
      "Apply actionability constraints for real-world applicability",
      "Validate plausibility of generated counterfactuals",
      "Generate diverse sets of counterfactual explanations"
    ],
    evidence_types: [
      "counterfactual_generation",
      "constraint_satisfaction",
      "plausibility_evaluation",
      "diversity_assessment"
    ],
    success_criteria: %{
      counterfactual_generated: true,
      constraints_applied: true,
      plausibility_verified: true,
      diversity_achieved: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      counterfactual_foundations: %{
        title: "Counterfactual Explanations",
        content: """
        ## "What Would Need to Change?"

        A counterfactual explanation answers: "What minimal change to the input
        would produce a different decision?"

        ```
        Original: Loan denied (score 0.35, threshold 0.5)
        Counterfactual: "If your income were $5,000 higher, the loan would be approved"
        ```

        ### Formal Definition

        ```
        Counterfactual: x' = argmin ‖x' - x‖_p
                        subject to: f(x') crosses threshold T
                                    x' satisfies constraints C

        Where:
        • x is the original input (denied applicant)
        • x' is the counterfactual (what would get approved)
        • ‖·‖_p measures how much changed (L1 for sparsity, L2 for smoothness)
        • T is the decision threshold
        • C are real-world constraints
        ```

        ### Why Counterfactuals Matter

        | Stakeholder | Value |
        |-------------|-------|
        | **End users** | Actionable recourse ("what to change") |
        | **Regulators** | Right to explanation (GDPR Article 22) |
        | **Model developers** | Debug model behavior |
        | **Domain experts** | Validate model logic |

        ### Properties of Good Counterfactuals

        1. **Minimal**: Smallest possible change
        2. **Actionable**: Changes are feasible (can't change age backward)
        3. **Plausible**: Result looks like real data
        4. **Sparse**: Few features changed
        5. **Diverse**: Multiple paths to desired outcome
        """,
        interactive_components: [
          "counterfactual_concept_explorer"
        ]
      },
      optimization_approach: %{
        title: "Optimization Approach",
        content: """
        ## Projected Gradient Descent

        ### Algorithm

        ```
        1. Initialize: x' = x (start from original)
        2. Compute gradient: g = ∇_{x'} L(x', x, f, T)
        3. Update: x' = x' - η × g
        4. Project: x' = project(x', constraints)
        5. Check: if f(x') crossed T and converged, return x'
        6. Repeat from step 2
        ```

        ### Loss Function

        ```
        L(x', x, f, T) = λ₁ ‖x' - x‖_p  +  λ₂ max(0, T - f(x'))
                          ⎣⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎦     ⎣⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎽⎦
                           Distance cost         Threshold crossing cost
        ```

        ```elixir
        model_fn = fn x -> compute_loan_score(x) end
        input = Nx.tensor([0.3, 0.5, 0.2, 0.1])  # applicant features
        constraints = %{
          frozen_features: [3],  # can't change age
          bounds: %{0 => {0.0, 1.0}},
          actionable_directions: %{1 => :increase}  # income can only increase
        }

        {:ok, result} = PrismaticAlgorithms.Counterfactual.minimal_change_counterfactual(
          model_fn, input, 0.5, constraints,
          direction: :increase, max_iterations: 100
        )

        # result.counterfactual - the modified input that crosses threshold
        # result.perturbation - what changed
        # result.distance - how much changed
        # result.converged - whether optimization succeeded
        ```

        ### Convergence Considerations

        | Parameter | Effect |
        |-----------|--------|
        | **Step size (η)** | Too large: oscillation. Too small: slow convergence |
        | **λ₁ / λ₂ ratio** | Balances minimality vs threshold crossing |
        | **Max iterations** | Safety bound on computation |
        | **Tolerance** | When to stop (change < tolerance) |
        """,
        interactive_components: [
          "optimization_stepper",
          "loss_landscape_visualizer"
        ]
      },
      actionability_constraints: %{
        title: "Actionability Constraints",
        content: """
        ## Making Counterfactuals Realistic

        ### Types of Constraints

        **Frozen Features**: Cannot be changed at all
        ```
        Age, ethnicity, historical events → frozen_features: [idx_age, idx_ethnicity]
        ```

        **Directional Constraints**: Can only change in one direction
        ```
        Education level: can increase, never decrease
        Criminal record: cannot be undone
        actionable_directions: %{idx_education => :increase}
        ```

        **Bounded Constraints**: Must stay within valid ranges
        ```
        Credit score: [300, 850]
        Income: [0, ∞)
        bounds: %{idx_credit => {300, 850}}
        ```

        **Causal Constraints**: Changes must respect causal relationships
        ```
        If education increases, income should plausibly increase too
        (Requires causal graph knowledge)
        ```

        ### Why Actionability Matters

        Without constraints, counterfactuals might suggest:
        - "Be 10 years younger" (impossible)
        - "Have a different ethnicity" (illegal to consider)
        - "Reduce your debt to -$5000" (nonsensical)

        Good counterfactuals provide **algorithmic recourse**: actionable steps
        a person can actually take to change an outcome.
        """,
        interactive_components: [
          "constraint_builder_tool"
        ]
      },
      plausibility_validation: %{
        title: "Plausibility Validation",
        content: """
        ## Ensuring Counterfactuals Are Realistic

        ### The Plausibility Problem

        A minimal-distance counterfactual might be mathematically valid but
        unrealistic. Example: "Change your income from $40K to $40,001"
        might cross the threshold but represents an implausible data point.

        ### Plausibility Checks

        ```elixir
        {:ok, plausibility} = PrismaticAlgorithms.Counterfactual.Plausibility.check(
          counterfactual,
          training_data,
          method: :density_based
        )
        # plausibility.score - how realistic (0-1)
        # plausibility.nearest_neighbor_distance - distance to closest real example
        # plausibility.in_distribution - whether within data manifold
        ```

        ### Plausibility Methods

        | Method | Measures | Computational Cost |
        |--------|----------|--------------------|
        | **k-NN distance** | Distance to nearest real examples | O(n) |
        | **Density estimation** | Likelihood under data distribution | Medium |
        | **Autoencoder reconstruction** | Reconstruction error | High |
        | **Feature correlation** | Statistical consistency | Low |

        ### Balancing Minimality and Plausibility

        ```
        Trade-off: Closest counterfactual may not be plausible
                   Most plausible change may not be minimal

        Solution: Multi-objective optimization
        L = λ_distance × ‖x' - x‖ + λ_plausibility × (1 - plausibility(x'))
        ```
        """,
        interactive_components: [
          "plausibility_checker"
        ]
      },
      diversity_and_recourse: %{
        title: "Diverse Counterfactuals & Algorithmic Recourse",
        content: """
        ## Multiple Paths to Change

        ### Why Diversity Matters

        One counterfactual gives one path. Diverse counterfactuals give choices:

        ```
        Path 1: "Increase income by $10K" (effort: high, time: 1 year)
        Path 2: "Pay off $5K debt" (effort: medium, time: 6 months)
        Path 3: "Get additional qualification" (effort: high, time: 2 years)
        ```

        ### Diversity Metrics

        ```
        Diversity = (1/k²) Σᵢ Σⱼ ‖x'ᵢ - x'ⱼ‖

        Maximize diversity while maintaining:
        • All counterfactuals cross the threshold
        • All satisfy actionability constraints
        • All are plausible
        ```

        ### Algorithmic Recourse

        The ultimate goal: provide people with actionable steps to achieve
        a favorable decision, while respecting their constraints and preferences.

        | Recourse Property | Description |
        |-------------------|-------------|
        | **Validity** | Counterfactual actually changes decision |
        | **Actionability** | Changes are feasible for the individual |
        | **Stability** | Recourse survives model updates |
        | **Fairness** | Equal recourse burden across groups |
        """,
        interactive_components: [
          "diverse_counterfactual_generator"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Counterfactual Generation",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: Minimal Change Counterfactual

        Generate a counterfactual for a denied loan application:
        - Define the model and threshold
        - Generate unconstrained counterfactual
        - Measure distance and verify threshold crossing

        ### Exercise 2: Constrained Counterfactuals

        Add real-world constraints and regenerate:
        - Freeze age and ethnicity features
        - Add directional constraints on education
        - Compare constrained vs unconstrained results

        ### Exercise 3: Plausibility Validation

        Validate generated counterfactuals:
        - Check against training data distribution
        - Compute plausibility scores
        - Identify and reject implausible counterfactuals

        ### Exercise 4: Diverse Recourse

        Generate diverse counterfactual sets:
        - Produce 5+ different counterfactuals
        - Measure diversity and coverage
        - Present as actionable recourse options
        """,
        interactive_components: [
          "counterfactual_workspace"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "minimal-change-cf",
        title: "Minimal Change Counterfactual",
        description: "Generate the smallest perturbation that changes a model decision",
        type: "interactive",
        estimated_duration: 20,
        success_criteria: %{
          counterfactual_generated: true,
          threshold_crossed: true,
          distance_measured: true
        }
      },
      %{
        id: "constrained-cf",
        title: "Constrained Counterfactual Generation",
        description: "Apply actionability constraints and generate realistic counterfactuals",
        type: "interactive",
        estimated_duration: 25,
        success_criteria: %{constraints_defined: true, actionable_cf_generated: true}
      },
      %{
        id: "diverse-recourse",
        title: "Diverse Counterfactual Recourse",
        description: "Generate diverse, plausible counterfactual sets as recourse options",
        type: "project",
        estimated_duration: 30,
        success_criteria: %{
          diversity_achieved: true,
          plausibility_verified: true,
          recourse_presented: true
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      optimization_stepper: %{
        type: "alpine_component",
        component: "OptimizationStepper",
        props: %{show_gradient: true, step_by_step: true, loss_plot: true}
      },
      constraint_builder_tool: %{
        type: "alpine_component",
        component: "ConstraintBuilder",
        props: %{frozen_features: true, directional: true, bounds: true}
      },
      diverse_counterfactual_generator: %{
        type: "liveview_component",
        component: "DiverseCounterfactualGenerator",
        props: %{max_counterfactuals: 10, diversity_metric: true, recourse_view: true}
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "counterfactual_mastery",
        title: "Counterfactual Generation Mastery",
        type: "rubric",
        criteria: [
          %{
            aspect: "optimization_understanding",
            weight: 0.2,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "constraint_handling",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "plausibility_validation",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{aspect: "recourse_design", weight: 0.3, levels: ["novice", "proficient", "expert"]}
        ]
      }
    ]
  end
end
