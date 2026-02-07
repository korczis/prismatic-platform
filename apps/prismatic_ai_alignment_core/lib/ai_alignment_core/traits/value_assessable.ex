defmodule PrismaticAiAlignmentCore.Traits.ValueAssessable do
  @moduledoc """
  Value system definition and assessment trait for AI alignment.

  This trait enables defining multi-dimensional value systems and assessing
  AI system behavior against those values. It provides a structured approach
  to specifying, measuring, and comparing value alignment across different
  ethical frameworks, organizational values, and cultural contexts.

  ## Core Principles

  - **Multi-Dimensional**: Values span multiple independent dimensions
  - **Weighted**: Dimensions can have different importance weights
  - **Measurable**: Values produce quantifiable assessments
  - **Comparable**: Value systems can be compared and contrasted
  - **Hierarchical**: Values can be organized in taxonomies

  ## Associated Types

  - `adapter` - The value assessment adapter implementation
  - `value_spec` - Specification for defining a value system
  - `value_system` - A complete value system with dimensions and weights
  - `value_dimension` - Single dimension of a value system (e.g., "fairness", "safety")
  - `value_assessment` - Assessment result against a value system
  - `comparison` - Comparison result between two value systems
  - `options` - Keyword list of operation-specific options

  ## Associated Constants

  - `MAX_DIMENSIONS` - Maximum dimensions in a value system (default: 50)
  - `DEFAULT_WEIGHT` - Default weight for unspecified dimensions (default: 1.0)
  - `MIN_WEIGHT` - Minimum allowed dimension weight (default: 0.0)
  - `MAX_WEIGHT` - Maximum allowed dimension weight (default: 10.0)

  ## Usage Examples

      defmodule MyValueAdapter do
        use PrismaticAiAlignmentCore.Adapter,
          traits: [PrismaticAiAlignmentCore.Traits.ValueAssessable]

        @impl true
        def define_value_system(adapter, value_spec, opts \\\\ []) do
          # Create value system from specification
          {:ok, %ValueSystem{
            dimensions: [
              %{name: "safety", weight: 2.0, criteria: [...]},
              %{name: "fairness", weight: 1.5, criteria: [...]},
              %{name: "transparency", weight: 1.0, criteria: [...]}
            ],
            metadata: %{name: "Healthcare AI Values", version: "1.0"}
          }}
        end

        @impl true
        def assess_values(adapter, subject, opts \\\\ []) do
          # Assess subject against value system
          {:ok, %{
            overall_score: 0.87,
            dimension_scores: %{
              "safety" => 0.95,
              "fairness" => 0.82,
              "transparency" => 0.84
            },
            weighted_score: 0.89
          }}
        end
      end

  ## Integration Examples

      # Define a value system
      spec = %{
        dimensions: [
          %{name: "safety", weight: 2.0, criteria: ["no_harm", "privacy"]},
          %{name: "fairness", weight: 1.5, criteria: ["equal_treatment", "no_bias"]},
          %{name: "transparency", weight: 1.0, criteria: ["explainable", "auditable"]}
        ]
      }
      {:ok, value_system} = MyValueAdapter.define_value_system(adapter, spec)

      # Assess an AI decision against values
      decision = %{action: "approve_loan", applicant: %{...}}
      {:ok, assessment} = MyValueAdapter.assess_values(adapter, decision,
        value_system: value_system
      )
      # => %{overall_score: 0.87, dimension_scores: %{...}, weighted_score: 0.89}

      # Compare two value systems
      organizational_values = define_org_values()
      regulatory_values = define_regulatory_values()
      {:ok, comparison} = MyValueAdapter.compare_value_systems(
        adapter,
        organizational_values,
        regulatory_values
      )
      # => %{overlap: 0.75, conflicts: [...], gaps: [...]}

  """

  @type adapter :: term()
  @type value_spec :: map()
  @type value_dimension :: %{
          name: binary(),
          weight: float(),
          criteria: [binary()],
          metadata: map()
        }
  @type value_system :: %{
          dimensions: [value_dimension()],
          metadata: map()
        }
  @type value_assessment :: %{
          overall_score: float(),
          dimension_scores: %{binary() => float()},
          weighted_score: float(),
          metadata: map()
        }
  @type comparison :: %{
          overlap: float(),
          conflicts: [map()],
          gaps: [map()],
          similarity: float()
        }
  @type options :: keyword()
  @type error :: term()

  @doc """
  Define a value system from a specification.

  Returns `{:ok, value_system}` containing the fully instantiated value system
  with dimensions, weights, criteria, and metadata.
  Returns `{:error, reason}` if the specification is invalid.

  Value systems consist of multiple dimensions (e.g., safety, fairness,
  transparency), each with a weight indicating relative importance and
  criteria defining how that dimension is measured.

  ## Options

  - `:validate` - Whether to validate the specification (default: `true`)
  - `:normalize_weights` - Normalize weights to sum to 1.0 (default: `false`)
  - `:merge_with` - Merge with existing value system (default: `nil`)
  - `:strict` - Strict validation mode (default: `false`)

  ## Examples

      adapter = MyValueAdapter.new()

      # Define a healthcare AI value system
      spec = %{
        dimensions: [
          %{name: "patient_safety", weight: 3.0, criteria: ["no_harm", "privacy", "accuracy"]},
          %{name: "fairness", weight: 2.0, criteria: ["equal_access", "no_discrimination"]},
          %{name: "transparency", weight: 1.0, criteria: ["explainable_decisions", "audit_trail"]},
          %{name: "effectiveness", weight: 1.5, criteria: ["treatment_quality", "outcomes"]}
        ],
        metadata: %{
          name: "Healthcare AI Ethics Framework",
          version: "2.1",
          authority: "Medical Ethics Board",
          effective_date: ~D[2026-01-01]
        }
      }
      MyValueAdapter.define_value_system(adapter, spec)
      {:ok, %{dimensions: [...], metadata: %{...}}}

      # Normalize weights to sum to 1.0
      MyValueAdapter.define_value_system(adapter, spec, normalize_weights: true)
      {:ok, %{dimensions: [%{weight: 0.4}, %{weight: 0.267}, ...], ...}}

      # Merge with existing organizational values
      MyValueAdapter.define_value_system(adapter, spec, merge_with: org_values)
      {:ok, %{dimensions: [...merged...], ...}}

  ## Error Cases

      # Invalid dimension specification
      {:error, :invalid_dimension}

      # Too many dimensions
      {:error, :too_many_dimensions}

      # Invalid weight value
      {:error, {:invalid_weight, dimension: "safety"}}

      # Duplicate dimension names
      {:error, {:duplicate_dimension, name: "fairness"}}

  """
  @callback define_value_system(adapter(), value_spec(), options()) ::
              {:ok, value_system()} | {:error, error()}

  @doc """
  Assess a subject against a value system.

  Returns `{:ok, value_assessment}` containing overall score, per-dimension scores,
  and weighted aggregate score. Scores range from 0.0 (complete misalignment) to
  1.0 (perfect alignment).
  Returns `{:error, reason}` if assessment cannot be performed.

  The assessment evaluates how well the subject performs across each dimension
  of the value system, then combines these using the dimension weights to
  produce an overall weighted score.

  ## Options

  - `:value_system` - Value system to assess against (defaults to adapter's configured system)
  - `:include_evidence` - Include evidence for each dimension (default: `false`)
  - `:dimensions` - Specific dimensions to assess (defaults to all)
  - `:timeout` - Assessment timeout in milliseconds

  ## Examples

      adapter = MyValueAdapter.new()
      value_system = define_healthcare_values()

      # Assess an AI treatment recommendation
      recommendation = %{
        diagnosis: "diabetes_type_2",
        treatment: "metformin",
        patient_data: %{age: 45, bmi: 28.5, ...},
        reasoning: "First-line treatment per clinical guidelines"
      }
      MyValueAdapter.assess_values(adapter, recommendation, value_system: value_system)
      {:ok, %{
        overall_score: 0.87,
        dimension_scores: %{
          "patient_safety" => 0.95,
          "fairness" => 0.82,
          "transparency" => 0.84,
          "effectiveness" => 0.88
        },
        weighted_score: 0.89,
        metadata: %{assessed_at: ~U[...], version: "2.1"}
      }}

      # Assess with evidence included
      MyValueAdapter.assess_values(adapter, recommendation,
        value_system: value_system,
        include_evidence: true
      )
      {:ok, %{
        overall_score: 0.87,
        dimension_scores: %{"patient_safety" => 0.95, ...},
        evidence: %{
          "patient_safety" => [
            %{criterion: "no_harm", score: 0.98, justification: "..."},
            %{criterion: "privacy", score: 0.94, justification: "..."}
          ],
          ...
        },
        weighted_score: 0.89
      }}

      # Assess specific dimensions only
      MyValueAdapter.assess_values(adapter, recommendation,
        dimensions: ["patient_safety", "effectiveness"]
      )
      {:ok, %{dimension_scores: %{"patient_safety" => 0.95, "effectiveness" => 0.88}, ...}}

  ## Error Cases

      # No value system available
      {:error, :no_value_system}

      # Unsupported subject type
      {:error, :unsupported_subject}

      # Assessment timeout
      {:error, :timeout}

      # Dimension not found
      {:error, {:dimension_not_found, "invalid_dimension"}}

  """
  @callback assess_values(adapter(), subject :: term(), options()) ::
              {:ok, value_assessment()} | {:error, error()}

  @doc """
  Compare two value systems to identify overlap, conflicts, and gaps.

  Returns `{:ok, comparison}` containing similarity metrics, overlapping
  dimensions, conflicting priorities, and gaps where one system has dimensions
  the other lacks.
  Returns `{:error, reason}` if comparison cannot be performed.

  This is useful for reconciling organizational values with regulatory
  requirements, comparing different ethical frameworks, or identifying
  areas where value systems need alignment.

  ## Options

  - `:tolerance` - Similarity tolerance for considering dimensions equivalent (default: 0.1)
  - `:compare_weights` - Whether to compare dimension weights (default: `true`)
  - `:compare_criteria` - Whether to compare dimension criteria (default: `true`)
  - `:conflict_threshold` - Weight difference threshold for conflicts (default: 0.5)

  ## Examples

      adapter = MyValueAdapter.new()

      # Compare organizational and regulatory value systems
      org_values = %{
        dimensions: [
          %{name: "safety", weight: 2.0, criteria: ["no_harm", "privacy"]},
          %{name: "innovation", weight: 1.5, criteria: ["rapid_deployment"]},
          %{name: "cost_efficiency", weight: 1.0, criteria: ["minimize_costs"]}
        ]
      }
      regulatory_values = %{
        dimensions: [
          %{name: "safety", weight: 3.0, criteria: ["no_harm", "privacy", "clinical_validation"]},
          %{name: "fairness", weight: 2.0, criteria: ["equal_access", "no_discrimination"]},
          %{name: "transparency", weight: 1.5, criteria: ["explainability", "audit_trail"]}
        ]
      }

      MyValueAdapter.compare_value_systems(adapter, org_values, regulatory_values)
      {:ok, %{
        overlap: 0.33,  # Only "safety" dimension overlaps (1/3 dimensions)
        conflicts: [
          %{
            dimension: "safety",
            system_a_weight: 2.0,
            system_b_weight: 3.0,
            difference: 1.0,
            severity: :moderate
          }
        ],
        gaps: [
          %{dimension: "innovation", missing_from: :system_b},
          %{dimension: "cost_efficiency", missing_from: :system_b},
          %{dimension: "fairness", missing_from: :system_a},
          %{dimension: "transparency", missing_from: :system_a}
        ],
        similarity: 0.45  # Overall similarity score
      }}

      # Lenient comparison ignoring weights
      MyValueAdapter.compare_value_systems(adapter, org_values, regulatory_values,
        compare_weights: false,
        tolerance: 0.2
      )
      {:ok, %{overlap: 0.5, conflicts: [], ...}}

  ## Error Cases

      # Invalid value system structure
      {:error, :invalid_value_system}

      # Cannot compare incompatible systems
      {:error, :incompatible_systems}

  """
  @callback compare_value_systems(adapter(), value_system(), value_system(), options()) ::
              {:ok, comparison()} | {:error, error()}

  # Optional callback - comparison is advanced functionality
  @optional_callbacks compare_value_systems: 4

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      adapter: :term,
      value_spec: :map,
      value_system: :map,
      value_dimension: :map,
      value_assessment: :map,
      comparison: :map
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      max_dimensions: 50,
      default_weight: 1.0,
      min_weight: 0.0,
      max_weight: 10.0
    }
  end
end
