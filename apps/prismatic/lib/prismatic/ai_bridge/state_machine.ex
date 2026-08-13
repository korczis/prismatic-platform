defmodule Prismatic.AIBridge.StateMachine do
  @moduledoc """
  Deterministic, validated status transitions for the mission lifecycle.

  Enforces that a mission can only move along declared edges. Terminal statuses
  admit no outgoing transition. `:paused` and `:cancelled` are reachable from any
  non-terminal status (operator controls); `:failed_terminal` from any recoverable
  failure status. Guarantees there is no path back out of a terminal status
  without going through an explicit recovery status (property-tested).
  """

  alias Prismatic.AIBridge.{Budget, Mission}

  # Base happy-path + recovery edges. Universal pause/cancel edges are added in
  # `allowed/1` for every non-terminal status.
  @edges %{
    created: [:baselining],
    baselining: [:context_building, :blocked, :failed_recoverable],
    context_building: [:dispatching, :blocked],
    dispatching: [:awaiting_responses, :failed_recoverable],
    awaiting_responses: [:synthesizing, :degraded, :failed_recoverable],
    synthesizing: [:implementing, :human_review_required, :blocked],
    implementing: [:validating, :failed_recoverable, :blocked],
    validating: [:adversarial_review, :reconciling, :failed_recoverable],
    adversarial_review: [:reconciling, :ready_to_merge],
    reconciling: [:implementing, :ready_to_merge, :blocked, :human_review_required],
    ready_to_merge: [:merging, :human_review_required],
    merging: [:merged, :failed_recoverable],
    merged: [:post_merge_verification],
    post_merge_verification: [:completed, :failed_recoverable],
    blocked: [:dispatching, :implementing, :human_review_required, :failed_terminal],
    degraded: [:awaiting_responses, :dispatching, :failed_recoverable],
    paused: [:dispatching, :implementing, :awaiting_responses, :synthesizing, :reconciling],
    failed_recoverable: [:baselining, :dispatching, :implementing, :failed_terminal],
    human_review_required: [:implementing, :reconciling, :ready_to_merge, :failed_terminal],
    # terminal
    completed: [],
    cancelled: [],
    failed_terminal: []
  }

  # Non-terminal, but past the point of no return: the changes are already in the
  # base branch. Pause and cancel are injected into every other non-terminal
  # status, and injecting them here made `:merged -> :cancelled` a legal
  # transition — a mission whose merge has landed could be marked cancelled while
  # nothing in this system reverts the merge, leaving the recorded status and the
  # repository disagreeing. From here the only way out is forward, through
  # post_merge_verification (which can still route to :failed_recoverable).
  @irreversible [:merged]

  @doc """
  Return the sorted list of statuses reachable from `status` in one step.

  ## Examples

      iex> Prismatic.AIBridge.StateMachine.allowed(:completed)
      []

      iex> :paused in Prismatic.AIBridge.StateMachine.allowed(:implementing)
      true
  """
  @spec allowed(Mission.status()) :: [Mission.status()]
  def allowed(:paused) do
    # Resume is the inverse of pause, not a hand-maintained subset of it.
    #
    # The static edge list allowed resuming only into dispatching, implementing,
    # awaiting_responses, synthesizing and reconciling, while the universal edge
    # let a mission pause from any reversible status — so a mission paused during
    # :merging or :validating had no legal way back to where it stopped and could
    # only be cancelled. Deriving the resume set from the pause set keeps the two
    # in step as statuses are added.
    pausable_statuses()
  end

  def allowed(status) do
    base = Map.get(@edges, status, [])

    universal = if status in pausable_statuses(), do: [:paused, :cancelled], else: []

    (base ++ universal) |> Enum.uniq() |> Enum.sort()
  end

  # Every status a mission may be paused from: reversible, not yet terminal, and
  # not :paused itself.
  @spec pausable_statuses() :: [Mission.status()]
  defp pausable_statuses do
    (Mission.statuses() -- (Mission.terminal_statuses() ++ @irreversible ++ [:paused]))
    |> Enum.sort()
  end

  @doc """
  Return `true` when `from -> to` is a declared transition.

  ## Examples

      iex> Prismatic.AIBridge.StateMachine.valid_transition?(:created, :baselining)
      true

      iex> Prismatic.AIBridge.StateMachine.valid_transition?(:completed, :implementing)
      false
  """
  @spec valid_transition?(Mission.status(), Mission.status()) :: boolean()
  def valid_transition?(from, to), do: to in allowed(from)

  @doc """
  Apply a status transition to a mission.

  Returns `{:ok, mission}` with the new status and an incremented
  `lock_version`, or `{:error, {:invalid_transition, from, to}}`.
  """
  @spec transition(Mission.t(), Mission.status()) ::
          {:ok, Mission.t()} | {:error, {:invalid_transition, Mission.status(), Mission.status()}}
  def transition(%Mission{status: from} = mission, to) do
    if valid_transition?(from, to) do
      {:ok, %{mission | status: to, lock_version: mission.lock_version + 1}}
    else
      {:error, {:invalid_transition, from, to}}
    end
  end

  @doc "Return `true` when `status` is terminal."
  @spec terminal?(Mission.status()) :: boolean()
  def terminal?(status), do: status in Mission.terminal_statuses()

  @doc """
  Evaluate whether the mission must stop, independent of business success.

  Returns `{:stop, reason}` for budget/deadline/terminal conditions, or
  `:continue`. `now` is used only for deadline evaluation.
  """
  @spec evaluate_stop(Mission.t(), DateTime.t() | nil) ::
          :continue | {:stop, atom()}
  def evaluate_stop(%Mission{} = mission, now \\ nil) do
    cond do
      terminal?(mission.status) -> {:stop, :terminal_status}
      Budget.exhausted?(mission.budget, now) -> {:stop, :budget_exhausted}
      true -> :continue
    end
  end
end
