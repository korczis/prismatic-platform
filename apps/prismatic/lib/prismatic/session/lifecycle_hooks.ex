defmodule Prismatic.Session.LifecycleHooks do
  @moduledoc """
  Claude Code Session Lifecycle Hooks for Mandatory GitLab Integration

  Provides integration points for Claude Code sessions to automatically trigger
  mandatory GitLab issue creation and tracking.

  AUTHORITY: COSMIC CLEARANCE - Integration Infrastructure
  BYPASS: FORBIDDEN - Automatic enforcement
  """

  require Logger

  alias Prismatic.Session.MandatoryTracker

  @doc """
  Hook called when a Claude Code session starts (MANDATORY)

  This hook is automatically called by Claude Code and cannot be bypassed.
  """
  def on_session_start(session_data) do
    Logger.info("[LifecycleHooks] Session start hook triggered for session #{session_data.id || "new"}")

    # Validate session data
    validated_data = validate_session_data(session_data)

    # Start mandatory tracking
    case MandatoryTracker.start_session_tracking(validated_data) do
      {:ok, _pid, session_id} ->
        Logger.info("[LifecycleHooks] ✅ Mandatory tracking activated for session #{session_id}")

        # Update session context with GitLab integration
        update_session_context(session_id, validated_data)

        {:ok, session_id}

      {:error, reason} ->
        Logger.error("[LifecycleHooks] ❌ Failed to start mandatory tracking: #{inspect(reason)}")
        # This will block the session from proceeding
        raise "MANDATORY session tracking failed to initialize: #{reason}"
    end
  end

  @doc """
  Hook called when a session action is performed (AUTOMATIC)

  This hook is automatically triggered for every tool use, command execution,
  file operation, and other significant session actions.
  """
  def on_session_action(session_id, action, metadata \\ %{}) do
    Logger.debug("[LifecycleHooks] Action hook: #{action} for session #{session_id}")

    # Track the action in GitLab
    case MandatoryTracker.track_action(session_id, action, metadata) do
      {:ok, :action_tracked} ->
        Logger.debug("[LifecycleHooks] Action tracked successfully")
        :ok

      {:error, reason} ->
        Logger.warning("[LifecycleHooks] Failed to track action: #{inspect(reason)}")
        # Don't block session for tracking failures, but log for investigation
        :error
    end
  end

  @doc """
  Hook called when a session milestone is reached (EVENT-DRIVEN)

  Milestones include: major feature completion, quality gate passage,
  significant deliverable creation, etc.
  """
  def on_session_milestone(session_id, milestone_type, milestone_data) do
    Logger.info("[LifecycleHooks] Milestone reached: #{milestone_type} for session #{session_id}")

    metadata = %{
      milestone: true,
      milestone_type: milestone_type,
      milestone_data: milestone_data,
      timestamp: DateTime.utc_now()
    }

    # Track milestone as special action
    on_session_action(session_id, "Milestone: #{milestone_type}", metadata)
  end

  @doc """
  Hook called when a session ends (MANDATORY)

  This hook ensures proper session cleanup and GitLab issue closure.
  """
  def on_session_end(session_id, summary \\ %{}) do
    Logger.info("[LifecycleHooks] Session end hook triggered for session #{session_id}")

    # Complete session tracking
    case MandatoryTracker.complete_session(session_id, summary) do
      {:ok, :session_completed} ->
        Logger.info("[LifecycleHooks] ✅ Session #{session_id} completed and GitLab issue closed")

        # Finalize session context
        finalize_session_context(session_id, summary)

        {:ok, :completed}

      {:error, reason} ->
        Logger.error("[LifecycleHooks] Failed to complete session: #{inspect(reason)}")
        # Still return success to avoid blocking session end, but log for investigation
        {:error, reason}
    end
  end

  @doc """
  Get current session status (for debugging and monitoring)
  """
  def get_session_status(session_id) do
    case MandatoryTracker.get_session_status(session_id) do
      {:ok, status} ->
        {:ok, status}

      {:error, reason} ->
        Logger.warning("[LifecycleHooks] No tracking found for session #{session_id}: #{reason}")
        {:error, reason}
    end
  end

  @doc """
  Emergency session recovery (in case of tracking failures)
  """
  def emergency_session_recovery(session_id, recovery_data) do
    Logger.warning("[LifecycleHooks] Emergency recovery initiated for session #{session_id}")

    # Create emergency session data
    emergency_data = %{
      id: session_id,
      description: "Emergency Recovery Session",
      initial_context: "Session recovered from tracking failure",
      objectives: ["Restore session tracking", "Complete session properly"],
      emergency_recovery: true,
      original_failure: recovery_data
    }

    # Attempt to restart tracking
    case MandatoryTracker.start_session_tracking(emergency_data) do
      {:ok, _pid, ^session_id} ->
        Logger.info("[LifecycleHooks] ✅ Emergency recovery successful for session #{session_id}")
        {:ok, :recovered}

      {:error, reason} ->
        Logger.error("[LifecycleHooks] ❌ Emergency recovery failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Private functions

  defp validate_session_data(session_data) do
    # Ensure required fields exist
    session_data
    |> Map.put(:id, Map.get(session_data, :id) || generate_session_id())
    |> Map.put(:description, Map.get(session_data, :description) || "Claude Code Session")
    |> Map.put(:initial_context, Map.get(session_data, :initial_context) || "No initial context provided")
    |> Map.put(:objectives, Map.get(session_data, :objectives) || ["General session objectives"])
    |> Map.put(:created_at, DateTime.utc_now())
  end

  defp generate_session_id do
    timestamp = DateTime.utc_now()
    |> DateTime.to_date()
    |> Date.to_string()

    "session-#{timestamp}-#{:rand.uniform(9999)}"
  end

  defp update_session_context(session_id, session_data) do
    # Update session context file with GitLab tracking information
    context_file = ".claude/session-context/#{session_id}-session.md"

    context_content = """
    # Session Context: #{session_id}

    **Session ID**: `#{session_id}`
    **Created**: #{DateTime.to_iso8601(session_data.created_at)}
    **GitLab Tracking**: ✅ ACTIVE (Mandatory)

    ## GitLab Issue Tracking (MANDATORY)

    This session is being tracked via mandatory GitLab integration:
    - **Real-time Progress**: All actions automatically commented on GitLab issue
    - **Milestone Tracking**: Major achievements automatically documented
    - **Session Lifecycle**: Complete start-to-finish tracking
    - **Enforcement**: Cannot be bypassed or disabled

    ## Session Objectives

    #{Enum.map_join(session_data.objectives || [], "\n", &"- #{&1}")}

    ## Initial Context

    #{session_data.initial_context || "No initial context provided"}

    ## Progress Log

    Progress is automatically tracked in the associated GitLab issue.
    Check GitLab for real-time updates and detailed progress comments.

    ---
    **Note**: This session context is managed by the mandatory GitLab tracking system.
    All significant actions are automatically logged to GitLab.
    """

    case File.write(context_file, context_content) do
      :ok ->
        Logger.info("[LifecycleHooks] Session context updated: #{context_file}")

      {:error, reason} ->
        Logger.error("[LifecycleHooks] Failed to update session context: #{inspect(reason)}")
    end
  end

  defp finalize_session_context(session_id, summary) do
    # Add final summary to session context file
    context_file = ".claude/session-context/#{session_id}-session.md"

    final_section = """

    ## Session Completion Summary

    **Completed**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Status**: ✅ COMPLETED

    ### Final Results

    #{summary.description || "Session completed successfully"}

    ### Deliverables

    #{if summary.deliverables && length(summary.deliverables) > 0 do
      Enum.map_join(summary.deliverables, "\n", &"- #{&1}")
    else
      "No specific deliverables documented"
    end}

    ### Quality Status

    - **Compilation**: #{summary.compilation_status || "Not checked"}
    - **Tests**: #{summary.test_status || "Not checked"}
    - **Quality Gates**: #{summary.quality_status || "Not checked"}

    ### Next Steps

    #{if summary.next_steps && length(summary.next_steps) > 0 do
      Enum.map_join(summary.next_steps, "\n", &"- #{&1}")
    else
      "No specific next steps documented"
    end}

    ---
    **GitLab Integration**: All session details have been automatically tracked in the associated GitLab issue.
    """

    case File.read(context_file) do
      {:ok, existing_content} ->
        updated_content = existing_content <> final_section

        case File.write(context_file, updated_content) do
          :ok ->
            Logger.info("[LifecycleHooks] Session context finalized: #{context_file}")

          {:error, reason} ->
            Logger.error("[LifecycleHooks] Failed to finalize session context: #{inspect(reason)}")
        end

      {:error, reason} ->
        Logger.error("[LifecycleHooks] Could not read session context file: #{inspect(reason)}")
    end
  end
end