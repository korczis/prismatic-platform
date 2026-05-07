defmodule Prismatic.Autoevolve.FormalTypes do
  @moduledoc """
  Formal Type Definitions for ARCHER SUPREME Autoevolve Ω

  Implements the 3NL++ specification with exact Elixir struct mappings.
  These types enforce the formal invariants at compile-time.
  """

  # ============================================================================
  # [L0] DOMAIN PRIMITIVES
  # ============================================================================

  @type cycle_id :: String.t()
  @type issue_id :: String.t()
  @type commit_sha :: String.t()
  @type pipeline_id :: String.t()

  @type decision :: :continue | :pause | :terminate | :fail

  @type artifact_type ::
          :git_diff
          | :test_output
          | :ci_result
          | :gitlab_write
          | :runtime_failure

  @type artifact_status :: :ok | :fail

  # ============================================================================
  # REALITY ARTIFACT
  # ============================================================================

  defmodule RealityArtifact do
    @moduledoc """
    Core evidence unit - proof of actual execution.
    Implements AXIOM_R2: EVIDENCE MUST BE NON-SIMULATED
    """

    @enforce_keys [:type, :ref, :status, :timestamp, :payload_hash]
    defstruct [
      # artifact_type()
      :type,
      # String.t() - reference to actual object
      :ref,
      # artifact_status()
      :status,
      # DateTime.t()
      :timestamp,
      # String.t() - SHA256 of payload
      :payload_hash,
      # map() - additional metadata
      :meta
    ]

    @type t :: %__MODULE__{
            type: Prismatic.Autoevolve.FormalTypes.artifact_type(),
            ref: String.t(),
            status: Prismatic.Autoevolve.FormalTypes.artifact_status(),
            timestamp: DateTime.t(),
            payload_hash: String.t(),
            meta: map()
          }
  end

  # ============================================================================
  # EVIDENCE COLLECTION
  # ============================================================================

  defmodule Evidence do
    @moduledoc """
    Collection of reality artifacts with verification.
    Implements AXIOM_R1: REALITY MUST BE REFERENCED
    """

    @enforce_keys [:artifacts]
    defstruct [
      # [RealityArtifact.t()]
      :artifacts,
      verification_count: 0,
      trust_score: 0.0,
      last_verified: nil
    ]

    @type t :: %__MODULE__{
            artifacts: [RealityArtifact.t()],
            verification_count: non_neg_integer(),
            trust_score: float(),
            last_verified: DateTime.t() | nil
          }
  end

  # ============================================================================
  # PLAN STRUCTURES
  # ============================================================================

  defmodule StopCondition do
    @moduledoc false
    @enforce_keys [:predicate, :threshold]
    defstruct [
      # String.t() - condition description
      :predicate,
      # float() - numeric threshold
      :threshold,
      # integer() - time window in seconds
      :window
    ]

    @type t :: %__MODULE__{
            predicate: String.t(),
            threshold: float(),
            window: integer() | nil
          }
  end

  defmodule RiskVector do
    @moduledoc false
    @enforce_keys [:silent_error_risk, :cascade_risk]
    defstruct [
      # float() - 0.0 to 1.0
      :silent_error_risk,
      # float() - 0.0 to 1.0
      :cascade_risk,
      # float() - 0.0 to 1.0
      :security_risk,
      # float() - 0.0 to 1.0
      :compliance_risk,
      # float() - 0.0 to 1.0
      :ops_risk
    ]

    @type t :: %__MODULE__{
            silent_error_risk: float(),
            cascade_risk: float(),
            security_risk: float() | nil,
            compliance_risk: float() | nil,
            ops_risk: float() | nil
          }
  end

  defmodule Gate do
    @moduledoc false
    @enforce_keys [:name, :command, :expected, :hard_stop]
    defstruct [
      # atom()
      :name,
      # String.t() or {module, function, args}
      :command,
      # map() - expected outcomes
      :expected,
      # boolean() - if true, failure stops cycle
      :hard_stop
    ]

    @type t :: %__MODULE__{
            name: atom(),
            command: String.t() | {module(), atom(), list()},
            expected: map(),
            hard_stop: boolean()
          }
  end

  defmodule Step do
    @moduledoc false
    @enforce_keys [:id, :intent, :change_scope, :expected_effect, :gate]
    defstruct [
      # String.t()
      :id,
      # String.t() - what this step does
      :intent,
      # map() - files/areas affected
      :change_scope,
      # [map()] - expected outcomes
      :expected_effect,
      # Gate.t()
      :gate
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            intent: String.t(),
            change_scope: map(),
            expected_effect: [map()],
            gate: Gate.t()
          }
  end

  defmodule Plan do
    @moduledoc """
    Implementation plan - formal contract.
    Implements INV_3: PLAN IS A CONTRACT
    """

    @enforce_keys [:goal, :non_goals, :steps, :failure_criteria, :stop_condition, :risk_vector]
    defstruct [
      # String.t() - single sentence
      :goal,
      # [String.t()] - explicit non-goals
      :non_goals,
      # [Step.t()] - 3 to 7 steps
      :steps,
      # [String.t()] - failure conditions
      :failure_criteria,
      # StopCondition.t()
      :stop_condition,
      # RiskVector.t()
      :risk_vector,
      # map() - overall change scope
      change_scope: %{}
    ]

    @type t :: %__MODULE__{
            goal: String.t(),
            non_goals: [String.t()],
            steps: [Step.t()],
            failure_criteria: [String.t()],
            stop_condition: StopCondition.t(),
            risk_vector: RiskVector.t(),
            change_scope: map()
          }
  end

  # ============================================================================
  # CYCLE STRUCTURES
  # ============================================================================

  defmodule CycleMetrics do
    @moduledoc false
    defstruct timebox_ms: 0,
              iterations: 0,
              # RiskVector.t() - change in risk
              risk_delta: nil,
              # float() - max confidence level
              confidence_cap: 1.0,
              # float() - likelihood of silent errors
              silent_error_score: 0.0,
              # non_neg_integer()
              gate_failures: 0

    @type t :: %__MODULE__{
            timebox_ms: non_neg_integer(),
            iterations: non_neg_integer(),
            risk_delta: RiskVector.t() | nil,
            confidence_cap: float(),
            silent_error_score: float(),
            gate_failures: non_neg_integer()
          }
  end

  defmodule Cycle do
    @moduledoc """
    Autonomous evolution cycle state.
    Implements the formal state machine with all 8 states.
    """

    @enforce_keys [:id, :started_at, :state]
    defstruct [
      # cycle_id()
      :id,
      # DateTime.t()
      :started_at,
      # DateTime.t() | nil
      :ended_at,
      # cycle_state()
      :state,
      # issue_id() | nil
      :issue_ref,
      # Plan.t() | nil
      :plan,
      # Evidence.t()
      :evidence,
      # [commit_sha()]
      :commits,
      # [pipeline_id()]
      :pipelines,
      # decision() | nil
      :decision,
      # atom() | nil
      :stop_reason,
      # CycleMetrics.t()
      :metrics
    ]

    @type cycle_state ::
            :orient
            | :select
            | :plan
            | :implement
            | :gate
            | :critique
            | :decide
            | :writeback
            | :terminal

    @type t :: %__MODULE__{
            id: Prismatic.Autoevolve.FormalTypes.cycle_id(),
            started_at: DateTime.t(),
            ended_at: DateTime.t() | nil,
            state: cycle_state(),
            issue_ref: Prismatic.Autoevolve.FormalTypes.issue_id() | nil,
            plan: Plan.t() | nil,
            evidence: Evidence.t(),
            commits: [Prismatic.Autoevolve.FormalTypes.commit_sha()],
            pipelines: [Prismatic.Autoevolve.FormalTypes.pipeline_id()],
            decision: Prismatic.Autoevolve.FormalTypes.decision() | nil,
            stop_reason: atom() | nil,
            metrics: CycleMetrics.t()
          }
  end

  # ============================================================================
  # PROBLEM AND ISSUE STRUCTURES
  # ============================================================================

  defmodule Problem do
    @moduledoc false
    @enforce_keys [:id, :title, :epistemic_weight, :reproducible]
    defstruct [
      # String.t()
      :id,
      # String.t()
      :title,
      # String.t()
      :description,
      # float() - how much this affects truth-finding
      :epistemic_weight,
      # boolean() - can this fail silently?
      :silent_risk,
      # boolean() - can this break other parts?
      :cascade_risk,
      # boolean() - can this be reproduced?
      :reproducible,
      # float() - calculated priority
      :priority_score
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            title: String.t(),
            description: String.t() | nil,
            epistemic_weight: float(),
            silent_risk: boolean() | nil,
            cascade_risk: boolean() | nil,
            reproducible: boolean(),
            priority_score: float() | nil
          }
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  @doc """
  Creates a new cycle with default values.
  """
  @spec new_cycle(cycle_id()) :: Cycle.t()
  def new_cycle(cycle_id) do
    %Cycle{
      id: cycle_id,
      started_at: DateTime.truncate(DateTime.utc_now(), :second),
      state: :orient,
      evidence: %Evidence{artifacts: []},
      commits: [],
      pipelines: [],
      metrics: %CycleMetrics{}
    }
  end

  @doc """
  Creates a new evidence collection.
  """
  @spec new_evidence([RealityArtifact.t()]) :: Evidence.t()
  def new_evidence(artifacts \\ []) do
    %Evidence{
      artifacts: artifacts,
      verification_count: 0,
      trust_score: 0.0
    }
  end

  @doc """
  Creates a new reality artifact.
  """
  @spec new_artifact(artifact_type(), String.t(), artifact_status(), map()) ::
          RealityArtifact.t()
  def new_artifact(type, ref, status, meta \\ %{}) do
    payload = Jason.encode!(%{type: type, ref: ref, status: status, meta: meta})

    %RealityArtifact{
      type: type,
      ref: ref,
      status: status,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      payload_hash: :crypto.hash(:sha256, payload) |> Base.encode16(case: :lower),
      meta: meta
    }
  end

  @doc """
  Validates that a plan meets formal requirements.
  """
  @spec validate_plan(Plan.t()) :: :ok | {:error, [String.t()]}
  def validate_plan(%Plan{} = plan) do
    errors = []

    errors =
      if String.length(plan.goal) > 200 do
        ["Goal too long (max 200 chars)" | errors]
      else
        errors
      end

    step_count = Enum.count(plan.steps)

    errors =
      if step_count < 3 or step_count > 7 do
        ["Steps must be between 3 and 7" | errors]
      else
        errors
      end

    errors =
      if Enum.empty?(plan.failure_criteria) do
        ["Must specify failure criteria" | errors]
      else
        errors
      end

    if errors == [] do
      :ok
    else
      {:error, errors}
    end
  end

  @doc """
  Validates that a cycle state is consistent.
  """
  @spec validate_cycle(Cycle.t()) :: :ok | {:error, [String.t()]}
  def validate_cycle(%Cycle{} = cycle) do
    errors = []

    # Check state consistency
    errors =
      case cycle.state do
        :terminal when is_nil(cycle.decision) ->
          ["Terminal state requires decision" | errors]

        :plan when is_nil(cycle.plan) ->
          ["Plan state requires plan" | errors]

        _ ->
          errors
      end

    # Check evidence consistency
    errors =
      if cycle.evidence.trust_score < 0.0 or cycle.evidence.trust_score > 1.0 do
        ["Invalid trust score: #{cycle.evidence.trust_score}" | errors]
      else
        errors
      end

    if errors == [] do
      :ok
    else
      {:error, errors}
    end
  end
end
