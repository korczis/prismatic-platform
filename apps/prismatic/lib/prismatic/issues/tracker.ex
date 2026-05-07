defmodule Prismatic.Issues.Tracker do
  @moduledoc """
  GenServer-based issue tracker with automatic state management and event broadcasting.

  ## Overview

  The Tracker manages the complete lifecycle of issues:

  - **State persistence** (ETS + optional database)
  - **Event broadcasting** (Phoenix.PubSub)
  - **Automatic transitions** (based on triggers)
  - **Pipeline triggering** (on state changes)
  - **External sync** (GitHub, GitLab, Jira, Linear)
  - **Telemetry emission** (for monitoring)

  ## Features

  - **Real-time tracking**: All changes broadcast via PubSub
  - **Dependency resolution**: Automatic unblocking when deps complete
  - **Time tracking**: Automatic time accumulation
  - **Pipeline integration**: Trigger pipelines on status changes
  - **External sync**: Bidirectional sync with issue trackers

  ## Usage

      # Start tracker
      {:ok, _pid} = Tracker.start_link()

      # Create issues from text
      {:ok, issues} = Tracker.create_from_text(text)

      # Start working on issue
      {:ok, issue} = Tracker.start_issue(issue_id)

      # Update progress
      {:ok, issue} = Tracker.update_progress(issue_id, 50)

      # Complete issue
      {:ok, issue} = Tracker.complete_issue(issue_id)

      # Subscribe to events
      Tracker.subscribe(issue_id)

  ## Events

  The tracker emits the following events via PubSub:

  - `{:issue_created, issue}` - New issue created
  - `{:issue_updated, issue, changes}` - Issue fields updated
  - `{:issue_transitioned, issue, from_status, to_status}` - Status changed
  - `{:issue_completed, issue}` - Issue marked done
  - `{:issue_blocked, issue, blocker_ids}` - Issue blocked
  - `{:issue_unblocked, issue}` - Issue unblocked
  - `{:pipeline_triggered, issue, pipeline_id}` - Pipeline started
  """

  use GenServer
  require Logger

  alias Prismatic.Issues.{Extractor, Issue}

  @pubsub Prismatic.PubSub
  @topic "issues"
  @ets_table :prismatic_issues

  # Telemetry events
  @telemetry_prefix [:prismatic, :issues]

  # Pipeline triggers by status transition
  @pipeline_triggers %{
    {:todo, :in_progress} => "issue-started.pipe",
    {:in_progress, :review} => "issue-review.pipe",
    {:review, :done} => "issue-completed.pipe",
    {:in_progress, :done} => "issue-completed.pipe",
    {:any, :blocked} => "issue-blocked.pipe"
  }

  @type tracker_state :: %{
          issues: %{String.t() => Issue.t()},
          by_hierarchical_id: %{String.t() => String.t()},
          subscribers: %{String.t() => [pid()]},
          watchers: MapSet.t(),
          config: map()
        }

  # Client API

  @doc """
  Starts the issue tracker GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Creates issues from text using the Extractor.

  ## Options

  - `:mode` - Extraction mode (:pattern, :llm, :hybrid)
  - `:source` - Source identifier
  - `:auto_start` - Auto-start first issue (default: false)
  """
  @spec create_from_text(String.t(), keyword()) :: {:ok, [Issue.t()]} | {:error, term()}
  def create_from_text(text, opts \\ []) do
    GenServer.call(__MODULE__, {:create_from_text, text, opts}, 60_000)
  end

  @doc """
  Creates a single issue.
  """
  @spec create_issue(map()) :: {:ok, Issue.t()} | {:error, term()}
  def create_issue(attrs) do
    GenServer.call(__MODULE__, {:create_issue, attrs}, 10_000)
  end

  @doc """
  Gets an issue by ID.
  """
  @spec get_issue(String.t()) :: {:ok, Issue.t()} | {:error, :not_found}
  def get_issue(issue_id) do
    GenServer.call(__MODULE__, {:get_issue, issue_id}, 5_000)
  end

  @doc """
  Gets an issue by hierarchical ID (L1.2.3 format).
  """
  @spec get_by_hierarchical_id(String.t()) :: {:ok, Issue.t()} | {:error, :not_found}
  def get_by_hierarchical_id(hierarchical_id) do
    GenServer.call(__MODULE__, {:get_by_hierarchical_id, hierarchical_id}, 5_000)
  end

  @doc """
  Lists all issues with optional filters.

  ## Filters

  - `:status` - Filter by status or list of statuses
  - `:priority` - Filter by priority
  - `:labels` - Filter by labels (any match)
  - `:assignee` - Filter by assignee
  - `:parent_id` - Filter by parent
  """
  @spec list_issues(keyword()) :: [Issue.t()]
  def list_issues(filters \\ []) do
    GenServer.call(__MODULE__, {:list_issues, filters}, 10_000)
  end

  @doc """
  Starts working on an issue (transitions to in_progress).
  """
  @spec start_issue(String.t()) :: {:ok, Issue.t()} | {:error, term()}
  def start_issue(issue_id) do
    GenServer.call(__MODULE__, {:transition, issue_id, :start}, 10_000)
  end

  @doc """
  Updates issue progress percentage.
  """
  @spec update_progress(String.t(), non_neg_integer()) :: {:ok, Issue.t()} | {:error, term()}
  def update_progress(issue_id, percent) do
    GenServer.call(__MODULE__, {:update_progress, issue_id, percent}, 10_000)
  end

  @doc """
  Completes an issue.
  """
  @spec complete_issue(String.t()) :: {:ok, Issue.t()} | {:error, term()}
  def complete_issue(issue_id) do
    GenServer.call(__MODULE__, {:transition, issue_id, :complete}, 10_000)
  end

  @doc """
  Blocks an issue with specified blockers.
  """
  @spec block_issue(String.t(), [String.t()]) :: {:ok, Issue.t()} | {:error, term()}
  def block_issue(issue_id, blocker_ids) do
    GenServer.call(__MODULE__, {:block, issue_id, blocker_ids}, 10_000)
  end

  @doc """
  Adds a comment to an issue.
  """
  @spec add_comment(String.t(), String.t(), keyword()) :: {:ok, Issue.t()} | {:error, term()}
  def add_comment(issue_id, comment, opts \\ []) do
    GenServer.call(__MODULE__, {:add_comment, issue_id, comment, opts}, 10_000)
  end

  @doc """
  Updates issue fields.
  """
  @spec update_issue(String.t(), map()) :: {:ok, Issue.t()} | {:error, term()}
  def update_issue(issue_id, updates) do
    GenServer.call(__MODULE__, {:update_issue, issue_id, updates}, 10_000)
  end

  @doc """
  Transitions issue via event.
  """
  @spec transition_issue(String.t(), atom()) :: {:ok, Issue.t()} | {:error, term()}
  def transition_issue(issue_id, event) do
    GenServer.call(__MODULE__, {:transition, issue_id, event}, 10_000)
  end

  @doc """
  Subscribes to issue events for a specific issue or all issues.
  """
  @spec subscribe(String.t() | :all) :: :ok
  def subscribe(issue_id_or_all \\ :all) do
    topic =
      case issue_id_or_all do
        :all -> @topic
        id -> "#{@topic}:#{id}"
      end

    Phoenix.PubSub.subscribe(@pubsub, topic)
  end

  @doc """
  Unsubscribes from issue events.
  """
  @spec unsubscribe(String.t() | :all) :: :ok
  def unsubscribe(issue_id_or_all \\ :all) do
    topic =
      case issue_id_or_all do
        :all -> @topic
        id -> "#{@topic}:#{id}"
      end

    Phoenix.PubSub.unsubscribe(@pubsub, topic)
  end

  @doc """
  Gets tracker statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Syncs issues to external system.
  """
  @spec sync_to_external(atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def sync_to_external(system, opts \\ []) do
    GenServer.call(__MODULE__, {:sync_external, system, opts}, 60_000)
  end

  @doc """
  Triggers a pipeline for an issue.
  """
  @spec trigger_pipeline(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def trigger_pipeline(issue_id, pipeline_id) do
    GenServer.call(__MODULE__, {:trigger_pipeline, issue_id, pipeline_id}, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    # Create ETS table for fast lookups
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %{
      issues: %{},
      by_hierarchical_id: %{},
      subscribers: %{},
      watchers: MapSet.new(),
      config: Map.new(opts)
    }

    Logger.info("[IssueTracker] Started")

    {:ok, state}
  end

  @impl true
  def handle_call({:create_from_text, text, opts}, _from, state) do
    case Extractor.extract(text, opts) do
      {:ok, issues} ->
        {created_issues, new_state} =
          Enum.reduce(issues, {[], state}, fn issue_data, {acc, st} ->
            {:ok, issue, updated_state} = do_create_issue(issue_data, st)
            {[issue | acc], updated_state}
          end)

        created_issues = Enum.reverse(created_issues)

        # Auto-start first issue if requested
        final_state =
          if Keyword.get(opts, :auto_start, false) and created_issues != [] do
            first = List.first(created_issues)

            case do_transition(first.id, :start, new_state) do
              {:ok, _issue, updated} -> updated
              _ -> new_state
            end
          else
            new_state
          end

        emit_telemetry(:batch_created, %{count: length(created_issues)}, %{
          source: Keyword.get(opts, :source, "text")
        })

        {:reply, {:ok, created_issues}, final_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:create_issue, attrs}, _from, state) do
    {:ok, issue, new_state} = do_create_issue(attrs, state)
    {:reply, {:ok, issue}, new_state}
  end

  @impl true
  def handle_call({:get_issue, issue_id}, _from, state) do
    case Map.get(state.issues, issue_id) do
      nil -> {:reply, {:error, :not_found}, state}
      issue -> {:reply, {:ok, issue}, state}
    end
  end

  @impl true
  def handle_call({:get_by_hierarchical_id, hierarchical_id}, _from, state) do
    case Map.get(state.by_hierarchical_id, hierarchical_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      issue_id ->
        issue = Map.get(state.issues, issue_id)
        {:reply, {:ok, issue}, state}
    end
  end

  @impl true
  def handle_call({:list_issues, filters}, _from, state) do
    issues =
      state.issues
      |> Map.values()
      |> apply_filters(filters)
      |> Enum.sort_by(& &1.hierarchical_id)

    {:reply, issues, state}
  end

  @impl true
  def handle_call({:transition, issue_id, event}, _from, state) do
    case do_transition(issue_id, event, state) do
      {:ok, issue, new_state} ->
        {:reply, {:ok, issue}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:update_progress, issue_id, percent}, _from, state) do
    case Map.get(state.issues, issue_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      issue ->
        case Issue.update_progress(issue, percent) do
          {:ok, updated} ->
            new_state = put_issue(state, updated)
            broadcast({:issue_updated, updated, %{progress_percent: percent}})
            emit_telemetry(:progress_updated, %{percent: percent}, %{issue_id: issue_id})
            {:reply, {:ok, updated}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:block, issue_id, blocker_ids}, _from, state) do
    case Map.get(state.issues, issue_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      issue ->
        updated = %{issue | blocked_by: blocker_ids}

        case Issue.transition(updated, :block) do
          {:ok, blocked} ->
            new_state = put_issue(state, blocked)
            broadcast({:issue_blocked, blocked, blocker_ids})
            maybe_trigger_pipeline(blocked, :in_progress, :blocked, new_state)
            {:reply, {:ok, blocked}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:add_comment, issue_id, comment, opts}, _from, state) do
    case Map.get(state.issues, issue_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      issue ->
        comments = Map.get(issue.metadata, :comments, [])

        new_comment = %{
          id: Ecto.UUID.generate(),
          text: comment,
          author: Keyword.get(opts, :author, "system"),
          created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }

        updated_metadata = Map.put(issue.metadata, :comments, comments ++ [new_comment])
        updated = %{issue | metadata: updated_metadata}

        new_state = put_issue(state, updated)
        broadcast({:issue_commented, updated, new_comment})
        emit_telemetry(:comment_added, %{}, %{issue_id: issue_id})

        {:reply, {:ok, updated}, new_state}
    end
  end

  @impl true
  def handle_call({:update_issue, issue_id, updates}, _from, state) do
    case Map.get(state.issues, issue_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      issue ->
        changeset = Issue.changeset(issue, updates)

        if changeset.valid? do
          updated = Ecto.Changeset.apply_changes(changeset)
          new_state = put_issue(state, updated)
          broadcast({:issue_updated, updated, updates})
          emit_telemetry(:updated, %{}, %{issue_id: issue_id, fields: Map.keys(updates)})
          {:reply, {:ok, updated}, new_state}
        else
          {:reply, {:error, changeset.errors}, state}
        end
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    issues = Map.values(state.issues)

    stats = %{
      total: length(issues),
      by_status: Enum.frequencies_by(issues, & &1.status),
      by_priority: Enum.frequencies_by(issues, & &1.priority),
      completed: Enum.count(issues, &(&1.status == :done)),
      blocked: Enum.count(issues, &Issue.blocked?/1),
      in_progress: Enum.count(issues, &(&1.status == :in_progress)),
      estimated_total_minutes: issues |> Enum.map(&(&1.estimated_minutes || 0)) |> Enum.sum(),
      actual_total_minutes: issues |> Enum.map(&(&1.actual_minutes || 0)) |> Enum.sum()
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:sync_external, system, opts}, _from, state) do
    result = do_sync_external(system, state.issues, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:trigger_pipeline, issue_id, pipeline_id}, _from, state) do
    case Map.get(state.issues, issue_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      issue ->
        result = do_trigger_pipeline(issue, pipeline_id)
        {:reply, result, state}
    end
  end

  @impl true
  def handle_info({:dependency_completed, completed_issue_id}, state) do
    # Check if any blocked issues can be unblocked
    new_state =
      state.issues
      |> Map.values()
      |> Enum.filter(&(&1.status == :blocked))
      |> Enum.filter(&(completed_issue_id in &1.blocked_by))
      |> Enum.reduce(state, fn issue, acc ->
        new_blocked_by = List.delete(issue.blocked_by, completed_issue_id)
        updated = %{issue | blocked_by: new_blocked_by}

        if new_blocked_by == [] do
          case Issue.transition(updated, :unblock) do
            {:ok, unblocked} ->
              broadcast({:issue_unblocked, unblocked})
              put_issue(acc, unblocked)

            _ ->
              put_issue(acc, updated)
          end
        else
          put_issue(acc, updated)
        end
      end)

    {:noreply, new_state}
  end

  # Private functions

  # Handle Issue struct passed from Extractor
  defp do_create_issue(%Issue{} = existing_issue, state) do
    # Ensure ID is set
    issue =
      if existing_issue.id do
        existing_issue
      else
        %{existing_issue | id: Ecto.UUID.generate()}
      end

    # Transition to todo
    {:ok, issue} = Issue.transition(issue, :create)

    new_state =
      state
      |> put_issue(issue)
      |> maybe_index_hierarchical(issue)

    # Store in ETS
    :ets.insert(@ets_table, {issue.id, issue})

    broadcast({:issue_created, issue})
    emit_telemetry(:created, %{}, %{issue_id: issue.id, hierarchical_id: issue.hierarchical_id})

    {:ok, issue, new_state}
  end

  # Handle map attrs for creating new issue
  defp do_create_issue(attrs, state) when is_map(attrs) do
    issue =
      attrs
      |> Map.put_new(:id, Ecto.UUID.generate())
      |> Issue.new()

    # Transition to todo
    {:ok, issue} = Issue.transition(issue, :create)

    new_state =
      state
      |> put_issue(issue)
      |> maybe_index_hierarchical(issue)

    # Store in ETS
    :ets.insert(@ets_table, {issue.id, issue})

    broadcast({:issue_created, issue})
    emit_telemetry(:created, %{}, %{issue_id: issue.id, hierarchical_id: issue.hierarchical_id})

    {:ok, issue, new_state}
  end

  defp do_transition(issue_id, event, state) do
    case Map.get(state.issues, issue_id) do
      nil ->
        {:error, :not_found}

      issue ->
        from_status = issue.status

        case Issue.transition(issue, event) do
          {:ok, transitioned} ->
            to_status = transitioned.status
            new_state = put_issue(state, transitioned)

            # Update ETS
            :ets.insert(@ets_table, {transitioned.id, transitioned})

            broadcast({:issue_transitioned, transitioned, from_status, to_status})

            emit_telemetry(:transitioned, %{}, %{
              issue_id: issue_id,
              from: from_status,
              to: to_status,
              event: event
            })

            # Handle completion
            if to_status == :done do
              broadcast({:issue_completed, transitioned})
              send(self(), {:dependency_completed, issue_id})
            end

            # Trigger pipeline
            maybe_trigger_pipeline(transitioned, from_status, to_status, new_state)

            {:ok, transitioned, new_state}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp put_issue(state, issue) do
    %{state | issues: Map.put(state.issues, issue.id, issue)}
  end

  defp maybe_index_hierarchical(state, %{hierarchical_id: nil}), do: state

  defp maybe_index_hierarchical(state, %{hierarchical_id: hid, id: id}) do
    %{state | by_hierarchical_id: Map.put(state.by_hierarchical_id, hid, id)}
  end

  defp apply_filters(issues, []), do: issues

  defp apply_filters(issues, [{:status, status} | rest]) when is_atom(status) do
    issues
    |> Enum.filter(&(&1.status == status))
    |> apply_filters(rest)
  end

  defp apply_filters(issues, [{:status, statuses} | rest]) when is_list(statuses) do
    issues
    |> Enum.filter(&(&1.status in statuses))
    |> apply_filters(rest)
  end

  defp apply_filters(issues, [{:priority, priority} | rest]) do
    issues
    |> Enum.filter(&(&1.priority == priority))
    |> apply_filters(rest)
  end

  defp apply_filters(issues, [{:labels, labels} | rest]) when is_list(labels) do
    issues
    |> Enum.filter(fn issue ->
      Enum.any?(labels, &(&1 in issue.labels))
    end)
    |> apply_filters(rest)
  end

  defp apply_filters(issues, [{:assignee, assignee} | rest]) do
    issues
    |> Enum.filter(&(&1.assignee == assignee))
    |> apply_filters(rest)
  end

  defp apply_filters(issues, [{:parent_id, parent_id} | rest]) do
    issues
    |> Enum.filter(&(&1.parent_id == parent_id))
    |> apply_filters(rest)
  end

  defp apply_filters(issues, [_ | rest]), do: apply_filters(issues, rest)

  defp broadcast(message) do
    Phoenix.PubSub.broadcast(@pubsub, @topic, message)

    # Also broadcast to specific issue topic
    case message do
      {_, %{id: id}, _} -> Phoenix.PubSub.broadcast(@pubsub, "#{@topic}:#{id}", message)
      {_, %{id: id}, _, _} -> Phoenix.PubSub.broadcast(@pubsub, "#{@topic}:#{id}", message)
      {_, %{id: id}} -> Phoenix.PubSub.broadcast(@pubsub, "#{@topic}:#{id}", message)
      _ -> :ok
    end
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      @telemetry_prefix ++ [event],
      Map.merge(%{timestamp: System.system_time(:millisecond)}, measurements),
      metadata
    )
  end

  defp maybe_trigger_pipeline(issue, from_status, to_status, _state) do
    pipeline_id =
      Map.get(@pipeline_triggers, {from_status, to_status}) ||
        Map.get(@pipeline_triggers, {:any, to_status})

    if pipeline_id do
      do_trigger_pipeline(issue, pipeline_id)
    end
  end

  defp do_trigger_pipeline(issue, pipeline_id) do
    Logger.info("[IssueTracker] Triggering pipeline #{pipeline_id} for issue #{issue.id}")

    # Check if pipeline executor exists
    case Code.ensure_loaded?(Prismatic.AIAD.Pipeline.Executor) do
      true ->
        Prismatic.AIAD.Pipeline.Executor.execute(pipeline_id, %{
          issue_id: issue.id,
          issue: issue
        })

      false ->
        Logger.debug("[IssueTracker] Pipeline executor not available")
        {:ok, %{pipeline_id: pipeline_id, status: :skipped}}
    end
  end

  defp do_sync_external(system, issues, opts) do
    case get_adapter_module(system) do
      {:ok, adapter_module} ->
        if Code.ensure_loaded?(adapter_module) do
          adapter_module.sync(Map.values(issues), opts)
        else
          {:error, {:adapter_not_loaded, system}}
        end

      :error ->
        {:error, {:adapter_not_found, system}}
    end
  end

  defp get_adapter_module(:github), do: {:ok, Prismatic.Issues.Adapters.GitHub}
  defp get_adapter_module(:gitlab), do: {:ok, Prismatic.Issues.Adapters.GitLab}
  defp get_adapter_module(:jira), do: {:ok, Prismatic.Issues.Adapters.Jira}
  defp get_adapter_module(:linear), do: {:ok, Prismatic.Issues.Adapters.Linear}
  defp get_adapter_module(_), do: :error
end
