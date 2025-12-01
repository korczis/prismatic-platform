defmodule Prismatic.Orchestration.Workflow.PubSubEvents do
  @moduledoc """
  Phoenix PubSub event broadcasting for workflow orchestration.

  Provides real-time event broadcasting for workflow execution, job status updates,
  agent coordination, and error notifications. Integrates with WorkflowMonitorLive
  for real-time UI updates.

  ## Event Topics

  - `workflow:updates` - Global workflow events (all workflows)
  - `workflow:{session_id}:status` - Workflow status changes
  - `workflow:{session_id}:progress` - Progress updates
  - `workflow:{session_id}:job_update` - Individual job status
  - `workflow:{session_id}:error` - Error notifications
  - `workflow:{session_id}:complete` - Completion notifications
  - `agent:status` - Agent availability changes

  ## Usage

      # Subscribe to workflow events in LiveView
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "workflow:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "agent:status")

      # Broadcast workflow status change
      PubSubEvents.broadcast_workflow_status(session_id, :running, %{
        progress_percent: 25,
        current_phase: :execution
      })

      # Broadcast job completion
      PubSubEvents.broadcast_job_update(session_id, job_id, :completed, %{
        duration_ms: 15_000,
        output: results
      })

  ## Event Message Formats

      # Workflow status update
      {:workflow_update, session_id, %{
        status: :running,
        progress_percent: 65,
        current_phase: :execution,
        estimated_completion: ~U[2025-11-23 16:30:00Z]
      }}

      # Job status update
      {:job_update, session_id, job_id, %{
        status: :completed,
        duration_ms: 12_000,
        output: %{...},
        agent_id: "osint-dns-specialist"
      }}

      # Agent status update
      {:agent_status_update, agent_id, %{
        status: :available,
        load: 0.3,
        last_seen: ~U[2025-11-23 15:45:00Z]
      }}

      # Error notification
      {:error_update, session_id, %{
        type: :job_failure,
        job_id: "job-123",
        error: "Rate limited by external API",
        recovery_action: :retry
      }}

  """

  require Logger

  @pubsub_server Prismatic.PubSub

  # Topic definitions
  @global_workflow_topic "workflow:updates"
  @global_agent_topic "agent:status"

  @doc """
  Broadcast workflow status update.

  Sends workflow status changes to both global and session-specific topics.
  """
  @spec broadcast_workflow_status(String.t(), atom(), map()) :: :ok
  def broadcast_workflow_status(session_id, status, metadata \\ %{}) do
    update_data =
      Map.merge(
        %{
          status: status,
          session_id: session_id,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        },
        metadata
      )

    # Global topic for workflow list updates
    Phoenix.PubSub.broadcast(
      @pubsub_server,
      @global_workflow_topic,
      {:workflow_update, session_id, update_data}
    )

    # Session-specific topic for detailed view
    Phoenix.PubSub.broadcast(
      @pubsub_server,
      workflow_status_topic(session_id),
      {:workflow_update, session_id, update_data}
    )

    Logger.debug("Broadcast workflow status", %{
      session_id: session_id,
      status: status,
      metadata: metadata
    })

    :ok
  end

  @doc """
  Broadcast workflow progress update.

  Updates completion percentage and current execution phase.
  """
  @spec broadcast_workflow_progress(String.t(), integer(), atom(), map()) :: :ok
  def broadcast_workflow_progress(session_id, progress_percent, current_phase, metadata \\ %{}) do
    progress_data =
      Map.merge(
        %{
          progress_percent: progress_percent,
          current_phase: current_phase,
          session_id: session_id,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        },
        metadata
      )

    # Update both global and session-specific topics
    Phoenix.PubSub.broadcast(
      @pubsub_server,
      @global_workflow_topic,
      {:workflow_update, session_id, progress_data}
    )

    Phoenix.PubSub.broadcast(
      @pubsub_server,
      workflow_progress_topic(session_id),
      {:workflow_progress, session_id, progress_data}
    )

    Logger.debug("Broadcast workflow progress", %{
      session_id: session_id,
      progress_percent: progress_percent,
      current_phase: current_phase
    })

    :ok
  end

  @doc """
  Broadcast individual job status update.

  Notifies about job state changes, completion, errors, and outputs.
  """
  @spec broadcast_job_update(String.t(), String.t(), atom(), map()) :: :ok
  def broadcast_job_update(session_id, job_id, status, metadata \\ %{}) do
    job_data =
      Map.merge(
        %{
          status: status,
          job_id: job_id,
          session_id: session_id,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        },
        metadata
      )

    Phoenix.PubSub.broadcast(
      @pubsub_server,
      workflow_job_topic(session_id),
      {:job_update, session_id, job_id, job_data}
    )

    # Also broadcast to global topic for list view updates
    if status in [:completed, :failed] do
      Phoenix.PubSub.broadcast(
        @pubsub_server,
        @global_workflow_topic,
        {:job_update, session_id, job_id, job_data}
      )
    end

    Logger.debug("Broadcast job update", %{
      session_id: session_id,
      job_id: job_id,
      status: status,
      agent_id: Map.get(metadata, :agent_id)
    })

    :ok
  end

  @doc """
  Broadcast workflow completion notification.

  Sent when workflow execution completes successfully or fails.
  """
  @spec broadcast_workflow_completion(String.t(), atom(), map()) :: :ok
  def broadcast_workflow_completion(session_id, final_status, metadata \\ %{}) do
    completion_data =
      Map.merge(
        %{
          status: final_status,
          session_id: session_id,
          completed_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        },
        metadata
      )

    Phoenix.PubSub.broadcast(
      @pubsub_server,
      @global_workflow_topic,
      {:workflow_update, session_id, completion_data}
    )

    Phoenix.PubSub.broadcast(
      @pubsub_server,
      workflow_complete_topic(session_id),
      {:workflow_complete, session_id, completion_data}
    )

    Logger.info("Broadcast workflow completion", %{
      session_id: session_id,
      final_status: final_status,
      duration_ms: Map.get(metadata, :duration_ms)
    })

    :ok
  end

  @doc """
  Broadcast error notification.

  Notifies about workflow errors, job failures, and recovery actions.
  """
  @spec broadcast_error(String.t(), atom(), String.t() | map(), map()) :: :ok
  def broadcast_error(session_id, error_type, error_details, metadata \\ %{}) do
    error_data =
      Map.merge(
        %{
          type: error_type,
          error: error_details,
          session_id: session_id,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        },
        metadata
      )

    Phoenix.PubSub.broadcast(
      @pubsub_server,
      workflow_error_topic(session_id),
      {:error_update, session_id, error_data}
    )

    # Broadcast critical errors to global topic
    if error_type in [:workflow_failure, :agent_crashed, :circuit_breaker_open] do
      Phoenix.PubSub.broadcast(
        @pubsub_server,
        @global_workflow_topic,
        {:error_update, session_id, error_data}
      )
    end

    Logger.warning("Broadcast workflow error", %{
      session_id: session_id,
      error_type: error_type,
      error: inspect(error_details),
      job_id: Map.get(metadata, :job_id)
    })

    :ok
  end

  @doc """
  Broadcast agent status change.

  Notifies about agent availability, load, and health status changes.
  """
  @spec broadcast_agent_status(String.t(), atom(), map()) :: :ok
  def broadcast_agent_status(agent_id, status, metadata \\ %{}) do
    status_data =
      Map.merge(
        %{
          status: status,
          agent_id: agent_id,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        },
        metadata
      )

    Phoenix.PubSub.broadcast(
      @pubsub_server,
      @global_agent_topic,
      {:agent_status_update, agent_id, status_data}
    )

    Logger.debug("Broadcast agent status", %{
      agent_id: agent_id,
      status: status,
      load: Map.get(metadata, :load)
    })

    :ok
  end

  @doc """
  Broadcast artifact creation.

  Notifies when workflow artifacts (reports, files) are created.
  """
  @spec broadcast_artifact_created(String.t(), String.t(), map()) :: :ok
  def broadcast_artifact_created(session_id, artifact_id, metadata \\ %{}) do
    artifact_data =
      Map.merge(
        %{
          artifact_id: artifact_id,
          session_id: session_id,
          created_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        },
        metadata
      )

    Phoenix.PubSub.broadcast(
      @pubsub_server,
      workflow_artifact_topic(session_id),
      {:artifact_created, session_id, artifact_id, artifact_data}
    )

    Logger.debug("Broadcast artifact created", %{
      session_id: session_id,
      artifact_id: artifact_id,
      name: Map.get(metadata, :name)
    })

    :ok
  end

  @doc """
  Subscribe to workflow events for a specific session.

  Convenience function for LiveViews to subscribe to all relevant topics.
  """
  @spec subscribe_to_workflow(String.t()) :: :ok
  def subscribe_to_workflow(session_id) do
    topics = [
      workflow_status_topic(session_id),
      workflow_progress_topic(session_id),
      workflow_job_topic(session_id),
      workflow_error_topic(session_id),
      workflow_complete_topic(session_id),
      workflow_artifact_topic(session_id)
    ]

    Enum.each(topics, fn topic ->
      Phoenix.PubSub.subscribe(@pubsub_server, topic)
    end)

    Logger.debug("Subscribed to workflow events", %{
      session_id: session_id,
      topics: length(topics)
    })

    :ok
  end

  @doc """
  Subscribe to global workflow and agent events.

  Used by workflow list views and monitoring dashboards.
  """
  @spec subscribe_to_global_events :: :ok
  def subscribe_to_global_events do
    Phoenix.PubSub.subscribe(@pubsub_server, @global_workflow_topic)
    Phoenix.PubSub.subscribe(@pubsub_server, @global_agent_topic)

    Logger.debug("Subscribed to global workflow and agent events")

    :ok
  end

  @doc """
  Unsubscribe from workflow events for a specific session.

  Cleanup function for LiveViews when they terminate.
  """
  @spec unsubscribe_from_workflow(String.t()) :: :ok
  def unsubscribe_from_workflow(session_id) do
    topics = [
      workflow_status_topic(session_id),
      workflow_progress_topic(session_id),
      workflow_job_topic(session_id),
      workflow_error_topic(session_id),
      workflow_complete_topic(session_id),
      workflow_artifact_topic(session_id)
    ]

    Enum.each(topics, fn topic ->
      Phoenix.PubSub.unsubscribe(@pubsub_server, topic)
    end)

    Logger.debug("Unsubscribed from workflow events", %{
      session_id: session_id
    })

    :ok
  end

  @doc """
  Get list of active subscribers for monitoring.

  Returns subscriber counts for debugging and monitoring.
  """
  @spec get_subscriber_counts :: map()
  def get_subscriber_counts do
    # Note: Phoenix.PubSub.subscribers/2 is private - using registry lookup instead
    %{
      global_workflows: count_subscribers(@global_workflow_topic),
      global_agents: count_subscribers(@global_agent_topic)
    }
  end

  defp count_subscribers(topic) do
    # Registry-based subscriber count (more reliable than using private API)
    Registry.count_match(Phoenix.PubSub, topic, :_)
  end

  @doc """
  Broadcast workflow metrics update.

  Used for performance monitoring and analytics.
  """
  @spec broadcast_workflow_metrics(map()) :: :ok
  def broadcast_workflow_metrics(metrics) do
    metrics_data =
      Map.merge(
        %{
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          type: :workflow_metrics
        },
        metrics
      )

    Phoenix.PubSub.broadcast(
      @pubsub_server,
      "workflow:metrics",
      {:workflow_metrics, metrics_data}
    )

    Logger.debug("Broadcast workflow metrics", %{
      total_workflows: Map.get(metrics, :total_workflows),
      active_workflows: Map.get(metrics, :active_workflows),
      avg_duration_ms: Map.get(metrics, :avg_duration_ms)
    })

    :ok
  end

  # Private helper functions for topic generation

  defp workflow_status_topic(session_id), do: "workflow:#{session_id}:status"
  defp workflow_progress_topic(session_id), do: "workflow:#{session_id}:progress"
  defp workflow_job_topic(session_id), do: "workflow:#{session_id}:job_update"
  defp workflow_error_topic(session_id), do: "workflow:#{session_id}:error"
  defp workflow_complete_topic(session_id), do: "workflow:#{session_id}:complete"
  defp workflow_artifact_topic(session_id), do: "workflow:#{session_id}:artifact"

  @doc """
  Integration helpers for existing workflow components.

  These functions should be called from Executor, AgentBridge, and ErrorHandler
  to emit real-time events.
  """

  @spec emit_workflow_started(String.t(), map()) :: :ok
  def emit_workflow_started(session_id, workflow_spec) do
    broadcast_workflow_status(session_id, :running, %{
      progress_percent: 0,
      current_phase: :initialization,
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      total_jobs: count_jobs(workflow_spec)
    })
  end

  @spec emit_workflow_phase_change(String.t(), atom(), integer()) :: :ok
  def emit_workflow_phase_change(session_id, new_phase, progress_percent) do
    broadcast_workflow_progress(session_id, progress_percent, new_phase, %{
      phase_changed_at:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })
  end

  @spec emit_job_started(String.t(), String.t(), String.t()) :: :ok
  def emit_job_started(session_id, job_id, agent_id) do
    broadcast_job_update(session_id, job_id, :running, %{
      agent_id: agent_id,
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })
  end

  @spec emit_job_completed(String.t(), String.t(), String.t(), map(), integer()) :: :ok
  def emit_job_completed(session_id, job_id, agent_id, output, duration_ms) do
    broadcast_job_update(session_id, job_id, :completed, %{
      agent_id: agent_id,
      output: output,
      duration_ms: duration_ms,
      completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })
  end

  @spec emit_job_failed(String.t(), String.t(), String.t(), term(), atom()) :: :ok
  def emit_job_failed(session_id, job_id, agent_id, error, recovery_action) do
    broadcast_job_update(session_id, job_id, :failed, %{
      agent_id: agent_id,
      error_message: format_error(error),
      recovery_action: recovery_action,
      failed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })

    broadcast_error(session_id, :job_failure, error, %{
      job_id: job_id,
      agent_id: agent_id,
      recovery_action: recovery_action
    })
  end

  @spec emit_workflow_completed(String.t(), atom(), map()) :: :ok
  def emit_workflow_completed(session_id, final_status, summary) do
    broadcast_workflow_completion(
      session_id,
      final_status,
      Map.merge(summary, %{
        final_status: final_status,
        completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })
    )

    broadcast_workflow_status(session_id, final_status, %{
      progress_percent: 100,
      current_phase: :completed
    })
  end

  @spec emit_agent_status_change(String.t(), atom(), map()) :: :ok
  def emit_agent_status_change(agent_id, new_status, metadata \\ %{}) do
    broadcast_agent_status(agent_id, new_status, metadata)
  end

  @spec emit_circuit_breaker_opened(String.t(), String.t()) :: :ok
  def emit_circuit_breaker_opened(session_id, agent_id) do
    broadcast_error(session_id, :circuit_breaker_open, "Circuit breaker opened", %{
      agent_id: agent_id
    })

    emit_agent_status_change(agent_id, :circuit_open, %{
      circuit_opened_at:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })
  end

  # Private helper functions

  defp count_jobs(%{jobs: jobs}) when is_list(jobs), do: length(jobs)
  defp count_jobs(%{execution_plan: %{jobs: jobs}}) when is_list(jobs), do: length(jobs)
  defp count_jobs(_), do: 0

  defp format_error(error) when is_binary(error), do: error
  defp format_error({:error, message}) when is_binary(message), do: message
  defp format_error({:error, atom}) when is_atom(atom), do: Atom.to_string(atom)
  defp format_error(error), do: inspect(error)
end
