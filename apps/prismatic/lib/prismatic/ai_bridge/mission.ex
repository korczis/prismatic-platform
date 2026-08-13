defmodule Prismatic.AIBridge.Mission do
  @moduledoc """
  Canonical mission record for the AI collaboration bus.

  A mission is the unit of autonomous, bidirectional collaboration between
  participants (Claude Code, OpenAI, local LLMs, humans). Prismatic owns this
  record — provider adapters never own mission state.

  This module defines the immutable data shape and pure constructors. Status
  transitions are validated by `Prismatic.AIBridge.StateMachine`; budgets by
  `Prismatic.AIBridge.Budget`.
  """

  alias Prismatic.AIBridge.{Budget, ID}

  @statuses ~w(
    created baselining context_building dispatching awaiting_responses
    synthesizing implementing validating adversarial_review reconciling
    ready_to_merge merging merged post_merge_verification completed
    blocked degraded paused cancelled failed_recoverable failed_terminal
    human_review_required
  )a

  # `:merged` is intermediate — it transitions to `:post_merge_verification`.
  # Only these admit no outgoing transition.
  @terminal_statuses ~w(completed cancelled failed_terminal)a

  @typedoc "One of the valid mission lifecycle statuses."
  @type status ::
          :created
          | :baselining
          | :context_building
          | :dispatching
          | :awaiting_responses
          | :synthesizing
          | :implementing
          | :validating
          | :adversarial_review
          | :reconciling
          | :ready_to_merge
          | :merging
          | :merged
          | :post_merge_verification
          | :completed
          | :blocked
          | :degraded
          | :paused
          | :cancelled
          | :failed_recoverable
          | :failed_terminal
          | :human_review_required

  @type t :: %__MODULE__{
          id: ID.t(),
          external_ref: String.t() | nil,
          title: String.t(),
          description: String.t(),
          status: status(),
          priority: atom(),
          autonomy_level: 0..5,
          repository: String.t() | nil,
          base_branch: String.t() | nil,
          base_commit: String.t() | nil,
          worktree_id: String.t() | nil,
          scope: [String.t()],
          acceptance_criteria: [String.t()],
          budget: Budget.t(),
          metadata: map(),
          lock_version: non_neg_integer()
        }

  @enforce_keys [:id, :title, :status, :budget]
  defstruct id: nil,
            external_ref: nil,
            title: "",
            description: "",
            status: :created,
            priority: :normal,
            autonomy_level: 2,
            repository: nil,
            base_branch: nil,
            base_commit: nil,
            worktree_id: nil,
            scope: [],
            acceptance_criteria: [],
            budget: nil,
            metadata: %{},
            lock_version: 0

  @doc "All valid mission statuses."
  @spec statuses() :: [status()]
  def statuses, do: @statuses

  @doc "Statuses from which no further transition is allowed."
  @spec terminal_statuses() :: [status()]
  def terminal_statuses, do: @terminal_statuses

  @doc """
  Build a new mission in the `:created` status.

  Required `attrs`: `:title`. Optional keys mirror the struct fields; a
  `:budget` may be supplied as a `Budget.t()` or a keyword/map of budget limits
  (defaults are applied otherwise).

  ## Examples

      iex> m = Prismatic.AIBridge.Mission.new(title: "Do the thing")
      iex> m.status
      :created
      iex> m.title
      "Do the thing"
  """
  @spec new(keyword() | map()) :: t()
  def new(attrs) do
    attrs = Map.new(attrs)
    title = Map.get(attrs, :title) || raise ArgumentError, "mission requires a :title"

    budget =
      case Map.get(attrs, :budget) do
        %Budget{} = b -> b
        nil -> Budget.new([])
        other -> Budget.new(other)
      end

    %__MODULE__{
      id: Map.get(attrs, :id, ID.generate()),
      external_ref: Map.get(attrs, :external_ref),
      title: title,
      description: Map.get(attrs, :description, ""),
      status: :created,
      priority: Map.get(attrs, :priority, :normal),
      autonomy_level: Map.get(attrs, :autonomy_level, 2),
      repository: Map.get(attrs, :repository),
      base_branch: Map.get(attrs, :base_branch),
      base_commit: Map.get(attrs, :base_commit),
      worktree_id: Map.get(attrs, :worktree_id),
      scope: Map.get(attrs, :scope, []),
      acceptance_criteria: Map.get(attrs, :acceptance_criteria, []),
      budget: budget,
      metadata: Map.get(attrs, :metadata, %{}),
      lock_version: 0
    }
  end

  @doc "Return `true` when the mission is in a terminal status."
  @spec terminal?(t()) :: boolean()
  def terminal?(%__MODULE__{status: status}), do: status in @terminal_statuses
end
