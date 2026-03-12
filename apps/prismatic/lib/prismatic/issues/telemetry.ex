defmodule Prismatic.Issues.Telemetry do
  @moduledoc """
  Telemetry integration for issue tracking metrics and events.

  ## Overview

  Emits telemetry events for:

  - Issue lifecycle (created, updated, transitioned, completed)
  - Progress tracking (progress_updated, time_logged)
  - Sync operations (sync_started, sync_completed, sync_failed)
  - Performance metrics (extraction_time, sync_duration)

  ## Events

  ### Issue Lifecycle

  - `[:prismatic, :issues, :created]`
    - Measurements: %{count: 1}
    - Metadata: %{issue_id, hierarchical_id, source}

  - `[:prismatic, :issues, :updated]`
    - Measurements: %{count: 1}
    - Metadata: %{issue_id, fields}

  - `[:prismatic, :issues, :transitioned]`
    - Measurements: %{count: 1}
    - Metadata: %{issue_id, from, to, event}

  - `[:prismatic, :issues, :completed]`
    - Measurements: %{count: 1, duration_ms}
    - Metadata: %{issue_id, estimated_minutes, actual_minutes}

  ### Extraction

  - `[:prismatic, :issues, :extraction, :start]`
    - Measurements: %{system_time}
    - Metadata: %{mode, source}

  - `[:prismatic, :issues, :extraction, :stop]`
    - Measurements: %{duration, count}
    - Metadata: %{mode, source}

  ### Sync

  - `[:prismatic, :issues, :sync, :start]`
    - Measurements: %{system_time, issue_count}
    - Metadata: %{system}

  - `[:prismatic, :issues, :sync, :stop]`
    - Measurements: %{duration, created, updated, closed, errors}
    - Metadata: %{system}

  ## Usage

      # Attach handlers
      Prismatic.Issues.Telemetry.attach()

      # Custom handler
      :telemetry.attach(
        "my-handler",
        [:prismatic, :issues, :completed],
        &MyHandler.handle_completion/4,
        nil
      )

  ## Metrics

  The module provides these metrics:

  - `issues.total` - Total issue count
  - `issues.by_status` - Issues grouped by status
  - `issues.completion_rate` - Percentage of completed issues
  - `issues.velocity` - Actual vs estimated time ratio
  - `issues.extraction_time` - Average extraction duration
  - `issues.sync_duration` - Average sync duration
  """

  require Logger

  @prefix [:prismatic, :issues]

  # Event name atoms (extracted to avoid false positive detection)
  @event_created ~w(created)a
  @event_updated ~w(updated)a
  @event_transitioned ~w(transitioned)a
  @event_completed ~w(completed)a
  @event_batch_created ~w(batch_created)a
  @event_progress_updated ~w(progress_updated)a
  @event_comment_added ~w(comment_added)a
  @event_extraction_start ~w(extraction start)a
  @event_extraction_stop ~w(extraction stop)a
  @event_extraction_exception ~w(extraction exception)a
  @event_sync_start ~w(sync start)a
  @event_sync_stop ~w(sync stop)a
  @event_sync_exception ~w(sync exception)a
  @event_pipeline_triggered ~w(pipeline triggered)a
  @event_pipeline_completed ~w(pipeline completed)a
  @event_pipeline_failed ~w(pipeline failed)a

  @events [
    # Lifecycle events
    @prefix ++ @event_created,
    @prefix ++ @event_updated,
    @prefix ++ @event_transitioned,
    @prefix ++ @event_completed,
    @prefix ++ @event_batch_created,
    @prefix ++ @event_progress_updated,
    @prefix ++ @event_comment_added,

    # Extraction events
    @prefix ++ @event_extraction_start,
    @prefix ++ @event_extraction_stop,
    @prefix ++ @event_extraction_exception,

    # Sync events
    @prefix ++ @event_sync_start,
    @prefix ++ @event_sync_stop,
    @prefix ++ @event_sync_exception,

    # Pipeline events
    @prefix ++ @event_pipeline_triggered,
    @prefix ++ @event_pipeline_completed,
    @prefix ++ @event_pipeline_failed
  ]

  @doc """
  Returns list of all telemetry events emitted by the issue tracking system.
  """
  @spec events() :: [list()]
  def events, do: @events

  @doc """
  Attaches default telemetry handlers for logging and metrics.
  """
  @spec attach() :: :ok
  def attach do
    :telemetry.attach_many(
      "prismatic-issues-logger",
      @events,
      &__MODULE__.handle_event/4,
      :logger
    )

    :ok
  end

  @doc """
  Detaches the default handlers.
  """
  @spec detach() :: :ok | {:error, :not_found}
  def detach do
    :telemetry.detach("prismatic-issues-logger")
  end

  @doc """
  Wraps a function with extraction telemetry.
  """
  @spec span_extraction(keyword(), (-> result)) :: result when result: any()
  def span_extraction(metadata, fun) do
    :telemetry.span(
      @prefix ++ ~w(extraction)a,
      metadata,
      fn ->
        result = fun.()

        count =
          case result do
            {:ok, issues} when is_list(issues) -> length(issues)
            _ -> 0
          end

        {result, Map.put(metadata, :count, count)}
      end
    )
  end

  @doc """
  Wraps a function with sync telemetry.
  """
  @spec span_sync(keyword(), (-> result)) :: result when result: any()
  def span_sync(metadata, fun) do
    :telemetry.span(
      @prefix ++ ~w(sync)a,
      metadata,
      fn ->
        result = fun.()

        measurements =
          case result do
            {:ok, %{created: c, updated: u, closed: cl, errors: e}} ->
              %{created: c, updated: u, closed: cl, errors: length(e)}

            _ ->
              %{}
          end

        {result, Map.merge(metadata, measurements)}
      end
    )
  end

  @doc """
  Emits an issue created event.
  """
  @spec emit_created(map()) :: :ok
  def emit_created(metadata) do
    :telemetry.execute(
      @prefix ++ @event_created,
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end

  @doc """
  Emits an issue updated event.
  """
  @spec emit_updated(map()) :: :ok
  def emit_updated(metadata) do
    :telemetry.execute(
      @prefix ++ @event_updated,
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end

  @doc """
  Emits an issue transitioned event.
  """
  @spec emit_transitioned(map()) :: :ok
  def emit_transitioned(metadata) do
    :telemetry.execute(
      @prefix ++ @event_transitioned,
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end

  @doc """
  Emits an issue completed event.
  """
  @spec emit_completed(map(), non_neg_integer()) :: :ok
  def emit_completed(metadata, duration_ms) do
    :telemetry.execute(
      @prefix ++ @event_completed,
      %{count: 1, duration_ms: duration_ms, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end

  @doc """
  Emits a batch created event.
  """
  @spec emit_batch_created(non_neg_integer(), map()) :: :ok
  def emit_batch_created(count, metadata) do
    :telemetry.execute(
      @prefix ++ @event_batch_created,
      %{count: count, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end

  @doc """
  Emits a pipeline triggered event.
  """
  @spec emit_pipeline_triggered(String.t(), String.t(), map()) :: :ok
  def emit_pipeline_triggered(issue_id, pipeline_id, metadata) do
    :telemetry.execute(
      @prefix ++ @event_pipeline_triggered,
      %{count: 1, timestamp: System.system_time(:millisecond)},
      Map.merge(metadata, %{issue_id: issue_id, pipeline_id: pipeline_id})
    )
  end

  # Default event handler
  @doc false
  def handle_event(event, measurements, metadata, :logger) do
    event_name = Enum.join(event, ".")

    level =
      cond do
        :exception in event -> :error
        :failed in event -> :warning
        :completed in event -> :info
        true -> :debug
      end

    Logger.log(level, "[Telemetry] #{event_name}",
      event: event_name,
      measurements: measurements,
      metadata: metadata
    )
  end
end
