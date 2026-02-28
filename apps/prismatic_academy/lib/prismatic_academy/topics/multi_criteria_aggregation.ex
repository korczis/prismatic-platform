defmodule PrismaticAcademy.Topics.MultiCriteriaAggregation do
  @moduledoc """
  Multi-Criteria Aggregation - Decision Support with Pareto, Veto, and OWA

  Teaches multi-criteria decision making including Pareto optimization,
  veto rules, weighted aggregation, and ordered weighted averaging
  for complex decision support scenarios.
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "multi-criteria-aggregation",
    title: "Multi-Criteria Decision Aggregation",
    description:
      "Master multi-criteria decision making with Pareto filtering, veto rules, weighted aggregation, and OWA operators. Learn to combine conflicting objectives into defensible decisions.",
    category: :engineering,
    difficulty: :advanced,
    estimated_duration: 90,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "pareto-optimization-lab",
        "veto-rules-lab",
        "owa-aggregation-lab",
        "mcdm-comparison-lab"
      ],
      glossary: [
        "pareto-optimality",
        "pareto-frontier",
        "veto-rule",
        "ordered-weighted-averaging",
        "dominance-relation",
        "multi-criteria-decision"
      ],
      related_topics: [
        "decision-integrity",
        "feature-attribution",
        "distribution-drift-detection"
      ],
      prerequisites: [
        "decision-integrity"
      ]
    },
    content_sections: [
      "mcdm_foundations",
      "pareto_optimization",
      "veto_aggregation",
      "weighted_methods",
      "advanced_operators",
      "practical_exercises"
    ],
    learning_objectives: [
      "Understand multi-criteria decision making fundamentals",
      "Apply Pareto filtering to identify non-dominated solutions",
      "Implement veto rules for absolute constraint enforcement",
      "Use weighted aggregation and OWA for flexible combination",
      "Choose appropriate aggregation for different decision contexts"
    ],
    evidence_types: [
      "pareto_analysis",
      "veto_evaluation",
      "aggregation_comparison",
      "method_selection"
    ],
    success_criteria: %{
      pareto_computed: true,
      veto_applied: true,
      owa_implemented: true,
      method_comparison_completed: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      mcdm_foundations: %{
        title: "Multi-Criteria Decision Making",
        content: """
        ## When One Metric Isn't Enough

        Real decisions involve multiple, often conflicting objectives:

        | Decision | Objective 1 | Objective 2 | Conflict |
        |----------|-------------|-------------|----------|
        | **Hiring** | Skills score | Culture fit | Top skill ≠ best fit |
        | **Investment** | Return | Risk | High return = high risk |
        | **ML model** | Accuracy | Fairness | Perfect accuracy may be unfair |
        | **Engineering** | Performance | Cost | Better performance costs more |

        ### The Aggregation Challenge

        ```
        Given: n alternatives evaluated on m criteria
        Task: Combine m scores into a single ranking

        No universally "correct" aggregation exists (Arrow's impossibility theorem)
        Every method makes trade-off assumptions
        ```

        ### Method Taxonomy

        | Family | Methods | Key Property |
        |--------|---------|-------------|
        | **Dominance** | Pareto filtering | No trade-offs assumed |
        | **Compensatory** | Weighted sum, OWA | Poor in one = good in another |
        | **Non-compensatory** | Veto, lexicographic | Minimum requirements enforced |
        | **Outranking** | ELECTRE, PROMETHEE | Pairwise preference |
        """,
        interactive_components: [
          "mcdm_concept_explorer"
        ]
      },
      pareto_optimization: %{
        title: "Pareto Optimization",
        content: """
        ## Finding Non-Dominated Solutions

        ### Dominance Relation

        ```
        A dominates B if:
        • A is at least as good as B in ALL criteria
        • A is strictly better than B in AT LEAST one criterion

        Pareto-optimal: No other solution dominates it
        Pareto frontier: Set of all Pareto-optimal solutions
        ```

        ### Visual Interpretation (2 criteria)

        ```
        Maximize both criteria:

        Quality ↑
        │  ★ Pareto frontier
        │  ○ ★
        │    ○ ★
        │  ○   ○ ★
        │    ○   ○
        └──────────→ Cost (minimize)
        ```

        Points on the frontier represent optimal trade-offs.
        Points behind the frontier are dominated (improvable).

        ```elixir
        criteria = Nx.tensor([
          [100, 80],   # Alternative 0: cost=100, quality=80
          [150, 90],   # Alternative 1: cost=150, quality=90
          [120, 85],   # Alternative 2: cost=120, quality=85
          [180, 95]    # Alternative 3: cost=180, quality=95
        ])

        {:ok, result} = PrismaticAlgorithms.Aggregation.pareto_filter(criteria, [0])
        # minimize cost (column 0), maximize quality (column 1)
        # result.pareto_optimal - indices of non-dominated solutions
        ```

        ### Properties

        - **No assumptions**: Doesn't require weights or preferences
        - **Preserves trade-offs**: All valid compromises retained
        - **Minimal information**: Only ordinal comparisons needed
        - **Limitation**: May return many solutions (no single ranking)
        """,
        interactive_components: [
          "pareto_frontier_visualizer"
        ]
      },
      veto_aggregation: %{
        title: "Veto-Based Aggregation",
        content: """
        ## Enforcing Absolute Requirements

        ### Veto Rules

        ```
        Rule: If ANY criterion falls below its veto threshold, reject

        Even if all other criteria are excellent, one critical failure = rejection
        ```

        ### Veto + Aggregation

        ```elixir
        criteria_values = %{
          accuracy: 0.92,
          fairness: 0.35,      # Below veto threshold!
          latency: 0.88,
          interpretability: 0.75
        }

        veto_thresholds = %{
          accuracy: 0.80,
          fairness: 0.60,      # Veto: fairness must be >= 0.60
          latency: 0.50,
          interpretability: 0.40
        }

        {:ok, result} = PrismaticAlgorithms.Aggregation.veto_aggregate(
          criteria_values, veto_thresholds, weights
        )
        # result.vetoed = true (fairness below threshold)
        # result.veto_reasons = ["fairness below minimum threshold 0.60"]
        ```

        ### When to Use Veto Rules

        | Scenario | Veto Criterion | Threshold |
        |----------|---------------|-----------|
        | **Hiring** | Background check | Pass/fail |
        | **Medical device** | Safety | Regulatory minimum |
        | **Financial** | Compliance | Legal requirement |
        | **ML model** | Fairness | Disparate impact < 0.8 |

        ### Non-Compensatory Property

        Veto is **non-compensatory**: excellent performance in one area
        cannot compensate for critical failure in another. This is essential
        when minimum requirements are absolute.
        """,
        interactive_components: [
          "veto_constraint_builder"
        ]
      },
      weighted_methods: %{
        title: "Weighted Aggregation Methods",
        content: """
        ## Compensatory Combination

        ### Simple Weighted Sum

        ```
        S = Σᵢ wᵢ × cᵢ   where Σᵢ wᵢ = 1

        Properties:
        • Fully compensatory (good compensates bad)
        • Linear trade-offs
        • Weight = importance
        ```

        ### Weighted Product

        ```
        S = ∏ᵢ cᵢ^wᵢ

        Properties:
        • Penalizes zeros heavily (any cᵢ = 0 → S = 0)
        • Non-linear trade-offs
        • Scale-free (ratio-based)
        ```

        ### TOPSIS (Technique for Order of Preference)

        ```
        1. Normalize criteria matrix
        2. Apply weights
        3. Find ideal (best) and anti-ideal (worst) solutions
        4. Rank by relative closeness to ideal
        ```

        ### Weight Determination

        | Method | Approach | Subjectivity |
        |--------|----------|-------------|
        | **Equal weights** | All criteria equal | None |
        | **Expert judgment** | Domain experts assign | High |
        | **Pairwise comparison** | AHP method | Medium |
        | **Entropy method** | Information content | Low |
        | **Data-driven** | Regression from outcomes | Low |
        """,
        interactive_components: [
          "weight_comparison_tool"
        ]
      },
      advanced_operators: %{
        title: "Advanced Aggregation Operators",
        content: """
        ## Beyond Simple Weighted Sums

        ### Ordered Weighted Averaging (OWA)

        ```
        OWA(c₁, ..., cₙ) = Σⱼ wⱼ × c_(j)

        Where c_(j) is the j-th largest criterion value
        Weights are applied to SORTED values, not specific criteria
        ```

        OWA captures decision-maker attitude:
        - **Optimistic** (w₁ = 1, rest 0): Use best criterion only
        - **Pessimistic** (wₙ = 1, rest 0): Use worst criterion only
        - **Average** (all equal): Simple mean

        ### Choquet Integral

        Non-additive aggregation that captures interactions:
        ```
        Choquet captures: "accuracy AND fairness together" has different
        importance than sum of individual importances
        ```

        ### Method Comparison

        | Method | Interactions | Compensation | Complexity |
        |--------|-------------|-------------|------------|
        | **Weighted sum** | None | Full | Low |
        | **OWA** | Implicit | Controllable | Medium |
        | **Choquet** | Explicit | Flexible | High |
        | **Veto + weighted** | None | Partial | Low |
        """,
        interactive_components: [
          "owa_parameter_explorer"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Aggregation",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: Pareto Frontier Identification

        Find Pareto-optimal solutions in a multi-objective problem:
        - Define criteria (cost, quality, speed)
        - Identify dominated and non-dominated solutions
        - Visualize the Pareto frontier

        ### Exercise 2: Veto-Based Selection

        Apply veto rules to filter candidates:
        - Define minimum thresholds for each criterion
        - Identify vetoed alternatives
        - Combine veto with weighted aggregation for final ranking

        ### Exercise 3: Method Comparison

        Compare aggregation methods on the same decision problem:
        - Apply weighted sum, OWA, and Pareto + selection
        - Analyze how rankings differ across methods
        - Justify method choice for the decision context
        """,
        interactive_components: [
          "aggregation_workspace"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "pareto-frontier",
        title: "Pareto Frontier Identification",
        description: "Find and visualize non-dominated solutions in multi-objective problems",
        type: "interactive",
        estimated_duration: 25,
        success_criteria: %{pareto_identified: true, frontier_visualized: true}
      },
      %{
        id: "veto-selection",
        title: "Veto-Based Alternative Selection",
        description: "Apply veto rules and weighted aggregation for decision support",
        type: "interactive",
        estimated_duration: 25,
        success_criteria: %{veto_applied: true, ranking_produced: true}
      },
      %{
        id: "method-comparison",
        title: "Aggregation Method Comparison",
        description: "Compare multiple aggregation methods and justify method selection",
        type: "project",
        estimated_duration: 30,
        success_criteria: %{
          methods_compared: true,
          differences_analyzed: true,
          choice_justified: true
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      pareto_frontier_visualizer: %{
        type: "alpine_component",
        component: "ParetoFrontierVisualizer",
        props: %{dimensions: [2, 3], highlight_dominated: true, add_points: true}
      },
      veto_constraint_builder: %{
        type: "alpine_component",
        component: "VetoConstraintBuilder",
        props: %{criteria_sliders: true, veto_toggle: true, live_filtering: true}
      },
      owa_parameter_explorer: %{
        type: "liveview_component",
        component: "OWAParameterExplorer",
        props: %{weight_presets: ["optimistic", "pessimistic", "balanced"], live_ranking: true}
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "aggregation_mastery",
        title: "Multi-Criteria Aggregation Mastery",
        type: "rubric",
        criteria: [
          %{
            aspect: "pareto_understanding",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{aspect: "veto_application", weight: 0.25, levels: ["novice", "proficient", "expert"]},
          %{aspect: "method_selection", weight: 0.25, levels: ["novice", "proficient", "expert"]},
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
