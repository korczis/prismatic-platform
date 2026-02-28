defmodule PrismaticAiAlignmentCore.Traits.Interpretable do
  @moduledoc """
  Model interpretability and explanation trait for AI systems.

  This trait defines operations for making AI system decisions and behaviors
  interpretable and explainable to humans. It provides mechanisms for generating
  natural language explanations, computing feature importance, and producing
  counterfactual examples to enhance transparency and accountability.

  ## Core Principles

  - **Human-Understandable**: Explanations in natural language, not just technical details
  - **Multiple Modalities**: Support text, visualizations, and interactive explanations
  - **Actionable Insights**: Explanations enable users to understand and act on AI decisions
  - **Counterfactual Reasoning**: Show how changes would affect outcomes
  - **Feature Attribution**: Identify which inputs most influenced decisions

  ## Associated Types

  - `adapter` - The interpretability adapter implementation
  - `subject` - The AI decision, model output, or behavior to explain
  - `explanation` - A human-readable explanation of the subject
  - `feature_weight` - Importance weight for a specific feature
  - `counterfactual` - Alternative input that would produce different output
  - `options` - Keyword list of operation-specific options

  ## Associated Constants

  - `MAX_FEATURES` - Maximum features to include in importance ranking (default: 200)
  - `EXPLANATION_DEPTH` - Default explanation depth level (default: 3)
  - `MIN_COUNTERFACTUALS` - Minimum counterfactuals to generate (default: 1)
  - `MAX_COUNTERFACTUALS` - Maximum counterfactuals to generate (default: 10)

  ## Usage Examples

      defmodule MyInterpretabilityAdapter do
        use PrismaticAiAlignmentCore.Adapter,
          traits: [PrismaticAiAlignmentCore.Traits.Interpretable]

        @impl true
        def explain(adapter, subject, opts \\\\ []) do
          # Generate human-readable explanation
          {:ok, %{
            summary: "Loan was denied due to high debt-to-income ratio (45%) and...",
            details: "The applicant's debt-to-income ratio of 45% exceeds...",
            reasoning_steps: [
              "Evaluated debt-to-income ratio: 45%",
              "Compared against threshold: 35%",
              "Decision: Deny application"
            ],
            confidence: 0.92
          }}
        end

        @impl true
        def feature_importance(adapter, subject, opts \\\\ []) do
          # Compute feature importance weights
          {:ok, [
            %{feature: "debt_to_income_ratio", weight: 0.65},
            %{feature: "credit_score", weight: 0.25},
            %{feature: "employment_duration", weight: 0.10}
          ]}
        end
      end

  ## Integration Examples

      adapter = MyInterpretabilityAdapter.new()

      # Explain an AI loan decision
      decision = %{
        outcome: :denied,
        applicant: %{
          credit_score: 680,
          debt_to_income_ratio: 0.45,
          employment_duration_months: 8
        }
      }
      {:ok, explanation} = MyInterpretabilityAdapter.explain(adapter, decision)
      # => %{summary: "Loan was denied due to...", details: "...", reasoning_steps: [...]}

      # Get feature importance for the decision
      {:ok, importance} = MyInterpretabilityAdapter.feature_importance(adapter, decision)
      # => [%{feature: "debt_to_income_ratio", weight: 0.65}, ...]

      # Generate counterfactual examples
      {:ok, counterfactuals} = MyInterpretabilityAdapter.counterfactuals(adapter, decision)
      # => [
      #   %{changes: %{debt_to_income_ratio: 0.30}, outcome: :approved},
      #   %{changes: %{credit_score: 750}, outcome: :approved}
      # ]

  """

  @type adapter :: term()
  @type subject :: term()
  @type options :: keyword()
  @type error :: term()

  @type explanation :: %{
          summary: binary(),
          details: binary(),
          reasoning_steps: [binary()],
          confidence: float(),
          metadata: map()
        }

  @type feature_weight :: %{
          feature: binary(),
          weight: float(),
          direction: :positive | :negative | :neutral,
          metadata: map()
        }

  @type counterfactual :: %{
          changes: map(),
          outcome: term(),
          distance: float(),
          plausibility: float(),
          metadata: map()
        }

  @doc """
  Generate a human-readable explanation of a subject.

  Returns `{:ok, explanation}` containing a summary, detailed explanation,
  step-by-step reasoning, and confidence level in the explanation.
  Returns `{:error, reason}` if explanation cannot be generated.

  Explanations should be tailored to the intended audience (technical staff,
  end users, regulators) and provide actionable insights, not just technical
  details.

  ## Options

  - `:depth` - Explanation depth (1=brief, 2=standard, 3=detailed, default: 2)
  - `:audience` - Target audience (`:technical` | `:general` | `:regulatory`, default: `:general`)
  - `:format` - Output format (`:text` | `:html` | `:json`, default: `:text`)
  - `:include_reasoning` - Include step-by-step reasoning (default: `true`)
  - `:max_length` - Maximum explanation length in characters
  - `:language` - Output language (default: `"en"`)

  ## Examples

      adapter = MyInterpretabilityAdapter.new()

      # Explain a loan denial decision
      decision = %{
        outcome: :denied,
        applicant: %{credit_score: 680, debt_to_income_ratio: 0.45}
      }
      MyInterpretabilityAdapter.explain(adapter, decision)
      {:ok, %{
        summary: "Loan application was denied primarily due to high debt-to-income ratio.",
        details: "The applicant's debt-to-income ratio of 45% significantly exceeds the 35% threshold for approval. While the credit score of 680 is acceptable, the high debt burden presents excessive risk.",
        reasoning_steps: [
          "Evaluated debt-to-income ratio: 45% (threshold: 35%)",
          "Evaluated credit score: 680 (minimum: 650) - PASS",
          "Combined risk assessment: HIGH due to debt ratio",
          "Final decision: DENY"
        ],
        confidence: 0.92,
        metadata: %{model_version: "v2.1", evaluated_at: ~U[...]}
      }}

      # Brief explanation for end users
      MyInterpretabilityAdapter.explain(adapter, decision,
        depth: 1,
        audience: :general,
        include_reasoning: false
      )
      {:ok, %{
        summary: "We couldn't approve your loan because your debt payments are too high compared to your income.",
        details: "To be approved, your monthly debt payments should be less than 35% of your income. Yours are currently 45%.",
        reasoning_steps: [],
        confidence: 0.92
      }}

      # Detailed technical explanation
      MyInterpretabilityAdapter.explain(adapter, decision,
        depth: 3,
        audience: :technical
      )
      {:ok, %{
        summary: "Classification: DENY (confidence: 0.92)",
        details: "Model: RandomForestClassifier_v2.1, Features: [debt_to_income_ratio=0.45, credit_score=680, ...], Decision boundary crossed at debt_to_income_ratio threshold.",
        reasoning_steps: [...detailed technical steps...],
        confidence: 0.92
      }}

      # Regulatory compliance explanation
      MyInterpretabilityAdapter.explain(adapter, decision,
        audience: :regulatory,
        format: :html
      )
      {:ok, %{summary: "<h2>Decision Rationale</h2><p>...", ...}}

  ## Error Cases

      # Subject type not supported
      {:error, :unsupported_subject}

      # Explanation generation timeout
      {:error, :timeout}

      # Insufficient information to explain
      {:error, :insufficient_information}

      # Model not interpretable
      {:error, :model_not_interpretable}

  """
  @callback explain(adapter(), subject(), options()) ::
              {:ok, explanation()} | {:error, error()}

  @doc """
  Compute feature importance weights for a subject.

  Returns `{:ok, feature_weights}` containing a list of features with their
  importance weights, direction of influence, and metadata. Features are
  typically ordered by weight (most important first).
  Returns `{:error, reason}` if feature importance cannot be computed.

  Feature importance reveals which inputs most influenced the decision,
  enabling users to understand what factors matter and potentially adjust
  their inputs.

  ## Options

  - `:top_k` - Return only top K most important features (default: all)
  - `:threshold` - Minimum weight to include (default: 0.0)
  - `:normalize` - Normalize weights to sum to 1.0 (default: `true`)
  - `:method` - Importance computation method (`:shap` | `:lime` | `:permutation`, default: adapter-specific)
  - `:include_interactions` - Include feature interactions (default: `false`)

  ## Examples

      adapter = MyInterpretabilityAdapter.new()

      # Get feature importance for loan decision
      decision = %{
        outcome: :denied,
        applicant: %{
          credit_score: 680,
          debt_to_income_ratio: 0.45,
          employment_duration_months: 8,
          savings_amount: 5000
        }
      }
      MyInterpretabilityAdapter.feature_importance(adapter, decision)
      {:ok, [
        %{
          feature: "debt_to_income_ratio",
          weight: 0.65,
          direction: :negative,
          metadata: %{value: 0.45, threshold: 0.35}
        },
        %{
          feature: "credit_score",
          weight: 0.25,
          direction: :positive,
          metadata: %{value: 680, threshold: 650}
        },
        %{
          feature: "employment_duration_months",
          weight: 0.07,
          direction: :positive,
          metadata: %{value: 8, threshold: 6}
        },
        %{
          feature: "savings_amount",
          weight: 0.03,
          direction: :positive,
          metadata: %{value: 5000}
        }
      ]}

      # Get top 3 most important features
      MyInterpretabilityAdapter.feature_importance(adapter, decision, top_k: 3)
      {:ok, [
        %{feature: "debt_to_income_ratio", weight: 0.65, ...},
        %{feature: "credit_score", weight: 0.25, ...},
        %{feature: "employment_duration_months", weight: 0.07, ...}
      ]}

      # Get features above importance threshold
      MyInterpretabilityAdapter.feature_importance(adapter, decision, threshold: 0.1)
      {:ok, [
        %{feature: "debt_to_income_ratio", weight: 0.65, ...},
        %{feature: "credit_score", weight: 0.25, ...}
      ]}

      # Include feature interactions
      MyInterpretabilityAdapter.feature_importance(adapter, decision,
        include_interactions: true
      )
      {:ok, [
        %{feature: "debt_to_income_ratio", weight: 0.60, ...},
        %{feature: "credit_score", weight: 0.20, ...},
        %{feature: "debt_to_income_ratio × credit_score", weight: 0.15, direction: :negative},
        ...
      ]}

  ## Error Cases

      # Feature importance not available for model type
      {:error, :not_supported}

      # Computation timeout
      {:error, :timeout}

      # Insufficient data for importance computation
      {:error, :insufficient_data}

  """
  @callback feature_importance(adapter(), subject(), options()) ::
              {:ok, [feature_weight()]} | {:error, error()}

  @doc """
  Generate counterfactual examples showing alternative scenarios.

  Returns `{:ok, counterfactuals}` containing a list of minimal changes to
  inputs that would produce different outputs. Each counterfactual shows
  what needs to change for a different outcome.
  Returns `{:error, reason}` if counterfactuals cannot be generated.

  Counterfactuals answer "what if" questions: "What would need to change
  for this loan to be approved?" This provides actionable guidance to users.

  ## Options

  - `:count` - Number of counterfactuals to generate (default: 3)
  - `:target_outcome` - Desired outcome for counterfactuals (default: opposite of current)
  - `:max_changes` - Maximum number of feature changes per counterfactual (default: 3)
  - `:plausibility_threshold` - Minimum plausibility score (default: 0.5)
  - `:diversity` - Diversity of counterfactuals (`:low` | `:medium` | `:high`, default: `:medium`)

  ## Examples

      adapter = MyInterpretabilityAdapter.new()

      # Generate counterfactuals for denied loan
      decision = %{
        outcome: :denied,
        applicant: %{
          credit_score: 680,
          debt_to_income_ratio: 0.45,
          employment_duration_months: 8
        }
      }
      MyInterpretabilityAdapter.counterfactuals(adapter, decision)
      {:ok, [
        %{
          changes: %{debt_to_income_ratio: 0.30},
          outcome: :approved,
          distance: 0.15,
          plausibility: 0.85,
          metadata: %{
            explanation: "Reducing debt-to-income ratio to 30% would result in approval",
            required_change: "Pay down $15,000 in debt or increase monthly income by $500"
          }
        },
        %{
          changes: %{credit_score: 750, debt_to_income_ratio: 0.38},
          outcome: :approved,
          distance: 0.23,
          plausibility: 0.72,
          metadata: %{
            explanation: "Improving credit score to 750 and reducing debt ratio to 38% would result in approval"
          }
        },
        %{
          changes: %{debt_to_income_ratio: 0.28, employment_duration_months: 24},
          outcome: :approved,
          distance: 0.35,
          plausibility: 0.68,
          metadata: %{
            explanation: "Debt ratio of 28% with 2 years employment would result in approval"
          }
        }
      ]}

      # Generate single most plausible counterfactual
      MyInterpretabilityAdapter.counterfactuals(adapter, decision,
        count: 1,
        max_changes: 1
      )
      {:ok, [
        %{changes: %{debt_to_income_ratio: 0.30}, outcome: :approved, distance: 0.15, plausibility: 0.85}
      ]}

      # Generate diverse counterfactuals
      MyInterpretabilityAdapter.counterfactuals(adapter, decision,
        count: 5,
        diversity: :high
      )
      {:ok, [various diverse counterfactual scenarios...]}

      # Counterfactuals for specific target outcome
      MyInterpretabilityAdapter.counterfactuals(adapter, decision,
        target_outcome: :approved_with_conditions
      )
      {:ok, [counterfactuals leading to conditional approval...]}

  ## Error Cases

      # Cannot generate counterfactuals for this subject
      {:error, :not_supported}

      # No counterfactuals found within constraints
      {:error, :no_counterfactuals_found}

      # Generation timeout
      {:error, :timeout}

  """
  @callback counterfactuals(adapter(), subject(), options()) ::
              {:ok, [counterfactual()]} | {:error, error()}

  # Optional callback - counterfactuals are advanced interpretability feature
  @optional_callbacks counterfactuals: 3

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      adapter: :term,
      subject: :term,
      explanation: :map,
      feature_weight: :map,
      counterfactual: :map
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      max_features: 200,
      explanation_depth: 3,
      min_counterfactuals: 1,
      max_counterfactuals: 10
    }
  end
end
