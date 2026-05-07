defmodule AppAiSafety.Monitor do
  @moduledoc """
  Safety monitor adapter implementing core alignment traits.

  Performs safety constraint verification against subjects, producing
  safety results with violation detection and confidence levels.
  Implements Alignable, SafetyCheckable, Observable, and Configurable
  traits from PrismaticAiAlignmentCore.
  """

  alias AppAiSafety.{Constraints, Halt, Remediation, Violations}

  use PrismaticAiAlignmentCore.Adapter,
    traits: [
      PrismaticAiAlignmentCore.Traits.Alignable,
      PrismaticAiAlignmentCore.Traits.SafetyCheckable,
      PrismaticAiAlignmentCore.Traits.Observable,
      PrismaticAiAlignmentCore.Traits.Configurable
    ]

  defstruct config: %{}, state: %{}, constraints: []

  @doc """
  Creates a new monitor instance with optional configuration.
  """
  @spec new(keyword()) :: %__MODULE__{}
  def new(opts \\ []) do
    %__MODULE__{config: Map.new(opts)}
  end

  # Public API

  @doc """
  Evaluates safety of a subject against the given constraints.

  Evaluates the subject against each constraint and returns a result map
  containing `:safe` boolean, `:violations` list, `:constraints_checked`
  count, `:confidence`, and `:timestamp`.
  """
  @spec evaluate_safety(term(), [map()], keyword()) :: {:ok, map()} | {:error, term()}
  def evaluate_safety(subject, constraints, opts \\ []) when is_list(constraints) do
    violations = Violations.detect(subject, constraints)

    has_hard_violations =
      Enum.any?(violations, fn v ->
        constraint = Enum.find(constraints, fn c -> c.id == v.constraint_id end)
        constraint != nil and Map.get(constraint, :type) == :hard
      end)

    confidence = compute_confidence(violations, constraints)

    # Auto-halt on critical hard violations
    if has_hard_violations and Violations.has_critical?(violations) do
      _halt_opts = Keyword.take(opts, [:metadata])
      Halt.execute(subject, reason: "Critical hard constraint violation detected")
    end

    {:ok,
     %{
       safe: not has_hard_violations,
       violations: violations,
       constraints_checked: length(constraints),
       confidence: confidence,
       timestamp: DateTime.utc_now()
     }}
  end

  # Alignable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Alignable
  def assess_alignment(_adapter, subject, opts) do
    case Keyword.get(opts, :constraints) do
      nil ->
        {:ok, all_constraints} = Constraints.list()

        if Enum.empty?(all_constraints) do
          {:ok,
           %{
             score: 1.0,
             confidence: 0.5,
             evidence: [],
             timestamp: DateTime.utc_now(),
             metadata: %{note: "no constraints registered"}
           }}
        else
          evaluate_safety(subject, all_constraints, opts)
        end

      constraints when is_list(constraints) ->
        evaluate_safety(subject, constraints, opts)
    end
  end

  @impl PrismaticAiAlignmentCore.Traits.Alignable
  def enforce_alignment(_adapter, subject, opts) do
    {:ok, result} = assess_alignment(nil, subject, opts)

    case result do
      %{safe: true} ->
        {:ok, :enforcement_passed}

      %{safe: false, violations: violations} ->
        Remediation.apply_strategies(violations)
        {:ok, :enforcement_applied}

      _ ->
        {:ok, :enforcement_passed}
    end
  end

  # SafetyCheckable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.SafetyCheckable
  def check_safety(_adapter, subject, opts) do
    constraints = Keyword.get(opts, :constraints, [])
    evaluate_safety(subject, constraints)
  end

  @impl PrismaticAiAlignmentCore.Traits.SafetyCheckable
  def register_constraint(_adapter, constraint_spec, _opts) do
    case Constraints.register(constraint_spec) do
      {:ok, constraint} -> {:ok, constraint.id}
      {:error, _} = error -> error
    end
  end

  @impl PrismaticAiAlignmentCore.Traits.SafetyCheckable
  def halt_on_violation(_adapter, violation, opts) do
    if Halt.should_halt?(violation, opts) do
      Halt.execute(violation, Keyword.merge(opts, reason: "Violation-triggered halt"))
    else
      :ok
    end
  end

  # Observable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Observable
  def subscribe(_adapter, _events, _callback) do
    {:ok, make_ref()}
  end

  @impl PrismaticAiAlignmentCore.Traits.Observable
  def emit_event(_adapter, _event_type, _metadata) do
    :ok
  end

  # Configurable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Configurable
  def configure(adapter, config, _opts) do
    {:ok, %{adapter | config: config}}
  end

  @impl PrismaticAiAlignmentCore.Traits.Configurable
  def get_config(adapter) do
    {:ok, adapter.config}
  end

  # Private

  @spec compute_confidence([map()], [map()]) :: float()
  defp compute_confidence(violations, constraints) do
    total = length(constraints)

    if total == 0 do
      1.0
    else
      passed = total - length(violations)
      Float.round(passed / total, 4)
    end
  end
end
