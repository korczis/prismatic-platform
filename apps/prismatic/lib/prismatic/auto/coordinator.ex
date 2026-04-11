defmodule Prismatic.Auto.Coordinator do
  @moduledoc """
  Main orchestrator GenServer for the Auto GitLab development loop.

  Drives the autonomous cycle: pick issue -> analyze -> implement -> test ->
  commit -> sync to GitLab -> pick next. Broadcasts state changes via PubSub
  for real-time dashboard updates.

  ## PubSub Topics

  - `"auto:status"` - Overall coordinator status changes
  - `"auto:work_item"` - Current work item updates
  - `"auto:queue"` - Queue changes
  - `"auto:history"` - History updates
  - `"auto:progress"` - Real-time progress log entries

  ## API

      Coordinator.start_loop()          # Begin the auto loop
      Coordinator.stop_loop()           # Stop after current item
      Coordinator.pause_loop()          # Pause after current item
      Coordinator.get_state()           # Get full coordinator state
      Coordinator.refresh_queue()       # Re-fetch issues from GitLab

  ## Configuration

      config :prismatic, Prismatic.Auto.Coordinator,
        gitlab_token: System.get_env("GITLAB_TOKEN"),
        gitlab_project_id: "korczis/prismatic-platform",
        max_cycles: :infinity,
        cycle_delay_ms: 5_000,
        auto_close_issues: false
  """

  use GenServer

  require Logger

  alias Prismatic.Auto.{Committer, Executor, GitLabSync, Picker, WorkItem}

  @pubsub Prismatic.PubSub
  @default_cycle_delay 5_000

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Starts the Coordinator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Begins the autonomous development loop.
  """
  @spec start_loop :: :ok | {:error, term()}
  def start_loop do
    GenServer.call(__MODULE__, :start_loop, 15_000)
  end

  @doc """
  Stops the loop after the current work item completes.
  """
  @spec stop_loop :: :ok
  def stop_loop do
    GenServer.call(__MODULE__, :stop_loop, 15_000)
  end

  @doc """
  Pauses the loop after the current work item completes.
  """
  @spec pause_loop :: :ok
  def pause_loop do
    GenServer.call(__MODULE__, :pause_loop, 15_000)
  end

  @doc """
  Returns the full coordinator state for dashboard display.
  """
  @spec get_state :: map()
  def get_state do
    GenServer.call(__MODULE__, :get_state, 15_000)
  end

  @doc """
  Re-fetches issues from GitLab and updates the queue.
  """
  @spec refresh_queue :: {:ok, integer()} | {:error, term()}
  def refresh_queue do
    GenServer.call(__MODULE__, :refresh_queue, 30_000)
  end

  @doc """
  Skips the current work item and moves to the next.
  """
  @spec skip_current :: :ok
  def skip_current do
    GenServer.cast(__MODULE__, :skip_current)
  end

  # ============================================================================
  # GENSERVER CALLBACKS
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      status: :idle,
      current_item: nil,
      queue: [],
      history: [],
      cycle_count: 0,
      config: build_config(opts),
      last_sync_at: nil,
      error_count: 0
    }

    Logger.info("[Auto.Coordinator] Initialized (idle)")
    {:ok, state}
  end

  @impl true
  def handle_call(:start_loop, _from, %{status: :running} = state) do
    {:reply, {:error, :already_running}, state}
  end

  def handle_call(:start_loop, _from, state) do
    :telemetry.execute([:auto, :coordinator, :loop], %{action: :start}, %{})
    state = %{state | status: :running}
    broadcast_status(state)
    send(self(), :execute_next)
    Logger.info("[Auto.Coordinator] Loop started")
    {:reply, :ok, state}
  end

  def handle_call(:stop_loop, _from, state) do
    :telemetry.execute([:auto, :coordinator, :loop], %{action: :stop}, %{})
    state = %{state | status: :stopping}
    broadcast_status(state)
    Logger.info("[Auto.Coordinator] Loop stopping after current item")
    {:reply, :ok, state}
  end

  def handle_call(:pause_loop, _from, state) do
    :telemetry.execute([:auto, :coordinator, :loop], %{action: :pause}, %{})
    state = %{state | status: :paused}
    broadcast_status(state)
    Logger.info("[Auto.Coordinator] Loop paused")
    {:reply, :ok, state}
  end

  def handle_call(:get_state, _from, state) do
    {:reply, sanitize_state(state), state}
  end

  def handle_call(:refresh_queue, _from, state) do
    case fetch_queue(state.config) do
      {:ok, items} ->
        state = %{
          state
          | queue: items,
            last_sync_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        broadcast_queue(state)
        {:reply, {:ok, length(items)}, state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_cast(:skip_current, %{current_item: nil} = state) do
    {:noreply, state}
  end

  def handle_cast(:skip_current, %{current_item: item} = state) do
    case WorkItem.transition(item, :skipped) do
      {:ok, skipped} ->
        state = %{state | current_item: nil, history: [skipped | state.history]}
        broadcast_work_item(state)
        broadcast_history(state)
        send(self(), :execute_next)
        {:noreply, state}

      {:error, _} ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:execute_next, %{status: status} = state)
      when status in [:stopping, :paused, :idle] do
    state = if status == :stopping, do: %{state | status: :idle}, else: state
    broadcast_status(state)
    {:noreply, state}
  end

  def handle_info(:execute_next, %{status: :running} = state) do
    state = ensure_queue(state)

    case state.queue do
      [] ->
        Logger.info("[Auto.Coordinator] Queue empty, waiting for issues...")
        state = %{state | status: :idle}
        broadcast_status(state)
        {:noreply, state}

      [next | rest] ->
        state = %{state | queue: rest, current_item: next, cycle_count: state.cycle_count + 1}
        broadcast_queue(state)

        # Execute the full pipeline for this item
        state = execute_pipeline(state)

        # Schedule next cycle
        delay = Map.get(state.config, :cycle_delay_ms, @default_cycle_delay)
        Process.send_after(self(), :execute_next, delay)

        {:noreply, state}
    end
  end

  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # PIPELINE EXECUTION
  # ============================================================================

  defp execute_pipeline(state) do
    item = state.current_item
    config = state.config.gitlab

    item = transition_or_fail(item, :picked)
    broadcast_work_item(%{state | current_item: item})

    result =
      with {:ok, item} <- transition_and_broadcast(item, :analyzing, state),
           {:ok, item} <- Executor.analyze(item, config),
           {:ok, item} <- transition_and_broadcast(item, :implementing, state),
           item <- WorkItem.log(item, "Implementation delegated to autonomous system"),
           {:ok, item} <- transition_and_broadcast(item, :testing, state),
           {:ok, item} <- Executor.test(item),
           {:ok, item} <- Executor.validate(item),
           {:ok, item} <- transition_and_broadcast(item, :committing, state),
           {:ok, item} <- do_commit(item),
           {:ok, item} <- transition_and_broadcast(item, :syncing, state),
           {:ok, item} <- do_sync(item, config),
           {:ok, item} <- WorkItem.transition(item, :completed) do
        {:ok, item}
      end

    case result do
      {:ok, completed_item} ->
        :telemetry.execute([:auto, :coordinator, :pipeline], %{result: :completed}, %{
          gitlab_iid: completed_item.gitlab_iid,
          duration: Prismatic.Auto.WorkItem.duration(completed_item)
        })

        Logger.info("[Auto.Coordinator] Completed issue ##{completed_item.gitlab_iid}")
        finalize_item(state, completed_item)

      {:error, %WorkItem{} = failed_item} ->
        :telemetry.execute([:auto, :coordinator, :pipeline], %{result: :failed}, %{
          gitlab_iid: failed_item.gitlab_iid,
          error: failed_item.error
        })

        Logger.warning(
          "[Auto.Coordinator] Failed issue ##{failed_item.gitlab_iid}: #{failed_item.error}"
        )

        # Try to report failure to GitLab (non-blocking)
        try do
          GitLabSync.update_issue_failed(config, failed_item)
        rescue
          e in [ArgumentError, RuntimeError, ErlangError] ->
            Logger.warning(
              "[Auto.Coordinator] Failed to report issue failure to GitLab: #{Exception.message(e)}"
            )
        end

        finalize_item(state, failed_item)

      {:error, reason} ->
        Logger.warning("[Auto.Coordinator] Pipeline error: #{inspect(reason)}")
        failed = %{item | status: :failed, error: inspect(reason)}
        finalize_item(state, failed)
    end
  end

  defp finalize_item(state, item) do
    Committer.return_to_main()

    state = %{
      state
      | current_item: nil,
        history: [item | Enum.take(state.history, 99)],
        error_count:
          if(item.status == :failed, do: state.error_count + 1, else: state.error_count)
    }

    broadcast_work_item(state)
    broadcast_history(state)
    state
  end

  defp transition_and_broadcast(item, new_status, state) do
    case WorkItem.transition(item, new_status) do
      {:ok, updated} ->
        broadcast_work_item(%{state | current_item: updated})
        broadcast_progress(updated, "Phase: #{new_status}")
        {:ok, updated}

      {:error, reason} ->
        {:error, %{item | status: :failed, error: reason}}
    end
  end

  defp transition_or_fail(item, new_status) do
    case WorkItem.transition(item, new_status) do
      {:ok, updated} -> updated
      {:error, _} -> item
    end
  end

  defp do_commit(item) do
    analysis = item.analysis || %{}
    commit_type = Map.get(analysis, :suggested_type, "feat")
    commit_scope = Map.get(analysis, :suggested_scope, "platform")

    with {:ok, branch} <- Committer.create_branch(item) do
      item = %{item | branch_name: branch}

      case Committer.commit_changes(item, %{
             type: commit_type,
             scope: commit_scope,
             message: "autonomous: #{item.title}"
           }) do
        {:ok, sha} ->
          item = %{item | commit_sha: sha}
          item = WorkItem.log(item, "Committed: #{sha} on #{branch}")

          case Committer.push(branch) do
            :ok -> {:ok, item}
            {:error, reason} -> {:ok, WorkItem.log(item, "Push skipped: #{reason}")}
          end

        {:error, :nothing_to_commit} ->
          {:ok, WorkItem.log(item, "No changes to commit")}

        {:error, reason} ->
          {:error, %{item | error: "Commit failed: #{inspect(reason)}"}}
      end
    else
      {:error, reason} ->
        {:error, %{item | error: "Branch creation failed: #{inspect(reason)}"}}
    end
  end

  defp do_sync(item, config) do
    case GitLabSync.update_issue_completed(config, item) do
      {:ok, _} ->
        item = WorkItem.log(item, "GitLab issue updated")
        {:ok, item}

      {:error, reason} ->
        # Sync failure is non-blocking
        item = WorkItem.log(item, "GitLab sync warning: #{inspect(reason)}")
        {:ok, item}
    end
  end

  # ============================================================================
  # QUEUE MANAGEMENT
  # ============================================================================

  defp ensure_queue(%{queue: []} = state) do
    case fetch_queue(state.config) do
      {:ok, items} ->
        %{state | queue: items, last_sync_at: DateTime.truncate(DateTime.utc_now(), :second)}

      {:error, reason} ->
        Logger.warning("[Auto.Coordinator] Queue fetch failed: #{inspect(reason)}")
        state
    end
  end

  defp ensure_queue(state), do: state

  defp fetch_queue(config) do
    gitlab_config = Map.get(config, :gitlab, %{})

    if Map.get(gitlab_config, :token) do
      Picker.fetch_and_rank(gitlab_config, %{max_issues: 20})
    else
      Logger.warning("[Auto.Coordinator] GitLab credentials not configured, using empty queue")
      {:ok, []}
    end
  end

  # ============================================================================
  # PUBSUB BROADCASTING
  # ============================================================================

  defp broadcast_status(state) do
    Phoenix.PubSub.broadcast(
      @pubsub,
      "auto:status",
      {:auto_status_changed,
       %{
         status: state.status,
         cycle_count: state.cycle_count,
         queue_size: length(state.queue),
         error_count: state.error_count,
         last_sync_at: state.last_sync_at
       }}
    )
  end

  defp broadcast_work_item(state) do
    Phoenix.PubSub.broadcast(@pubsub, "auto:work_item", {:work_item_updated, state.current_item})
  end

  defp broadcast_queue(state) do
    Phoenix.PubSub.broadcast(@pubsub, "auto:queue", {:queue_updated, state.queue})
  end

  defp broadcast_history(state) do
    Phoenix.PubSub.broadcast(
      @pubsub,
      "auto:history",
      {:history_updated, Enum.take(state.history, 20)}
    )
  end

  defp broadcast_progress(item, message) do
    Phoenix.PubSub.broadcast(
      @pubsub,
      "auto:progress",
      {:progress_log,
       %{
         item_id: item.id,
         gitlab_iid: item.gitlab_iid,
         message: message,
         status: item.status,
         timestamp: DateTime.truncate(DateTime.utc_now(), :second)
       }}
    )
  end

  # ============================================================================
  # CONFIGURATION
  # ============================================================================

  defp build_config(opts) do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    %{
      gitlab: %{
        token:
          Keyword.get(opts, :gitlab_token) || Keyword.get(app_config, :gitlab_token) ||
            System.get_env("GITLAB_TOKEN"),
        project_id:
          Keyword.get(opts, :gitlab_project_id) || Keyword.get(app_config, :gitlab_project_id) ||
            System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
        base_url:
          Keyword.get(opts, :gitlab_base_url) || Keyword.get(app_config, :gitlab_base_url) ||
            "https://gitlab.com/api/v4"
      },
      max_cycles:
        Keyword.get(opts, :max_cycles) || Keyword.get(app_config, :max_cycles, :infinity),
      cycle_delay_ms:
        Keyword.get(opts, :cycle_delay_ms) ||
          Keyword.get(app_config, :cycle_delay_ms, @default_cycle_delay),
      auto_close_issues:
        Keyword.get(opts, :auto_close_issues) ||
          Keyword.get(app_config, :auto_close_issues, false)
    }
  end

  defp sanitize_state(state) do
    %{
      status: state.status,
      current_item: state.current_item,
      queue: state.queue,
      history: Enum.take(state.history, 20),
      cycle_count: state.cycle_count,
      last_sync_at: state.last_sync_at,
      error_count: state.error_count,
      has_gitlab_token: state.config.gitlab.token != nil
    }
  end
end
