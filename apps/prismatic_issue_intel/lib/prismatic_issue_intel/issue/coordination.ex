defmodule PrismaticIssueIntel.Issue.Coordination do
  @moduledoc """
  Multi-agent coordination metadata sub-schema.

  Captures Execution Isolation signals (worktree overlap, claimed paths, high
  conflict files) that help parallel AI/human sessions avoid stepping on
  each other's work. Emitted conditionally when `wt_risk_score > 0` OR
  overlap is detected.

  This sub-schema is the ONLY one that consumes Execution Isolation
  substrate. All others consume Source Cognition. Per
  [memory:feedback_git_trees_vs_worktree.md], substrates stay disjoint.

  ## Example

      %PrismaticIssueIntel.Issue.Coordination{
        recommended_claimed_paths: [
          "apps/prismatic_api/lib/prismatic_api/security/authorization_guard.ex"
        ],
        high_conflict_files: [
          "apps/prismatic_api/lib/prismatic_api/endpoint.ex",
          "config/runtime.exs"
        ],
        wt_risk_score: 35,
        overlapping_worktrees: ["claude-perf-optim-20260509-180000"],
        recommended_isolation: :relaxed
      }
  """

  use TypedStruct

  @type isolation_t :: :strict | :relaxed | :none

  typedstruct enforce: true do
    field :recommended_claimed_paths, [String.t()], default: []
    field :high_conflict_files, [String.t()], default: []
    field :wt_risk_score, 0..100, default: 0
    field :overlapping_worktrees, [String.t()], default: []
    field :recommended_isolation, isolation_t(), default: :none
  end

  @doc """
  Validates the coordination metadata.

  Returns `:ok` when wt_risk_score is in range 0..100. Returns
  `{:error, reasons}` otherwise.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{wt_risk_score: score}) when is_integer(score) and score in 0..100 do
    :ok
  end

  def validate(%__MODULE__{wt_risk_score: score}) do
    {:error, ["wt_risk_score must be an integer in 0..100, got: #{inspect(score)}"]}
  end
end
