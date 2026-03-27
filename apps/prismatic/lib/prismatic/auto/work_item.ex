defmodule Prismatic.Auto.WorkItem do
  @moduledoc """
  Work item struct with state machine for the Auto GitLab integration loop.

  Represents a single GitLab issue flowing through the autonomous development pipeline:
  queued -> picked -> analyzing -> implementing -> testing -> committing -> syncing -> completed

  ## State Machine

      :queued -> :picked -> :analyzing -> :implementing -> :testing -> :committing -> :syncing -> :completed
                                |              |            |             |
                                v              v            v             v
                             :failed        :failed      :failed       :failed
                                |
                                v
                            :skipped

  ## Usage

      iex> item = WorkItem.new(%{gitlab_iid: 42, title: "Fix bug", priority: :high})
      iex> {:ok, item} = WorkItem.transition(item, :picked)
      iex> item.status
      :picked
  """

  @enforce_keys [:id, :gitlab_iid, :title, :status]
  defstruct [
    :id,
    :gitlab_iid,
    :gitlab_url,
    :title,
    :description,
    :priority,
    :labels,
    :assignee,
    :status,
    :analysis,
    :branch_name,
    :commit_sha,
    :error,
    :started_at,
    :completed_at,
    :progress_log
  ]

  @type priority :: :critical | :high | :medium | :low
  @type status ::
          :queued
          | :picked
          | :analyzing
          | :implementing
          | :testing
          | :committing
          | :syncing
          | :completed
          | :failed
          | :skipped

  @type t :: %__MODULE__{
          id: String.t(),
          gitlab_iid: integer(),
          gitlab_url: String.t() | nil,
          title: String.t(),
          description: String.t() | nil,
          priority: priority(),
          labels: [String.t()] | nil,
          assignee: String.t() | nil,
          status: status(),
          analysis: map() | nil,
          branch_name: String.t() | nil,
          commit_sha: String.t() | nil,
          error: String.t() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          progress_log: [{DateTime.t(), String.t()}]
        }

  @valid_transitions %{
    queued: [:picked, :skipped],
    picked: [:analyzing, :failed, :skipped],
    analyzing: [:implementing, :failed, :skipped],
    implementing: [:testing, :failed, :skipped],
    testing: [:committing, :failed, :skipped],
    committing: [:syncing, :failed],
    syncing: [:completed, :failed]
  }

  @priority_order %{
    critical: 0,
    high: 1,
    medium: 2,
    low: 3
  }

  @doc """
  Creates a new WorkItem from a map of attributes.

  ## Examples

      iex> item = Prismatic.Auto.WorkItem.new(%{gitlab_iid: 42, title: "Fix login bug", priority: :high})
      iex> item.status
      :queued
      iex> item.priority
      :high
  """
  @spec new(map()) :: t()
  def new(attrs) when is_map(attrs) do
    %__MODULE__{
      id: Map.get(attrs, :id, generate_id()),
      gitlab_iid: Map.fetch!(attrs, :gitlab_iid),
      gitlab_url: Map.get(attrs, :gitlab_url),
      title: Map.fetch!(attrs, :title),
      description: Map.get(attrs, :description),
      priority: Map.get(attrs, :priority, :medium),
      labels: Map.get(attrs, :labels, []),
      assignee: Map.get(attrs, :assignee),
      status: :queued,
      analysis: nil,
      branch_name: nil,
      commit_sha: nil,
      error: nil,
      started_at: nil,
      completed_at: nil,
      progress_log: []
    }
  end

  @doc """
  Transitions a work item to a new status if the transition is valid.

  Returns `{:ok, updated_item}` on success, `{:error, reason}` on invalid transition.

  ## Examples

      iex> item = Prismatic.Auto.WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      iex> {:ok, item} = Prismatic.Auto.WorkItem.transition(item, :picked)
      iex> item.status
      :picked

      iex> item = Prismatic.Auto.WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      iex> {:error, _} = Prismatic.Auto.WorkItem.transition(item, :completed)
  """
  @spec transition(t(), status()) :: {:ok, t()} | {:error, String.t()}
  def transition(%__MODULE__{status: current} = item, new_status) do
    allowed = Map.get(@valid_transitions, current, [])

    if new_status in allowed do
      now = DateTime.truncate(DateTime.utc_now(), :second)

      updated =
        item
        |> Map.put(:status, new_status)
        |> maybe_set_started(new_status, now)
        |> maybe_set_completed(new_status, now)
        |> add_log(now, "Status: #{current} -> #{new_status}")

      {:ok, updated}
    else
      {:error,
       "Invalid transition from #{current} to #{new_status}. Allowed: #{inspect(allowed)}"}
    end
  end

  @doc """
  Transitions a work item to :failed with an error message.

  ## Examples

      iex> item = Prismatic.Auto.WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      iex> {:ok, item} = Prismatic.Auto.WorkItem.transition(item, :picked)
      iex> {:ok, failed} = Prismatic.Auto.WorkItem.fail(item, "Compilation error")
      iex> failed.status
      :failed
      iex> failed.error
      "Compilation error"
  """
  @spec fail(t(), String.t()) :: {:ok, t()} | {:error, String.t()}
  def fail(%__MODULE__{} = item, reason) when is_binary(reason) do
    case transition(item, :failed) do
      {:ok, updated} -> {:ok, %{updated | error: reason}}
      error -> error
    end
  end

  @doc """
  Adds a log entry to the work item's progress log.

  ## Examples

      iex> item = Prismatic.Auto.WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      iex> item = Prismatic.Auto.WorkItem.log(item, "Starting analysis")
      iex> length(item.progress_log)
      1
  """
  @spec log(t(), String.t()) :: t()
  def log(%__MODULE__{} = item, message) when is_binary(message) do
    add_log(item, DateTime.truncate(DateTime.utc_now(), :second), message)
  end

  @doc """
  Compares two work items by priority for sorting (lower = higher priority).

  ## Examples

      iex> a = Prismatic.Auto.WorkItem.new(%{gitlab_iid: 1, title: "A", priority: :critical})
      iex> b = Prismatic.Auto.WorkItem.new(%{gitlab_iid: 2, title: "B", priority: :low})
      iex> Prismatic.Auto.WorkItem.compare_priority(a, b)
      :lt
  """
  @spec compare_priority(t(), t()) :: :lt | :eq | :gt
  def compare_priority(%__MODULE__{priority: p1}, %__MODULE__{priority: p2}) do
    o1 = Map.get(@priority_order, p1, 99)
    o2 = Map.get(@priority_order, p2, 99)

    cond do
      o1 < o2 -> :lt
      o1 > o2 -> :gt
      true -> :eq
    end
  end

  @doc """
  Returns true if the work item is in a terminal state.

  ## Examples

      iex> item = Prismatic.Auto.WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      iex> Prismatic.Auto.WorkItem.terminal?(item)
      false
  """
  @spec terminal?(t()) :: boolean()
  def terminal?(%__MODULE__{status: status}) do
    status in [:completed, :failed, :skipped]
  end

  @doc """
  Returns the duration in seconds if both started_at and completed_at are set.

  ## Examples

      iex> Prismatic.Auto.WorkItem.duration(%Prismatic.Auto.WorkItem{
      ...>   id: "x", gitlab_iid: 1, title: "T", status: :completed,
      ...>   started_at: ~U[2026-01-01 00:00:00Z],
      ...>   completed_at: ~U[2026-01-01 00:05:00Z]
      ...> })
      300
  """
  @spec duration(t()) :: integer() | nil
  def duration(%__MODULE__{started_at: s, completed_at: c})
      when not is_nil(s) and not is_nil(c) do
    DateTime.diff(c, s, :second)
  end

  def duration(_), do: nil

  # Private helpers

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp maybe_set_started(item, :picked, now), do: %{item | started_at: now}
  defp maybe_set_started(item, _, _), do: item

  defp maybe_set_completed(item, :completed, now), do: %{item | completed_at: now}
  defp maybe_set_completed(item, :failed, now), do: %{item | completed_at: now}
  defp maybe_set_completed(item, :skipped, now), do: %{item | completed_at: now}
  defp maybe_set_completed(item, _, _), do: item

  defp add_log(item, timestamp, message) do
    %{item | progress_log: [{timestamp, message} | item.progress_log]}
  end
end
