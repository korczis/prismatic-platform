defmodule PrismaticIssueIntel.Issue.Pattern do
  @moduledoc """
  Multi-dimensional pattern classification sub-schema.

  Per canonical-schema.md §3.5 + models.md Model 4. Each issue MAY have
  multiple Pattern entries (e.g., one primary + secondaries co-emitted by
  the classifier).

  ## Canonical taxonomy

  See `canonical_primary_patterns/0` for the 16 approved primary patterns.
  See `forbidden_patterns/0` for 8 anti-patterns the classifier MUST NOT
  emit (too vague, NMND-violating).

  ## Example

      %PrismaticIssueIntel.Issue.Pattern{
        primary: :unsafe_fallback,
        secondary: [:silent_failure, :hidden_runtime_branching, :doctrine_drift],
        category: :determinism_violation,
        similarity_to_prior: [
          %{issue_id: "1247", similarity: 0.87},
          %{issue_id: "1102", similarity: 0.74}
        ]
      }
  """

  use TypedStruct

  @type similarity_entry_t :: %{issue_id: String.t(), similarity: float()}

  typedstruct enforce: true do
    field :primary, atom()
    field :secondary, [atom()], default: []
    field :category, atom()
    field :similarity_to_prior, [similarity_entry_t()], default: []
  end

  @canonical_primary_patterns [
    :unsafe_fallback,
    :implicit_nil_acceptance,
    :hidden_runtime_branching,
    :doctrine_drift,
    :race_condition,
    :resource_leak,
    :security_boundary_crossing,
    :determinism_violation,
    :supervisor_restart_loop,
    :unbounded_growth,
    :startup_ordering,
    :hot_reload_state_loss,
    :distributed_inconsistency,
    :api_contract_violation,
    :silent_failure,
    :performance_regression
  ]

  @forbidden_patterns [
    :general_bug,
    :tech_debt,
    :flaky_test,
    :user_error,
    :unknown,
    :misc,
    :other,
    :tbd
  ]

  @canonical_categories [
    :determinism_violation,
    :resource_leak,
    :security_boundary_crossing,
    :performance_regression,
    :distributed_inconsistency,
    :supervision_pathology,
    :contract_violation,
    :observability_gap
  ]

  @doc "Returns the 16 canonical primary patterns the classifier MAY emit."
  @spec canonical_primary_patterns() :: [atom()]
  def canonical_primary_patterns, do: @canonical_primary_patterns

  @doc "Returns the 8 forbidden anti-patterns the classifier MUST NOT emit (too vague — NMND violation)."
  @spec forbidden_patterns() :: [atom()]
  def forbidden_patterns, do: @forbidden_patterns

  @doc "Returns the 8 canonical categories."
  @spec canonical_categories() :: [atom()]
  def canonical_categories, do: @canonical_categories

  @doc """
  Validates the pattern entry.

  Returns `:ok` when primary is in the canonical taxonomy and category is
  valid. Returns `{:error, reasons}` when forbidden patterns are used or
  unknown atoms appear.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{primary: primary, secondary: secondary, category: category}) do
    reasons = []

    reasons =
      if primary in @forbidden_patterns,
        do: ["primary pattern :#{primary} is forbidden (too vague — NMND violation)" | reasons],
        else: reasons

    reasons =
      if primary in @canonical_primary_patterns,
        do: reasons,
        else: ["primary :#{primary} is not in canonical taxonomy" | reasons]

    forbidden_secondaries = Enum.filter(secondary, &(&1 in @forbidden_patterns))

    reasons =
      if forbidden_secondaries == [],
        do: reasons,
        else: ["forbidden secondary patterns: #{inspect(forbidden_secondaries)}" | reasons]

    reasons =
      if category in @canonical_categories,
        do: reasons,
        else: ["category :#{category} is not in canonical taxonomy" | reasons]

    case reasons do
      [] -> :ok
      _ -> {:error, reasons}
    end
  end
end
