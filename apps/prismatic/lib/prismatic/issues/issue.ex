defmodule Prismatic.Issues.Issue do
  @moduledoc """
  Core schema for AIAD-tracked issues with automatic state management.

  ## Overview

  Issues represent discrete work units extracted from text prompts, specifications,
  or task descriptions. They support:

  - **Hierarchical structure** (L1/L2/L3 decomposition)
  - **Automatic state transitions** (todo → in_progress → done)
  - **Dependencies** (blocking/blocked_by relationships)
  - **Time tracking** (estimated vs actual)
  - **Pipeline integration** (trigger pipelines on state changes)
  - **External sync** (GitHub, GitLab, Jira, Linear)

  ## State Machine

  ```
  created → todo → in_progress → review → done
                ↓                    ↓
              blocked              cancelled
                ↓
              ready → in_progress
  ```

  ## Usage

      # Create issue from extracted data
      issue = Issue.new(%{
        title: "Implement IR capability schema",
        description: "Define Capability struct with id, module, function...",
        labels: [:architecture, :implementation],
        estimated_minutes: 30,
        parent_id: "L1.2"
      })

      # Transition state
      {:ok, issue} = Issue.transition(issue, :start)
      {:ok, issue} = Issue.transition(issue, :complete)

  ## External Integration

  Issues can be synced to external systems via adapters:

  - `Prismatic.Issues.Adapters.GitHub`
  - `Prismatic.Issues.Adapters.GitLab`
  - `Prismatic.Issues.Adapters.Jira`
  - `Prismatic.Issues.Adapters.Linear`
  """

  use Ecto.Schema
  import Ecto.Changeset
  require Logger

  alias __MODULE__

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type status ::
          :created | :todo | :in_progress | :blocked | :ready | :review | :done | :cancelled
  @type priority :: :p0 | :p1 | :p2 | :p3
  @type label :: atom()

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          external_id: String.t() | nil,
          hierarchical_id: String.t() | nil,
          title: String.t(),
          description: String.t() | nil,
          status: status(),
          priority: priority(),
          labels: [label()],
          parent_id: Ecto.UUID.t() | nil,
          dependencies: [Ecto.UUID.t()],
          blocked_by: [Ecto.UUID.t()],
          estimated_minutes: non_neg_integer() | nil,
          actual_minutes: non_neg_integer() | nil,
          progress_percent: non_neg_integer(),
          assignee: String.t() | nil,
          source: String.t() | nil,
          external_url: String.t() | nil,
          external_system: atom() | nil,
          pipeline_id: String.t() | nil,
          metadata: map(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  # Valid state transitions
  @transitions %{
    created: ~w(todo)a,
    todo: ~w(in_progress blocked cancelled)a,
    in_progress: ~w(review blocked done cancelled)a,
    blocked: ~w(ready cancelled)a,
    ready: ~w(in_progress cancelled)a,
    review: ~w(done in_progress cancelled)a,
    done: [],
    cancelled: ~w(todo)a
  }

  # Events that trigger transitions
  @events %{
    create: {:created, :todo},
    start: {:todo, :in_progress},
    start_from_ready: {:ready, :in_progress},
    block: {:in_progress, :blocked},
    unblock: {:blocked, :ready},
    submit_review: {:in_progress, :review},
    approve: {:review, :done},
    reject: {:review, :in_progress},
    complete: {:in_progress, :done},
    cancel: {:any, :cancelled},
    reopen: {:cancelled, :todo}
  }

  # Standard label taxonomy
  @standard_labels [
    # Phase labels
    :architecture,
    :implementation,
    :testing,
    :documentation,
    :quality,
    :infrastructure,
    :security,
    :performance,
    :migration,

    # Type labels
    :feature,
    :bugfix,
    :refactor,
    :cleanup,
    :research,
    :spike,
    :chore,

    # Complexity labels
    :trivial,
    :simple,
    :moderate,
    :complex,
    :epic,

    # Domain labels
    :frontend,
    :backend,
    :database,
    :api,
    :cli,
    :devops,
    :osint,
    :llm,
    :agents
  ]

  schema "issues" do
    field :external_id, :string
    field :hierarchical_id, :string
    field :title, :string
    field :description, :string

    field :status, Ecto.Enum,
      values: [:created, :todo, :in_progress, :blocked, :ready, :review, :done, :cancelled],
      default: :created

    field :priority, Ecto.Enum, values: [:p0, :p1, :p2, :p3], default: :p2
    field :labels, {:array, Ecto.Enum}, values: @standard_labels, default: []
    field :parent_id, :binary_id
    field :dependencies, {:array, :binary_id}, default: []
    field :blocked_by, {:array, :binary_id}, default: []
    field :estimated_minutes, :integer
    field :actual_minutes, :integer, default: 0
    field :progress_percent, :integer, default: 0
    field :assignee, :string
    field :source, :string
    field :external_url, :string
    field :external_system, Ecto.Enum, values: [:github, :gitlab, :jira, :linear, :internal]
    field :pipeline_id, :string
    field :metadata, :map, default: %{}
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a new Issue struct with defaults.
  """
  @spec new(map()) :: t()
  def new(attrs \\ %{}) do
    # Ensure ID is set (changeset doesn't cast :id as it's autogenerated by Ecto)
    id = Map.get(attrs, :id) || Map.get(attrs, "id") || Ecto.UUID.generate()

    %Issue{id: id}
    |> changeset(attrs)
    |> Ecto.Changeset.apply_changes()
  end

  @doc """
  Creates a changeset for issue creation or update.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(issue, attrs) do
    issue
    |> cast(attrs, [
      :external_id,
      :hierarchical_id,
      :title,
      :description,
      :status,
      :priority,
      :labels,
      :parent_id,
      :dependencies,
      :blocked_by,
      :estimated_minutes,
      :actual_minutes,
      :progress_percent,
      :assignee,
      :source,
      :external_url,
      :external_system,
      :pipeline_id,
      :metadata,
      :started_at,
      :completed_at
    ])
    |> validate_required(~w(title)a)
    |> validate_length(:title, min: 3, max: 500)
    |> validate_number(:progress_percent, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:estimated_minutes, greater_than: 0)
    |> validate_number(:actual_minutes, greater_than_or_equal_to: 0)
    |> validate_hierarchical_id()
  end

  @doc """
  Transitions issue to a new state via event.

  ## Events

  - `:start` - Move from todo to in_progress
  - `:block` - Mark as blocked
  - `:unblock` - Move from blocked to ready
  - `:submit_review` - Submit for review
  - `:approve` - Approve review and complete
  - `:reject` - Reject review back to in_progress
  - `:complete` - Direct completion (skip review)
  - `:cancel` - Cancel from any state
  - `:reopen` - Reopen cancelled issue

  ## Examples

      {:ok, issue} = Issue.transition(issue, :start)
      {:error, :invalid_transition} = Issue.transition(issue, :complete)
  """
  @spec transition(t(), atom()) :: {:ok, t()} | {:error, atom()}
  def transition(%Issue{status: current_status} = issue, event) do
    case Map.get(@events, event) do
      nil ->
        {:error, :unknown_event}

      {:any, to_status} ->
        do_transition(issue, to_status)

      {from_status, to_status} when from_status == current_status ->
        do_transition(issue, to_status)

      {expected_status, _to_status} ->
        Logger.warning(
          "[Issue] Invalid transition: #{event} from #{current_status}, expected #{expected_status}"
        )

        {:error, :invalid_transition}
    end
  end

  @doc """
  Checks if a transition is valid from current state.
  """
  @spec can_transition?(t(), status()) :: boolean()
  def can_transition?(%Issue{status: current_status}, to_status) do
    to_status in Map.get(@transitions, current_status, [])
  end

  @doc """
  Returns all valid next states from current state.
  """
  @spec valid_transitions(t()) :: [status()]
  def valid_transitions(%Issue{status: current_status}) do
    Map.get(@transitions, current_status, [])
  end

  @doc """
  Checks if issue is in a terminal state (done or cancelled).
  """
  @spec terminal?(t()) :: boolean()
  def terminal?(%Issue{status: status}), do: status in [:done, :cancelled]

  @doc """
  Checks if issue is active (in_progress or review).
  """
  @spec active?(t()) :: boolean()
  def active?(%Issue{status: status}), do: status in [:in_progress, :review]

  @doc """
  Checks if issue is blocked.
  """
  @spec blocked?(t()) :: boolean()
  def blocked?(%Issue{status: :blocked}), do: true
  def blocked?(%Issue{blocked_by: [_ | _]}), do: true
  def blocked?(_issue), do: false

  @doc """
  Updates progress percentage with automatic status transition.

  - Progress 100% with status :in_progress → triggers :complete event
  - Progress > 0% with status :todo → triggers :start event
  """
  @spec update_progress(t(), non_neg_integer()) :: {:ok, t()} | {:error, atom()}
  def update_progress(%Issue{} = issue, percent) when percent >= 0 and percent <= 100 do
    updated_issue = %{issue | progress_percent: percent}

    cond do
      percent == 100 and issue.status == :in_progress ->
        transition(updated_issue, :complete)

      percent > 0 and issue.status == :todo ->
        {:ok, started} = transition(updated_issue, :start)
        {:ok, started}

      true ->
        {:ok, updated_issue}
    end
  end

  def update_progress(_issue, _percent), do: {:error, :invalid_progress}

  @doc """
  Adds time spent on issue.
  """
  @spec add_time(t(), non_neg_integer()) :: t()
  def add_time(%Issue{actual_minutes: current} = issue, minutes) when minutes > 0 do
    %{issue | actual_minutes: (current || 0) + minutes}
  end

  @doc """
  Returns standard labels taxonomy.
  """
  @spec standard_labels() :: [atom()]
  def standard_labels, do: @standard_labels

  @doc """
  Validates hierarchical ID format (L1.2, L2.3.1, etc).
  """
  @spec valid_hierarchical_id?(String.t()) :: boolean()
  def valid_hierarchical_id?(id) when is_binary(id) do
    Regex.match?(~r/^L\d+(\.\d+)*$/, id)
  end

  def valid_hierarchical_id?(_), do: false

  @doc """
  Extracts level from hierarchical ID.

  ## Examples

      iex> Issue.extract_level("L1.2")
      1
      iex> Issue.extract_level("L2.3.1")
      2
      iex> Issue.extract_level("L3.1.2.a")
      3
  """
  @spec extract_level(String.t()) :: non_neg_integer() | nil
  def extract_level(hierarchical_id) when is_binary(hierarchical_id) do
    case Regex.run(~r/^L(\d+)/, hierarchical_id) do
      [_, level] -> String.to_integer(level)
      _ -> nil
    end
  end

  def extract_level(_), do: nil

  @doc """
  Calculates estimated completion based on similar issues.
  """
  @spec estimate_completion(t(), [t()]) :: DateTime.t() | nil
  def estimate_completion(%Issue{estimated_minutes: nil}, _similar_issues), do: nil

  def estimate_completion(%Issue{estimated_minutes: est, started_at: nil}, _similar_issues) do
    DateTime.utc_now()
    |> DateTime.truncate(:second)
    |> DateTime.add(est * 60, :second)
  end

  def estimate_completion(
        %Issue{estimated_minutes: est, started_at: started, actual_minutes: actual},
        similar_issues
      ) do
    # Calculate velocity adjustment from similar completed issues
    velocity =
      similar_issues
      |> Enum.filter(
        &(&1.status == :done and &1.estimated_minutes != nil and &1.actual_minutes != nil)
      )
      |> Enum.map(fn issue -> issue.actual_minutes / issue.estimated_minutes end)
      |> case do
        [] -> 1.0
        velocities -> Enum.sum(velocities) / length(velocities)
      end

    remaining_minutes = max(0, est * velocity - (actual || 0))

    started
    |> DateTime.add(round(remaining_minutes * 60), :second)
  end

  # Private functions

  defp do_transition(%Issue{} = issue, to_status) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_issue =
      %{issue | status: to_status}
      |> maybe_set_started_at(to_status, now)
      |> maybe_set_completed_at(to_status, now)

    Logger.info("[Issue] #{issue.id || issue.title} transitioned to #{to_status}")

    {:ok, updated_issue}
  end

  defp maybe_set_started_at(%Issue{started_at: nil} = issue, :in_progress, now) do
    %{issue | started_at: now}
  end

  defp maybe_set_started_at(issue, _status, _now), do: issue

  defp maybe_set_completed_at(issue, :done, now) do
    %{issue | completed_at: now}
  end

  defp maybe_set_completed_at(issue, _status, _now), do: issue

  defp validate_hierarchical_id(changeset) do
    case get_field(changeset, :hierarchical_id) do
      nil ->
        changeset

      id when is_binary(id) ->
        if valid_hierarchical_id?(id) do
          changeset
        else
          add_error(changeset, :hierarchical_id, "must match format L1.2.3")
        end

      _ ->
        changeset
    end
  end
end
