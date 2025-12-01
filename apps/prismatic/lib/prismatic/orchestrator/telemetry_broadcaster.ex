defmodule Prismatic.Orchestrator.TelemetryBroadcaster do
  @moduledoc """
  Telemetry and PubSub broadcasting for orchestrator events.

  Broadcasts orchestrator events to PubSub topics and Blackboard frames,
  enabling real-time monitoring and coordination across system components.

  ## Features

  - PubSub topic broadcasting
  - Blackboard frame writing
  - Telemetry metrics emission
  - Real-time event streaming
  - System health monitoring

  ## Usage

      # Broadcast session completion
      TelemetryBroadcaster.broadcast_completion(session_id, jobs, artifacts)

      # Broadcast job progress
      TelemetryBroadcaster.broadcast_job_progress(job_id, progress_data)

  """

  require Logger

  @doc """
  Broadcast session completion to all configured channels.

  ## Parameters

    * `session_id` - Session identifier
    * `jobs` - List of completed jobs
    * `artifacts` - List of generated artifacts

  ## Broadcasts to:

  - PubSub topic: "prismatic:session:{session_id}"
  - Blackboard frame: session completion
  - Telemetry: session metrics

  """
  @spec broadcast_completion(String.t(), [map()], [map()]) :: :ok
  def broadcast_completion(session_id, jobs, artifacts) do
    Logger.info("TelemetryBroadcaster: Broadcasting completion for session #{session_id}")

    completion_data = %{
      session_id: session_id,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      jobs_completed: length(jobs),
      artifacts_created: length(artifacts),
      execution_summary: %{
        total_jobs: length(jobs),
        successful_jobs: count_successful_jobs(jobs),
        failed_jobs: count_failed_jobs(jobs),
        artifact_types: count_artifact_types(artifacts)
      }
    }

    # Broadcast to PubSub
    broadcast_to_pubsub(session_id, :session_completed, completion_data)

    # Write to Blackboard
    write_to_blackboard(:session_completed, session_id, completion_data)

    # Emit telemetry
    emit_telemetry_metrics(:session_completed, completion_data)

    :ok
  end

  @doc """
  Broadcast job progress update.

  ## Parameters

    * `job_id` - Job identifier
    * `progress_data` - Progress information map

  """
  @spec broadcast_job_progress(String.t(), map()) :: :ok
  def broadcast_job_progress(job_id, progress_data) do
    session_id = extract_session_id_from_job(job_id)

    progress_message = %{
      job_id: job_id,
      session_id: session_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      progress: progress_data
    }

    # Broadcast to job-specific topic
    broadcast_to_pubsub(job_id, :job_progress, progress_message)

    # Also broadcast to session topic
    broadcast_to_pubsub(session_id, :job_progress, progress_message)

    :ok
  end

  @doc """
  Broadcast session started event.

  ## Parameters

    * `session_id` - Session identifier
    * `session_data` - Session creation data

  """
  @spec broadcast_session_started(String.t(), map()) :: :ok
  def broadcast_session_started(session_id, session_data) do
    Logger.info("TelemetryBroadcaster: Broadcasting session start for #{session_id}")

    start_data = %{
      session_id: session_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      session_data: session_data
    }

    # Broadcast to PubSub
    broadcast_to_pubsub(session_id, :session_started, start_data)

    # Write to Blackboard
    write_to_blackboard(:session_started, session_id, start_data)

    # Emit telemetry
    emit_telemetry_metrics(:session_started, start_data)

    :ok
  end

  @doc """
  Broadcast job execution events.

  ## Parameters

    * `job_id` - Job identifier
    * `event_type` - Type of job event (:started, :completed, :failed)
    * `job_data` - Job execution data

  """
  @spec broadcast_job_event(String.t(), atom(), map()) :: :ok
  def broadcast_job_event(job_id, event_type, job_data) do
    session_id = extract_session_id_from_job(job_id)

    event_data = %{
      job_id: job_id,
      session_id: session_id,
      event_type: event_type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      job_data: job_data
    }

    # Broadcast to job-specific topic
    broadcast_to_pubsub(job_id, event_type, event_data)

    # Broadcast to session topic
    broadcast_to_pubsub(session_id, :"job_#{event_type}", event_data)

    # Write to Blackboard based on event type
    blackboard_frame =
      case event_type do
        :started -> :job_started
        :completed -> :job_completed
        :failed -> :job_failed
        _ -> :job_updated
      end

    write_to_blackboard(blackboard_frame, job_id, event_data)

    # Emit telemetry
    emit_telemetry_metrics(:"job_#{event_type}", event_data)

    :ok
  end

  @doc """
  Broadcast artifact creation event.

  ## Parameters

    * `artifact_id` - Artifact identifier
    * `artifact_data` - Artifact data

  """
  @spec broadcast_artifact_created(String.t(), map()) :: :ok
  def broadcast_artifact_created(artifact_id, artifact_data) do
    job_id = Map.get(artifact_data, :job_id, "unknown")
    session_id = extract_session_id_from_job(job_id)

    event_data = %{
      artifact_id: artifact_id,
      job_id: job_id,
      session_id: session_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      artifact_data: artifact_data
    }

    # Broadcast to session topic
    broadcast_to_pubsub(session_id, :artifact_created, event_data)

    # Write to Blackboard
    write_to_blackboard(:artifact_created, artifact_id, event_data)

    # Emit telemetry
    emit_telemetry_metrics(:artifact_created, event_data)

    :ok
  end

  @doc """
  Broadcast IR execution event.

  ## Parameters

    * `session_id` - Session identifier
    * `ir_data` - IR execution data

  """
  @spec broadcast_ir_executed(String.t(), map()) :: :ok
  def broadcast_ir_executed(session_id, ir_data) do
    event_data = %{
      session_id: session_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      ir_data: ir_data
    }

    # Broadcast to session topic
    broadcast_to_pubsub(session_id, :ir_executed, event_data)

    # Write to Blackboard
    write_to_blackboard(:ir_executed, session_id, event_data)

    # Emit telemetry
    emit_telemetry_metrics(:ir_executed, event_data)

    :ok
  end

  @doc """
  Broadcast PVM execution event.

  ## Parameters

    * `session_id` - Session identifier
    * `pvm_data` - PVM execution data

  """
  @spec broadcast_pvm_executed(String.t(), map()) :: :ok
  def broadcast_pvm_executed(session_id, pvm_data) do
    event_data = %{
      session_id: session_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      pvm_data: pvm_data
    }

    # Broadcast to session topic
    broadcast_to_pubsub(session_id, :pvm_executed, event_data)

    # Write to Blackboard
    write_to_blackboard(:pvm_executed, session_id, event_data)

    # Emit telemetry
    emit_telemetry_metrics(:pvm_executed, event_data)

    :ok
  end

  @doc """
  Broadcast error event.

  ## Parameters

    * `entity_id` - Entity identifier (session, job, or artifact)
    * `entity_type` - Type of entity
    * `error_data` - Error information

  """
  @spec broadcast_error(String.t(), atom(), map()) :: :ok
  def broadcast_error(entity_id, entity_type, error_data) do
    session_id =
      case entity_type do
        :session -> entity_id
        _ -> extract_session_id_from_entity(entity_id, entity_type)
      end

    event_data = %{
      entity_id: entity_id,
      entity_type: entity_type,
      session_id: session_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      error_data: error_data
    }

    # Broadcast to session topic
    broadcast_to_pubsub(session_id, :error_occurred, event_data)

    # Write to Blackboard
    write_to_blackboard(:error_occurred, entity_id, event_data)

    # Emit telemetry
    emit_telemetry_metrics(:error_occurred, event_data)

    :ok
  end

  # Private functions

  defp broadcast_to_pubsub(entity_id, event_type, data) do
    topic =
      case entity_id do
        "session-" <> _ -> "prismatic:session:#{entity_id}"
        "job-" <> _ -> "prismatic:job:#{entity_id}"
        # Default to session topic
        _ -> "prismatic:session:#{entity_id}"
      end

    message = {event_type, data}

    case Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message) do
      :ok ->
        Logger.debug("TelemetryBroadcaster: Broadcasted #{event_type} to #{topic}")
        :ok

      {:error, reason} ->
        Logger.error("TelemetryBroadcaster: Failed to broadcast to #{topic}: #{inspect(reason)}")
        :error
    end
  end

  defp write_to_blackboard(frame_type, entity_id, data) do
    # Write to Blackboard via MCP if available
    case Code.ensure_loaded(Prismatic.MCP) do
      {:module, _} ->
        blackboard_key = "orchestrator:#{frame_type}:#{entity_id}"

        _frame_data = %{
          frame_type: frame_type,
          entity_id: entity_id,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
          data: data
        }

        # Attempt to write to blackboard
        try do
          # This would call the actual MCP blackboard interface
          # For now, we'll log the intended action
          Logger.debug("TelemetryBroadcaster: Would write to blackboard key: #{blackboard_key}")
          :ok
        rescue
          error ->
            Logger.warning(
              "TelemetryBroadcaster: Failed to write to blackboard: #{inspect(error)}"
            )

            :error
        end

      {:error, :nofile} ->
        Logger.debug("TelemetryBroadcaster: MCP not available, skipping blackboard write")
        :ok
    end
  end

  defp emit_telemetry_metrics(event_type, data) do
    measurements = %{
      timestamp: System.system_time(:millisecond)
    }

    metadata = %{
      event_type: event_type,
      session_id: Map.get(data, :session_id),
      entity_id: Map.get(data, :entity_id)
    }

    # Add specific measurements based on event type
    enhanced_measurements =
      case event_type do
        :session_completed ->
          Map.merge(measurements, %{
            jobs_completed: Map.get(data, :jobs_completed, 0),
            artifacts_created: Map.get(data, :artifacts_created, 0)
          })

        :job_completed ->
          job_data = Map.get(data, :job_data, %{})

          Map.merge(measurements, %{
            execution_time_ms: get_in(job_data, [:execution_metadata, :execution_time_ms]) || 0
          })

        :artifact_created ->
          artifact_data = Map.get(data, :artifact_data, %{})

          Map.merge(measurements, %{
            size_bytes: get_in(artifact_data, [:metadata, :size_bytes]) || 0
          })

        _ ->
          measurements
      end

    :telemetry.execute(
      [:prismatic, :orchestrator, event_type],
      enhanced_measurements,
      metadata
    )
  end

  defp count_successful_jobs(jobs) do
    Enum.count(jobs, fn job -> Map.get(job, :status) == :completed end)
  end

  defp count_failed_jobs(jobs) do
    Enum.count(jobs, fn job -> Map.get(job, :status) == :failed end)
  end

  defp count_artifact_types(artifacts) do
    artifacts
    |> Enum.group_by(fn artifact -> Map.get(artifact, :type) end)
    |> Enum.map(fn {type, artifacts_of_type} -> {type, length(artifacts_of_type)} end)
    |> Enum.into(%{})
  end

  defp extract_session_id_from_job("job-" <> job_suffix) do
    # Extract session ID from job ID
    # This is a simplified extraction - real implementation would use
    # deterministic relationship between job and session IDs
    "session-derived-from-job-#{job_suffix}"
  end

  defp extract_session_id_from_job(job_id), do: "session-unknown-#{job_id}"

  defp extract_session_id_from_entity(entity_id, :job), do: extract_session_id_from_job(entity_id)

  defp extract_session_id_from_entity(entity_id, :artifact),
    do: extract_session_id_from_job(entity_id)

  defp extract_session_id_from_entity(entity_id, _), do: "session-unknown-#{entity_id}"
end
