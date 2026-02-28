defmodule Prismatic.Session.MandatoryTracker do
  @moduledoc """
  MANDATORY Session Tracking Engine

  Provides the core tracking infrastructure for mandatory GitLab session enforcement.
  This module cannot be bypassed and is required for ALL Claude Code sessions.

  AUTHORITY: COSMIC CLEARANCE - Ultimate Enforcement
  BYPASS: FORBIDDEN - No escape flags allowed
  """

  use GenServer
  require Logger

  alias Prismatic.Session.GitLabEnforcer
  alias Prismatic.Session.ProgressCalculator

  defstruct [
    :session_id,
    :enforcer,
    :start_time,
    :last_activity,
    :progress_percentage,
    :total_actions,
    :files_modified,
    :milestones_reached
  ]

  @type t :: %__MODULE__{
          session_id: String.t(),
          enforcer: GitLabEnforcer.t() | nil,
          start_time: DateTime.t(),
          last_activity: DateTime.t(),
          progress_percentage: integer(),
          total_actions: integer(),
          files_modified: [String.t()],
          milestones_reached: [String.t()]
        }

  # Client API

  @doc """
  Start mandatory tracking for a session (REQUIRED)
  """
  def start_session_tracking(session_data) do
    Logger.info("[MandatoryTracker] Starting MANDATORY tracking for session #{session_data.id}")

    # Generate unique session ID if not provided
    session_id = session_data.id || generate_session_id()

    # Start the tracker GenServer
    case GenServer.start_link(__MODULE__, {session_id, session_data},
           name: {:global, {:session_tracker, session_id}}
         ) do
      {:ok, pid} ->
        Logger.info("[MandatoryTracker] ✅ Mandatory tracking started for session #{session_id}")
        {:ok, pid, session_id}

      {:error, {:already_started, pid}} ->
        Logger.warning("[MandatoryTracker] Session #{session_id} already being tracked")
        {:ok, pid, session_id}

      {:error, reason} ->
        Logger.error(
          "[MandatoryTracker] ❌ Failed to start mandatory tracking: #{inspect(reason)}"
        )

        raise "MANDATORY session tracking failed to start: #{reason}. Session blocked."
    end
  end

  @doc """
  Track an action during the session (AUTOMATIC)
  """
  def track_action(session_id, action, metadata \\ %{}) do
    case :global.whereis_name({:session_tracker, session_id}) do
      :undefined ->
        Logger.error("[MandatoryTracker] No tracker found for session #{session_id}")
        {:error, :tracker_not_found}

      pid ->
        GenServer.call(pid, {:track_action, action, metadata}, 10_000)
    end
  end

  @doc """
  Complete session tracking and cleanup
  """
  def complete_session(session_id, summary \\ %{}) do
    case :global.whereis_name({:session_tracker, session_id}) do
      :undefined ->
        Logger.error("[MandatoryTracker] No tracker found for session #{session_id}")
        {:error, :tracker_not_found}

      pid ->
        GenServer.call(pid, {:complete_session, summary}, 30_000)
    end
  end

  @doc """
  Get current session status
  """
  def get_session_status(session_id) do
    case :global.whereis_name({:session_tracker, session_id}) do
      :undefined ->
        {:error, :tracker_not_found}

      pid ->
        GenServer.call(pid, :get_status, 5_000)
    end
  end

  # GenServer Implementation

  @impl true
  def init({session_id, session_data}) do
    Logger.info("[MandatoryTracker] Initializing tracker for session #{session_id}")

    # Create mandatory GitLab issue
    # GitLabEnforcer.create_mandatory_issue always succeeds, no error case needed
    {:ok, enforcer} = GitLabEnforcer.create_mandatory_issue(session_data)

    state = %__MODULE__{
      session_id: session_id,
      enforcer: enforcer,
      start_time: DateTime.utc_now(),
      last_activity: DateTime.utc_now(),
      progress_percentage: 0,
      total_actions: 0,
      files_modified: [],
      milestones_reached: ["session_started"]
    }

    # Schedule periodic health checks
    schedule_health_check()

    Logger.info(
      "[MandatoryTracker] ✅ Tracker initialized with GitLab issue #{enforcer.gitlab_issue_id}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:track_action, action, metadata}, _from, state) do
    Logger.debug("[MandatoryTracker] Tracking action: #{action}")

    # Update state
    new_state = %{
      state
      | last_activity: DateTime.utc_now(),
        total_actions: state.total_actions + 1,
        files_modified: update_files_modified(state.files_modified, metadata)
    }

    # Calculate progress
    progress = ProgressCalculator.calculate_progress(new_state, action, metadata)

    # Update GitLab issue with progress
    case GitLabEnforcer.add_progress_comment(state.session_id, action, progress) do
      {:ok, _} ->
        updated_state = %{new_state | progress_percentage: progress.percentage}

        # Check for milestones
        milestones = check_milestones(updated_state, progress)
        final_state = %{updated_state | milestones_reached: milestones}

        {:reply, {:ok, :action_tracked}, final_state}

      {:error, reason} ->
        Logger.error("[MandatoryTracker] Failed to update GitLab issue: #{reason}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:complete_session, summary}, _from, state) do
    Logger.info("[MandatoryTracker] Completing session #{state.session_id}")

    # Calculate final summary
    final_summary = generate_final_summary(state, summary)

    # Complete GitLab issue
    case GitLabEnforcer.complete_session(state.session_id, final_summary) do
      {:ok, _} ->
        Logger.info("[MandatoryTracker] ✅ Session #{state.session_id} completed successfully")
        {:stop, :normal, {:ok, :session_completed}, state}

      {:error, reason} ->
        Logger.error("[MandatoryTracker] Failed to complete session: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      session_id: state.session_id,
      start_time: state.start_time,
      last_activity: state.last_activity,
      progress_percentage: state.progress_percentage,
      total_actions: state.total_actions,
      files_modified: length(state.files_modified),
      milestones_reached: state.milestones_reached,
      gitlab_issue_id: state.enforcer.gitlab_issue_id,
      gitlab_issue_url: state.enforcer.issue_url
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Verify session is still active
    time_since_activity = DateTime.diff(DateTime.utc_now(), state.last_activity, :minute)

    if time_since_activity > 30 do
      Logger.warning(
        "[MandatoryTracker] Session #{state.session_id} inactive for #{time_since_activity} minutes"
      )

      # Add inactivity comment to GitLab issue
      _inactivity_comment = """
      ## ⚠️ Session Inactivity Alert

      **Session ID**: `#{state.session_id}`
      **Inactive Duration**: #{time_since_activity} minutes
      **Last Activity**: #{DateTime.to_iso8601(state.last_activity)}

      Session appears to be inactive. Monitoring continues...
      """

      GitLabEnforcer.add_progress_comment(state.session_id, "Inactivity Alert", %{
        percentage: state.progress_percentage,
        status: :inactive,
        notes: "Session inactive for #{time_since_activity} minutes"
      })
    end

    # Schedule next health check
    schedule_health_check()
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info(
      "[MandatoryTracker] Tracker terminating for session #{state.session_id}: #{inspect(reason)}"
    )

    # If not normal termination, add emergency comment
    if reason != :normal do
      _emergency_comment = """
      ## 🚨 Session Tracking Terminated

      **Session ID**: `#{state.session_id}`
      **Termination Reason**: #{inspect(reason)}
      **Time**: #{DateTime.utc_now() |> DateTime.to_iso8601()}

      Session tracking was terminated unexpectedly. Manual investigation may be required.
      """

      GitLabEnforcer.add_progress_comment(state.session_id, "Emergency Termination", %{
        percentage: state.progress_percentage,
        status: :terminated,
        notes: "Tracker terminated: #{inspect(reason)}"
      })
    end

    :ok
  end

  # Private functions

  defp generate_session_id do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(~r/[:-]/, "")
    "session-#{timestamp}-#{:rand.uniform(9999)}"
  end

  defp schedule_health_check do
    # 5 minutes
    Process.send_after(self(), :health_check, 5 * 60 * 1000)
  end

  defp update_files_modified(current_files, metadata) do
    new_files = Map.get(metadata, :files_modified, [])

    current_files
    |> Enum.concat(new_files)
    |> Enum.uniq()
  end

  defp check_milestones(state, progress) do
    current_milestones = state.milestones_reached

    new_milestones =
      []
      |> maybe_add_milestone(progress.percentage >= 25, "quarter_complete", current_milestones)
      |> maybe_add_milestone(progress.percentage >= 50, "half_complete", current_milestones)
      |> maybe_add_milestone(
        progress.percentage >= 75,
        "three_quarters_complete",
        current_milestones
      )
      |> maybe_add_milestone(progress.percentage >= 90, "near_complete", current_milestones)
      |> maybe_add_milestone(progress.status == :completed, "completed", current_milestones)

    Enum.concat(current_milestones, new_milestones) |> Enum.uniq()
  end

  defp maybe_add_milestone(milestones, condition, milestone_name, existing) do
    if condition and milestone_name not in existing do
      [milestone_name | milestones]
    else
      milestones
    end
  end

  defp generate_final_summary(state, provided_summary) do
    duration = DateTime.diff(DateTime.utc_now(), state.start_time, :minute)

    %{
      description: Map.get(provided_summary, :description, "Claude Code session completed"),
      deliverables: Map.get(provided_summary, :deliverables, []),
      compilation_status: Map.get(provided_summary, :compilation_status, "Not checked"),
      test_status: Map.get(provided_summary, :test_status, "Not checked"),
      quality_status: Map.get(provided_summary, :quality_status, "Not checked"),
      next_steps: Map.get(provided_summary, :next_steps, []),
      duration_minutes: duration,
      total_actions: state.total_actions,
      files_modified_count: length(state.files_modified),
      milestones_reached: state.milestones_reached
    }
  end
end
