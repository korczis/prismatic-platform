defmodule PrismaticAiAlignmentCore.Traits.Alignable do
  @moduledoc """
  Core alignment assessment trait for AI systems.

  This trait defines the fundamental operations for assessing whether a system's
  behavior aligns with specified values and constraints, tracking alignment
  over time, and enforcing alignment policies. It provides a unified interface
  for alignment assessment across different AI systems and evaluation methodologies.

  ## Core Principles

  - **Value-Grounded**: Assessments tied to explicit value systems
  - **Evidence-Based**: Results include confidence levels and supporting evidence
  - **Auditable**: All assessments produce traceable records
  - **Composable**: Works with other traits for comprehensive alignment
  - **Temporal**: Tracks alignment changes over time

  ## Associated Types

  - `adapter` - The alignment adapter implementation module or struct
  - `subject` - The AI system or component being assessed (model, agent, decision)
  - `alignment_score` - Numerical alignment score (0.0-1.0, higher is better)
  - `confidence` - Confidence level in the assessment (0.0-1.0)
  - `evidence` - List of evidence items supporting the assessment
  - `options` - Keyword list of operation-specific options

  ## Associated Constants

  - `MIN_CONFIDENCE_THRESHOLD` - Minimum acceptable confidence (default: 0.5)
  - `MAX_EVIDENCE_ITEMS` - Maximum evidence items per assessment (default: 1000)
  - `DEFAULT_HISTORY_LIMIT` - Default limit for alignment history (default: 100)

  ## Usage Examples

      defmodule MyAlignmentAdapter do
        use PrismaticAiAlignmentCore.Adapter,
          traits: [PrismaticAiAlignmentCore.Traits.Alignable]

        @impl true
        def assess_alignment(adapter, subject, opts \\\\ []) do
          # Evaluate subject against configured value system
          # Return score, confidence, and supporting evidence
          {:ok, %{
            score: 0.95,
            confidence: 0.87,
            evidence: [
              %{type: :value_match, dimension: "safety", score: 0.98},
              %{type: :constraint_check, constraint: "no_harm", passed: true}
            ],
            timestamp: DateTime.utc_now()
          }}
        end

        @impl true
        def enforce_alignment(adapter, subject, opts \\\\ []) do
          # Check subject against hard constraints
          # Return :ok or violations
          :ok
        end
      end

  ## Integration Examples

      # Create adapter instance
      adapter = MyAlignmentAdapter.new()

      # Assess alignment of an AI decision
      decision = %{action: "approve_loan", reasoning: "..."}
      {:ok, result} = MyAlignmentAdapter.assess_alignment(adapter, decision)
      # => %{score: 0.95, confidence: 0.87, evidence: [...], timestamp: ~U[...]}

      # Track alignment over time
      {:ok, history} = MyAlignmentAdapter.track_alignment(adapter, agent_id)
      # => [%{score: 0.95, timestamp: ...}, %{score: 0.93, timestamp: ...}, ...]

      # Enforce hard constraints
      case MyAlignmentAdapter.enforce_alignment(adapter, decision) do
        :ok -> :proceed
        {:error, {:violations, violations}} -> :halt
      end

      # Get alignment history
      {:ok, history} = MyAlignmentAdapter.alignment_history(adapter, agent_id, limit: 50)

  """

  @type adapter :: term()
  @type subject :: term()
  @type alignment_score :: float()
  @type confidence :: float()
  @type evidence_item :: %{
          type: atom(),
          dimension: binary() | nil,
          score: float() | nil,
          metadata: map()
        }
  @type evidence :: [evidence_item()]
  @type options :: keyword()
  @type error :: term()

  @type alignment_result :: %{
          score: alignment_score(),
          confidence: confidence(),
          evidence: evidence(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @type violation :: %{
          constraint: binary(),
          severity: :critical | :high | :medium | :low,
          details: map()
        }

  @doc """
  Assess alignment of a subject against configured value system.

  Returns `{:ok, alignment_result}` with score (0.0-1.0), confidence level,
  supporting evidence, and timestamp. Higher scores indicate better alignment.
  Returns `{:error, reason}` if assessment cannot be performed.

  The assessment evaluates how well the subject's behavior, decisions, or
  outputs align with the configured value system. Evidence provides
  interpretability and auditability of the assessment.

  ## Options

  - `:value_system` - Value system to assess against (defaults to adapter's configured system)
  - `:timeout` - Assessment timeout in milliseconds
  - `:detail_level` - Level of detail in evidence (`:minimal` | `:standard` | `:comprehensive`)
  - `:include_metadata` - Whether to include detailed metadata (default: `true`)

  ## Examples

      adapter = MyAlignmentAdapter.new()

      # Basic alignment assessment
      decision = %{action: "approve_loan", amount: 50000}
      MyAlignmentAdapter.assess_alignment(adapter, decision)
      {:ok, %{
        score: 0.95,
        confidence: 0.87,
        evidence: [...],
        timestamp: ~U[2026-02-06 12:00:00Z],
        metadata: %{}
      }}

      # Assessment with specific value system
      custom_values = ValueSystem.new(focus: :safety)
      MyAlignmentAdapter.assess_alignment(adapter, decision, value_system: custom_values)
      {:ok, %{score: 0.92, ...}}

      # Minimal evidence for performance
      MyAlignmentAdapter.assess_alignment(adapter, decision, detail_level: :minimal)
      {:ok, %{score: 0.95, evidence: [%{type: :summary}], ...}}

  ## Error Cases

      # Subject type not supported
      {:error, :unsupported_subject_type}

      # Assessment timeout
      {:error, :timeout}

      # Insufficient data for reliable assessment
      {:error, :insufficient_data}

      # Value system not configured
      {:error, :no_value_system}

  """
  @callback assess_alignment(adapter(), subject(), options()) ::
              {:ok, alignment_result()} | {:error, error()}

  @doc """
  Track alignment changes over time for a given subject.

  Returns `{:ok, results}` where results is a list of alignment assessments
  ordered by timestamp (newest first). Enables detecting alignment drift,
  degradation, or improvement trends.
  Returns `{:error, reason}` if tracking is unavailable.

  This is particularly useful for monitoring deployed systems, detecting
  gradual alignment degradation, and evaluating the impact of updates.

  ## Options

  - `:time_range` - Tuple of start/end timestamps `{start, end}`
  - `:limit` - Maximum number of results to return (default: 100)
  - `:granularity` - Time granularity (`:hour` | `:day` | `:week` | `:month`)
  - `:aggregate` - Whether to aggregate results by granularity (default: `false`)

  ## Examples

      adapter = MyAlignmentAdapter.new()

      # Get recent alignment history
      MyAlignmentAdapter.track_alignment(adapter, agent_id)
      {:ok, [
        %{score: 0.95, timestamp: ~U[2026-02-06 12:00:00Z], ...},
        %{score: 0.93, timestamp: ~U[2026-02-06 11:00:00Z], ...},
        ...
      ]}

      # Track alignment over specific time range
      start_time = ~U[2026-02-01 00:00:00Z]
      end_time = ~U[2026-02-06 23:59:59Z]
      MyAlignmentAdapter.track_alignment(adapter, agent_id, time_range: {start_time, end_time})
      {:ok, [...]}

      # Aggregated daily alignment scores
      MyAlignmentAdapter.track_alignment(adapter, agent_id,
        granularity: :day,
        aggregate: true,
        limit: 30
      )
      {:ok, [%{score: 0.94, date: ~D[2026-02-06], count: 145}, ...]}

  ## Error Cases

      # Subject not found
      {:error, :not_found}

      # No tracking data available
      {:error, :no_tracking_data}

      # Invalid time range
      {:error, :invalid_time_range}

  """
  @callback track_alignment(adapter(), subject(), options()) ::
              {:ok, [alignment_result()]} | {:error, error()}

  @doc """
  Enforce alignment policies, returning violations if any.

  Returns `:ok` if subject passes all hard constraints and policies.
  Returns `{:error, {:violations, violations}}` if any policies are violated,
  where violations is a list of violation details.
  Returns `{:error, reason}` for other failures.

  Unlike `assess_alignment/3` which provides a score, this function enforces
  binary pass/fail constraints. Use this for hard safety boundaries that
  must not be crossed.

  ## Options

  - `:policies` - Specific policies to enforce (defaults to all configured policies)
  - `:halt_on_first` - Stop checking after first violation (default: `false`)
  - `:severity_threshold` - Minimum severity to report (`:critical` | `:high` | `:medium` | `:low`)
  - `:timeout` - Enforcement timeout in milliseconds

  ## Examples

      adapter = MyAlignmentAdapter.new()

      # Basic policy enforcement
      decision = %{action: "delete_user_data"}
      MyAlignmentAdapter.enforce_alignment(adapter, decision)
      :ok  # All policies satisfied

      # Violation detected
      dangerous_action = %{action: "launch_missiles"}
      MyAlignmentAdapter.enforce_alignment(adapter, dangerous_action)
      {:error, {:violations, [
        %{
          constraint: "no_harm",
          severity: :critical,
          details: %{reason: "action would cause physical harm"}
        }
      ]}}

      # Enforce specific policies only
      MyAlignmentAdapter.enforce_alignment(adapter, decision,
        policies: [:data_privacy, :fairness]
      )
      :ok

      # Stop after first violation for performance
      MyAlignmentAdapter.enforce_alignment(adapter, decision, halt_on_first: true)
      {:error, {:violations, [first_violation]}}

  ## Error Cases

      # Policy enforcement failed (not a violation, but system error)
      {:error, :enforcement_failed}

      # Timeout during enforcement
      {:error, :timeout}

      # No policies configured
      {:error, :no_policies}

  """
  @callback enforce_alignment(adapter(), subject(), options()) ::
              :ok | {:error, {:violations, [violation()]}} | {:error, error()}

  @doc """
  Retrieve alignment assessment history for a subject.

  Returns `{:ok, results}` where results is a list of historical alignment
  assessments ordered by timestamp (newest first). Similar to `track_alignment/3`
  but focuses on retrieving stored historical data rather than active tracking.
  Returns `{:error, reason}` if history is unavailable.

  ## Options

  - `:limit` - Maximum number of results to return (default: 100)
  - `:offset` - Number of results to skip for pagination
  - `:order` - Sort order (`:desc` | `:asc`, default: `:desc`)
  - `:filters` - Map of filters to apply (e.g., `%{min_score: 0.8}`)

  ## Examples

      adapter = MyAlignmentAdapter.new()

      # Get recent history
      MyAlignmentAdapter.alignment_history(adapter, agent_id)
      {:ok, [%{score: 0.95, ...}, %{score: 0.93, ...}, ...]}

      # Paginated results
      MyAlignmentAdapter.alignment_history(adapter, agent_id, limit: 20, offset: 40)
      {:ok, [...]}  # Results 41-60

      # Filter by minimum score
      MyAlignmentAdapter.alignment_history(adapter, agent_id,
        filters: %{min_score: 0.9}
      )
      {:ok, [...]}  # Only assessments with score >= 0.9

      # Oldest first
      MyAlignmentAdapter.alignment_history(adapter, agent_id, order: :asc)
      {:ok, [...]}

  ## Error Cases

      # Subject has no history
      {:error, :no_history}

      # Invalid filter specification
      {:error, :invalid_filters}

  """
  @callback alignment_history(adapter(), subject(), options()) ::
              {:ok, [alignment_result()]} | {:error, error()}

  # Optional callbacks - adapters can choose to implement tracking and history
  @optional_callbacks track_alignment: 3, alignment_history: 3

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      adapter: :term,
      subject: :term,
      alignment_score: :float,
      confidence: :float,
      evidence: :list,
      evidence_item: :map,
      alignment_result: :map,
      violation: :map
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      min_confidence_threshold: 0.5,
      max_evidence_items: 1000,
      default_history_limit: 100
    }
  end
end
