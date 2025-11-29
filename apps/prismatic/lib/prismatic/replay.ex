defmodule Prismatic.Replay do
  @moduledoc """
  Unified replay engine for deterministic event log reconstruction.

  Provides 100% deterministic replay from the event log (Mnesia/PostgreSQL)
  without requiring runtime dependencies. Reconstructs complete execution
  timeline with 3-state granularity per step: `started | step | result`.

  ## Features

  - **Deterministic Replay**: Reconstruct exact execution timeline from event log
  - **Zero Runtime Dependencies**: Pure data transformation from audit records
  - **3-State Timeline**: Track started → step → result for each execution
  - **JSON Export**: Serialize timelines for analysis and debugging
  - **Performance**: Sub-60s replay for large execution histories

  ## Timeline Structure

  Each replay produces a `Timeline` struct containing:

  - `run_id`: Unique identifier for the queue run
  - `queue_item_uuid`: Parent queue item identifier
  - `started_at`: Execution start timestamp
  - `completed_at`: Execution completion timestamp (nil if running)
  - `status`: Current status (`:running | :completed | :failed`)
  - `steps`: List of execution steps with 3-state granularity
  - `metrics`: Aggregated performance metrics
  - `metadata`: Additional context and tags

  ## Examples

      # Replay by queue run ID
      {:ok, timeline} = Replay.from_log(run_id: "run-abc123")

      # Replay by queue item UUID (includes all retry attempts)
      {:ok, timelines} = Replay.from_log(queue_item_uuid: "550e8400-...")

      # Export to JSON
      {:ok, json} = Replay.to_json(timeline)

      # Export multiple timelines
      {:ok, json} = Replay.to_json(timelines)
  """

  import Ecto.Query, warn: false
  require Logger

  alias Prismatic.Repo
  alias Prismatic.Prompts.{QueueItem, QueueRun}

  @type step_state :: :started | :step | :result
  @type timeline_status :: :running | :completed | :failed

  @typedoc """
  Individual execution step with 3-state granularity.

  ## Fields

  - `state`: Step state (`:started | :step | :result`)
  - `timestamp`: Step timestamp (ISO8601)
  - `data`: Step-specific data (map)
  - `duration_ms`: Duration since previous step (nil for first step)
  """
  @type step :: %{
          state: step_state(),
          timestamp: DateTime.t(),
          data: map(),
          duration_ms: non_neg_integer() | nil
        }

  @typedoc """
  Complete execution timeline reconstructed from event log.

  ## Fields

  - `run_id`: QueueRun UUID
  - `queue_item_uuid`: Parent QueueItem UUID
  - `started_at`: Execution start timestamp
  - `completed_at`: Execution completion timestamp (nil if running)
  - `status`: Timeline status (`:running | :completed | :failed`)
  - `steps`: List of execution steps
  - `metrics`: Aggregated metrics (map)
  - `metadata`: Additional context (source, client, priority)
  """
  @type timeline :: %{
          run_id: String.t(),
          queue_item_uuid: String.t(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          status: timeline_status(),
          steps: [step()],
          metrics: map(),
          metadata: map()
        }

  @doc """
  Replay execution timeline from event log.

  Reconstructs complete execution timeline from audit records (QueueRun + QueueItem).
  Supports querying by run ID or queue item UUID.

  ## Parameters

    - `opts` - Keyword list with query filters:
      - `:run_id` - Specific QueueRun ID (returns single timeline)
      - `:queue_item_uuid` - QueueItem UUID (returns all retry attempts)
      - `:limit` - Maximum number of timelines (default: 100)

  ## Returns

    - `{:ok, timeline}` - Single timeline (when querying by `run_id`)
    - `{:ok, [timeline]}` - List of timelines (when querying by `queue_item_uuid`)
    - `{:error, :not_found}` - No matching records found
    - `{:error, :invalid_query}` - Invalid query parameters

  ## Examples

      # Replay specific run
      iex> Replay.from_log(run_id: "run-abc123")
      {:ok, %{
        run_id: "run-abc123",
        status: :completed,
        steps: [
          %{state: :started, timestamp: ~U[2025-10-29 10:00:00Z], ...},
          %{state: :step, timestamp: ~U[2025-10-29 10:00:01Z], ...},
          %{state: :result, timestamp: ~U[2025-10-29 10:00:02Z], ...}
        ]
      }}

      # Replay all attempts for queue item
      iex> Replay.from_log(queue_item_uuid: "550e8400-...")
      {:ok, [timeline1, timeline2]}  # Multiple retry attempts

      # Invalid query
      iex> Replay.from_log([])
      {:error, :invalid_query}
  """
  @spec from_log(keyword()) ::
          {:ok, timeline()} | {:ok, [timeline()]} | {:error, :not_found | :invalid_query}
  @spec from_log(term()) :: term()
  def from_log(opts) when is_list(opts) do
    case extract_query_params(opts) do
      {:run_id, run_id} ->
        replay_by_run_id(run_id)

      {:queue_item_uuid, uuid} ->
        replay_by_queue_item_uuid(uuid, opts)

      :invalid ->
        {:error, :invalid_query}
    end
  end

  @doc """
  Export timeline(s) to JSON format.

  Serializes timeline data for analysis, debugging, or external consumption.
  Handles both single timelines and lists of timelines.

  ## Parameters

    - `timeline_or_timelines` - Single timeline map or list of timelines

  ## Returns

    - `{:ok, json_string}` - JSON-encoded timeline(s)
    - `{:error, reason}` - JSON encoding error

  ## Examples

      iex> {:ok, timeline} = Replay.from_log(run_id: "run-123")
      iex> Replay.to_json(timeline)
      {:ok, "{\\"run_id\\":\\"run-123\\",\\"status\\":\\"completed\\",...}"}

      iex> {:ok, timelines} = Replay.from_log(queue_item_uuid: "uuid-123")
      iex> Replay.to_json(timelines)
      {:ok, "[{\\"run_id\\":\\"run-1\\",...},{\\"run_id\\":\\"run-2\\",...}]"}
  """
  @spec to_json(timeline() | [timeline()]) :: {:ok, String.t()} | {:error, term()}
  def to_json(timeline_or_timelines) do
    case Jason.encode(timeline_or_timelines) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encode_error, reason}}
    end
  end

  @doc """
  Export timeline(s) to CSV format for spreadsheet analysis.

  Converts timeline data to comma-separated values for external analysis tools.
  Handles both single timelines and lists of timelines.

  ## Parameters

    - `timeline_or_timelines` - Single timeline map or list of timelines

  ## Returns

    - `{:ok, csv_string}` - CSV-formatted timeline data
    - `{:error, reason}` - CSV generation error

  ## Examples

      iex> {:ok, timeline} = Replay.from_log(run_id: "run-123")
      iex> Replay.to_csv(timeline)
      {:ok, "run_id,queue_item_uuid,started_at,completed_at,status,step_count,total_duration_ms\\nrun-123,..."}

      iex> {:ok, timelines} = Replay.from_log(queue_item_uuid: "uuid-123")
      iex> Replay.to_csv(timelines)
      {:ok, "run_id,queue_item_uuid,started_at,completed_at,status,step_count,total_duration_ms\\nrun-1,...\\nrun-2,..."}
  """
  @spec to_csv(timeline() | [timeline()]) :: {:ok, String.t()} | {:error, term()}
  def to_csv(timeline_or_timelines) do
    timelines = List.wrap(timeline_or_timelines)

    headers = [
      "run_id",
      "queue_item_uuid",
      "started_at",
      "completed_at",
      "status",
      "step_count",
      "total_duration_ms",
      "priority",
      "source",
      "client"
    ]

    rows = Enum.map(timelines, &timeline_to_csv_row/1)

    csv_content =
      [headers | rows]
      |> Enum.map(&Enum.join(&1, ","))
      |> Enum.join("\n")

    {:ok, csv_content}
  rescue
    error -> {:error, {:csv_generation_error, error}}
  end

  @doc """
  Generate heatmap data structure for timeline visualization.

  Creates Chart.js-compatible data structure for rendering interactive
  timeline heatmaps with step duration and status visualization.

  ## Parameters

    - `timeline_or_timelines` - Single timeline map or list of timelines

  ## Returns

    - `{:ok, heatmap_data}` - Chart.js-compatible heatmap structure
    - `{:error, reason}` - Heatmap generation error

  ## Examples

      iex> {:ok, timeline} = Replay.from_log(run_id: "run-123")
      iex> Replay.to_heatmap(timeline)
      {:ok, %{
        timeline_ids: ["run-123"],
        step_matrix: [[10, 25, 5]],
        duration_scale: {5, 25},
        color_gradient: ["#10B981", "#F59E0B", "#EF4444"]
      }}
  """
  @spec to_heatmap(timeline() | [timeline()]) :: {:ok, map()} | {:error, term()}
  def to_heatmap(timeline_or_timelines) do
    timelines = List.wrap(timeline_or_timelines)

    heatmap_data = %{
      timeline_ids: Enum.map(timelines, & &1.run_id),
      step_matrix: Enum.map(timelines, &timeline_to_step_matrix/1),
      duration_scale: calculate_duration_scale(timelines),
      # green → amber → red
      color_gradient: ["#10B981", "#F59E0B", "#EF4444"],
      status_colors: %{
        # green
        completed: "#10B981",
        # red
        failed: "#EF4444",
        # amber
        running: "#F59E0B"
      }
    }

    {:ok, heatmap_data}
  rescue
    error -> {:error, {:heatmap_generation_error, error}}
  end

  ## Private Functions

  @spec timeline_to_csv_row(timeline()) :: [String.t()]
  defp timeline_to_csv_row(timeline) do
    [
      timeline.run_id,
      timeline.queue_item_uuid,
      DateTime.to_iso8601(timeline.started_at),
      if(timeline.completed_at, do: DateTime.to_iso8601(timeline.completed_at), else: ""),
      to_string(timeline.status),
      to_string(length(timeline.steps)),
      to_string(Map.get(timeline.metrics, :duration_ms) || 0),
      to_string(Map.get(timeline.metadata, :priority) || ""),
      to_string(Map.get(timeline.metadata, :source) || ""),
      to_string(Map.get(timeline.metadata, :client) || "")
    ]
  end

  @spec timeline_to_step_matrix(timeline()) :: [non_neg_integer()]
  defp timeline_to_step_matrix(timeline) do
    timeline.steps
    |> Enum.map(fn step ->
      step.duration_ms || 0
    end)
  end

  @spec calculate_duration_scale([timeline()]) :: {non_neg_integer(), non_neg_integer()}
  defp calculate_duration_scale(timelines) do
    all_durations =
      timelines
      |> Enum.flat_map(fn timeline ->
        timeline.steps
        |> Enum.map(& &1.duration_ms)
        |> Enum.reject(&is_nil/1)
      end)

    case all_durations do
      [] ->
        {0, 0}

      durations ->
        min_duration = Enum.min(durations)
        max_duration = Enum.max(durations)
        {min_duration, max_duration}
    end
  end

  @spec extract_query_params(keyword()) ::
          {:run_id, String.t()} | {:queue_item_uuid, String.t()} | :invalid
  defp extract_query_params(opts) do
    cond do
      run_id = Keyword.get(opts, :run_id) ->
        {:run_id, run_id}

      queue_item_uuid = Keyword.get(opts, :queue_item_uuid) ->
        {:queue_item_uuid, queue_item_uuid}

      true ->
        :invalid
    end
  end

  @spec replay_by_run_id(String.t()) :: {:ok, timeline()} | {:error, :not_found}
  defp replay_by_run_id(run_id) do
    query =
      from(r in QueueRun,
        where: r.id == ^run_id,
        preload: []
      )

    case Repo.one(query) do
      nil ->
        {:error, :not_found}

      run ->
        # Fetch parent queue item for metadata
        item =
          Repo.one!(
            from(q in QueueItem,
              where: q.uuid == ^run.queue_item_uuid
            )
          )

        timeline = build_timeline(run, item)
        {:ok, timeline}
    end
  end

  @spec replay_by_queue_item_uuid(String.t(), keyword()) ::
          {:ok, [timeline()]} | {:error, :not_found}
  defp replay_by_queue_item_uuid(uuid, opts) do
    limit = Keyword.get(opts, :limit, 100)

    # Fetch all runs for this queue item (ordered by start time for chronological replay)
    runs_query =
      from(r in QueueRun,
        where: r.queue_item_uuid == ^uuid,
        order_by: [asc: r.started_at],
        limit: ^limit
      )

    runs = Repo.all(runs_query)

    case runs do
      [] ->
        {:error, :not_found}

      runs ->
        # Fetch parent queue item
        item =
          Repo.one!(
            from(q in QueueItem,
              where: q.uuid == ^uuid
            )
          )

        timelines = Enum.map(runs, &build_timeline(&1, item))
        {:ok, timelines}
    end
  end

  @spec build_timeline(QueueRun.t(), QueueItem.t()) :: timeline()
  defp build_timeline(run, item) do
    steps = reconstruct_steps(run, item)
    status = derive_status(run)
    metrics = extract_metrics(run)
    metadata = extract_metadata(item)

    %{
      run_id: run.id,
      queue_item_uuid: run.queue_item_uuid,
      started_at: run.started_at,
      completed_at: run.finished_at,
      status: status,
      steps: steps,
      metrics: metrics,
      metadata: metadata
    }
  end

  @spec reconstruct_steps(QueueRun.t(), QueueItem.t()) :: [step()]
  defp reconstruct_steps(run, item) do
    steps = []

    # Extract worker_id from metrics (stored during dequeue)
    # Fallback to locked_by for backward compatibility (will be nil after completion)
    worker_id = get_in(run.metrics, ["worker_id"]) || item.locked_by

    # Step 1: Started event
    steps = [
      build_step(:started, run.started_at, %{
        queue_item_uuid: run.queue_item_uuid,
        worker_id: worker_id,
        priority: item.priority,
        attempt: item.attempt
      })
      | steps
    ]

    # Step 2: Execution step (intermediate state - could be extended with MCP events)
    steps =
      if run.finished_at do
        execution_step = %{
          state: :step,
          timestamp: derive_execution_timestamp(run),
          data: %{
            payload: item.payload,
            client: item.client,
            source: item.source
          },
          duration_ms: nil
        }

        [execution_step | steps]
      else
        steps
      end

    # Step 3: Result event (if completed)
    steps =
      if run.finished_at do
        result_data =
          case run.status do
            "succeeded" ->
              Map.merge(
                %{
                  result: item.result,
                  status: :success
                },
                run.metrics || %{}
              )

            "failed" ->
              # Error is in run.log for this specific attempt (item.error gets overwritten on retries)
              error_data = if map_size(run.log || %{}) > 0, do: run.log, else: item.error

              %{
                error: error_data,
                status: :failed
              }

            _ ->
              %{status: :unknown}
          end

        [build_step(:result, run.finished_at, result_data) | steps]
      else
        steps
      end

    # Reverse to chronological order and calculate durations
    steps
    |> Enum.reverse()
    |> calculate_step_durations()
  end

  @spec build_step(step_state(), DateTime.t(), map()) :: step()
  defp build_step(state, timestamp, data) do
    %{
      state: state,
      timestamp: timestamp,
      data: data,
      duration_ms: nil
    }
  end

  @spec derive_execution_timestamp(QueueRun.t()) :: DateTime.t()
  defp derive_execution_timestamp(run) do
    # Estimate execution midpoint between start and finish
    if run.started_at && run.finished_at do
      diff_us = DateTime.diff(run.finished_at, run.started_at, :microsecond)
      DateTime.add(run.started_at, div(diff_us, 2), :microsecond)
    else
      run.started_at
    end
  end

  @spec calculate_step_durations([step()]) :: [step()]
  defp calculate_step_durations(steps) do
    steps
    |> Enum.with_index()
    |> Enum.map(fn {step, index} ->
      if index == 0 do
        step
      else
        prev_step = Enum.at(steps, index - 1)
        duration_ms = DateTime.diff(step.timestamp, prev_step.timestamp, :millisecond)
        %{step | duration_ms: duration_ms}
      end
    end)
  end

  @spec derive_status(QueueRun.t()) :: timeline_status()
  defp derive_status(%QueueRun{status: "running"}), do: :running
  defp derive_status(%QueueRun{status: "succeeded"}), do: :completed
  defp derive_status(%QueueRun{status: "failed"}), do: :failed
  defp derive_status(_), do: :running

  @spec extract_metrics(QueueRun.t()) :: map()
  defp extract_metrics(run) do
    base_metrics = %{
      duration_ms: QueueRun.duration_ms(run)
    }

    Map.merge(base_metrics, run.metrics || %{})
  end

  @spec extract_metadata(QueueItem.t()) :: map()
  defp extract_metadata(item) do
    %{
      source: item.source,
      client: item.client,
      priority: item.priority,
      attempt: item.attempt,
      enqueued_at: item.inserted_at
    }
  end
end
