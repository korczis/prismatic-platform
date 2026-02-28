defmodule Prismatic.Coherence.Orchestrator do
  @moduledoc """
  Orchestrates the coherence detection → repair ticket generation → queue routing pipeline.

  This is the main entry point for G1: Coherence → Repair Tickets system (RC1 Siege Phase 2).

  ## Architecture

  ```
  [BlackboardFrames] → [Detector] → [Violations] → [RepairTicketGenerator] → [Redix Queue]
                           ↓              ↓                      ↓                  ↓
                      [Telemetry]   [Telemetry]           [Telemetry]         [Telemetry]
  ```

  ## Workflow

  1. **Detection**: Analyze frames for coherence violations
  2. **Generation**: Create repair tickets (IRPackets) from violations
  3. **Routing**: Enqueue tickets to Redis for processing
  4. **Monitoring**: Emit telemetry events throughout pipeline

  ## Examples

      iex> frames = [
      ...>   Frame.new(:user_input, :raw, %{temperature: 100}),
      ...>   Frame.new(:analysis, :features, %{temperature: -50})
      ...> ]
      iex> {:ok, result} = Orchestrator.analyze_and_repair(frames)
      iex> result.violations_detected > 0
      true
      iex> result.tickets_generated > 0
      true

  ## Telemetry Events

  All events from Detector and RepairTicketGenerator, plus:
  - `[:prismatic, :coherence, :orchestration, :started]` - Orchestration started
  - `[:prismatic, :coherence, :orchestration, :completed]` - Orchestration completed
  - `[:prismatic, :coherence, :orchestration, :failed]` - Orchestration failed
  """

  alias Prismatic.Blackboard.Frame
  alias Prismatic.Coherence.Detector
  alias Prismatic.Coherence.RepairTicketGenerator

  require Logger

  @type orchestration_result :: %{
          violations_detected: non_neg_integer(),
          tickets_generated: non_neg_integer(),
          tickets_enqueued: non_neg_integer(),
          duration_ms: non_neg_integer(),
          success: boolean()
        }

  @doc """
  Analyzes frames for coherence violations and generates repair tickets.

  This is the main entry point for the coherence detection system.

  ## Parameters

  - `frames` - List of BlackboardFrame structs to analyze
  - `opts` - Optional configuration

  ## Returns

  - `{:ok, result}` - Orchestration result with metrics
  - `{:error, reason}` - Orchestration failed

  ## Options

  - `:detector_opts` - Options passed to Detector.detect/2
  - `:generator_opts` - Options passed to RepairTicketGenerator.generate_batch/2
  - `:queue_name` - Redis queue name for tickets (default: "coherence:repair_tickets")
  - `:emit_telemetry` - Whether to emit telemetry (default: true)

  ## Examples

      iex> {:ok, result} = Orchestrator.analyze_and_repair(frames)
      iex> result.success
      true

      iex> {:ok, result} = Orchestrator.analyze_and_repair(frames,
      ...>   detector_opts: [algorithms: [:contradictions]],
      ...>   queue_name: "custom:queue"
      ...> )
      iex> is_integer(result.violations_detected)
      true
  """
  @spec analyze_and_repair([Frame.t()], keyword()) ::
          {:ok, orchestration_result()} | {:error, term()}
  @spec analyze_and_repair(term(), term()) :: term()
  def analyze_and_repair(frames, opts \\ []) when is_list(frames) do
    emit_telemetry? = Keyword.get(opts, :emit_telemetry, true)
    detector_opts = Keyword.get(opts, :detector_opts, [])
    generator_opts = Keyword.get(opts, :generator_opts, [])
    queue_name = Keyword.get(opts, :queue_name, "coherence:repair_tickets")

    if emit_telemetry? do
      emit_orchestration_started(frames)
    end

    start_time = System.monotonic_time()

    result =
      with {:ok, violations} <- Detector.detect(frames, detector_opts),
           {:ok, tickets} <- RepairTicketGenerator.generate_batch(violations, generator_opts),
           :ok <-
             RepairTicketGenerator.enqueue_batch(
               tickets,
               Keyword.put(generator_opts, :queue_name, queue_name)
             ) do
        duration_ms =
          System.convert_time_unit(
            System.monotonic_time() - start_time,
            :native,
            :millisecond
          )

        tickets_count = Enum.count(tickets)

        result = %{
          violations_detected: Enum.count(violations),
          tickets_generated: tickets_count,
          tickets_enqueued: tickets_count,
          duration_ms: duration_ms,
          success: true
        }

        if emit_telemetry? do
          emit_orchestration_completed(result)
        end

        {:ok, result}
      else
        {:error, reason} = error ->
          duration_ms =
            System.convert_time_unit(
              System.monotonic_time() - start_time,
              :native,
              :millisecond
            )

          if emit_telemetry? do
            emit_orchestration_failed(reason, duration_ms)
          end

          Logger.error("Coherence orchestration failed: #{inspect(reason)}")
          error
      end

    result
  end

  @doc """
  Analyzes frames and returns violations without generating tickets.

  Useful for dry-run analysis or when tickets will be generated separately.

  ## Parameters

  - `frames` - List of BlackboardFrame structs
  - `opts` - Optional configuration (passed to Detector.detect/2)

  ## Returns

  - `{:ok, violations}` - List of detected violations
  - `{:error, reason}` - Detection failed

  ## Examples

      iex> {:ok, violations} = Orchestrator.detect_violations(frames)
      iex> is_list(violations)
      true
  """
  @spec detect_violations([Frame.t()], keyword()) ::
          {:ok, [Detector.violation()]} | {:error, term()}
  @spec detect_violations(term(), term()) :: term()
  def detect_violations(frames, opts \\ []) when is_list(frames) do
    Detector.detect(frames, opts)
  end

  @doc """
  Generates and enqueues repair tickets from existing violations.

  Useful when violations were detected separately or loaded from storage.

  ## Parameters

  - `violations` - List of violation maps
  - `opts` - Optional configuration

  ## Returns

  - `{:ok, ticket_count}` - Number of tickets generated and enqueued
  - `{:error, reason}` - Operation failed

  ## Examples

      iex> {:ok, count} = Orchestrator.generate_tickets(violations)
      iex> is_integer(count)
      true
  """
  @spec generate_tickets([Detector.violation()], keyword()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  @spec generate_tickets(term(), term()) :: term()
  def generate_tickets(violations, opts \\ []) when is_list(violations) do
    RepairTicketGenerator.process_violations(violations, opts)
  end

  @doc """
  Retrieves pending repair tickets from Redis queue.

  ## Parameters

  - `opts` - Optional configuration

  ## Returns

  - `{:ok, tickets}` - List of pending repair tickets
  - `{:error, reason}` - Retrieval failed

  ## Options

  - `:queue_name` - Redis queue name (default: "coherence:repair_tickets")
  - `:limit` - Maximum number of tickets to retrieve (default: 100)

  ## Examples

      iex> {:ok, tickets} = Orchestrator.get_pending_tickets()
      iex> is_list(tickets)
      true

      iex> {:ok, tickets} = Orchestrator.get_pending_tickets(limit: 10)
      iex> length(tickets) <= 10
      true
  """
  @spec get_pending_tickets(keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_pending_tickets(opts \\ []) do
    queue_name = Keyword.get(opts, :queue_name, "coherence:repair_tickets")
    limit = Keyword.get(opts, :limit, 100)

    # Use LRANGE to get tickets without removing them
    case Prismatic.Cache.Redis.command(["LRANGE", queue_name, "0", to_string(limit - 1)]) do
      {:ok, json_tickets} when is_list(json_tickets) ->
        tickets =
          json_tickets
          |> Enum.map(&Jason.decode!/1)

        {:ok, tickets}

      {:ok, nil} ->
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("Failed to get pending tickets: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Pops the next repair ticket from the queue.

  ## Parameters

  - `opts` - Optional configuration

  ## Returns

  - `{:ok, ticket}` - Next ticket from queue
  - `{:ok, nil}` - Queue is empty
  - `{:error, reason}` - Retrieval failed

  ## Options

  - `:queue_name` - Redis queue name (default: "coherence:repair_tickets")

  ## Examples

      iex> {:ok, ticket} = Orchestrator.pop_ticket()
      iex> is_map(ticket) or is_nil(ticket)
      true
  """
  @spec pop_ticket(keyword()) :: {:ok, map() | nil} | {:error, term()}
  def pop_ticket(opts \\ []) do
    queue_name = Keyword.get(opts, :queue_name, "coherence:repair_tickets")

    # Use LPOP to remove and return first ticket
    case Prismatic.Cache.Redis.command(["LPOP", queue_name]) do
      {:ok, nil} ->
        {:ok, nil}

      {:ok, json} when is_binary(json) ->
        case Jason.decode(json) do
          {:ok, ticket} -> {:ok, ticket}
          {:error, reason} -> {:error, {:deserialization_failed, reason}}
        end

      {:error, reason} = error ->
        Logger.error("Failed to pop ticket: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Gets the current queue length.

  ## Parameters

  - `opts` - Optional configuration

  ## Returns

  - `{:ok, count}` - Number of tickets in queue
  - `{:error, reason}` - Retrieval failed

  ## Options

  - `:queue_name` - Redis queue name (default: "coherence:repair_tickets")

  ## Examples

      iex> {:ok, count} = Orchestrator.queue_length()
      iex> is_integer(count)
      true
  """
  @spec queue_length(keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def queue_length(opts \\ []) do
    queue_name = Keyword.get(opts, :queue_name, "coherence:repair_tickets")

    case Prismatic.Cache.Redis.command(["LLEN", queue_name]) do
      {:ok, count} when is_integer(count) ->
        {:ok, count}

      {:error, reason} = error ->
        Logger.error("Failed to get queue length: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Clears all tickets from the queue.

  ## Parameters

  - `opts` - Optional configuration

  ## Returns

  - `:ok` - Queue cleared successfully
  - `{:error, reason}` - Clear failed

  ## Options

  - `:queue_name` - Redis queue name (default: "coherence:repair_tickets")

  ## Examples

      iex> Orchestrator.clear_queue()
      :ok
  """
  @spec clear_queue(keyword()) :: :ok | {:error, term()}
  def clear_queue(opts \\ []) do
    queue_name = Keyword.get(opts, :queue_name, "coherence:repair_tickets")

    case Prismatic.Cache.Redis.command(["DEL", queue_name]) do
      {:ok, _count} ->
        :ok

      {:error, reason} = error ->
        Logger.error("Failed to clear queue: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Gets queue statistics.

  ## Parameters

  - `opts` - Optional configuration

  ## Returns

  - `{:ok, stats}` - Queue statistics map
  - `{:error, reason}` - Retrieval failed

  ## Options

  - `:queue_name` - Redis queue name (default: "coherence:repair_tickets")

  ## Examples

      iex> {:ok, stats} = Orchestrator.queue_stats()
      iex> Map.has_key?(stats, :total_tickets)
      true
  """
  @spec queue_stats(keyword()) :: {:ok, map()} | {:error, term()}
  def queue_stats(opts \\ []) do
    queue_name = Keyword.get(opts, :queue_name, "coherence:repair_tickets")

    with {:ok, total} <- queue_length(queue_name: queue_name),
         {:ok, tickets} <- get_pending_tickets(queue_name: queue_name, limit: 1000) do
      # Analyze tickets for stats
      priority_counts =
        tickets
        |> Enum.frequencies_by(fn ticket ->
          get_in(ticket, ["metadata", "priority"]) || "normal"
        end)

      severity_counts =
        tickets
        |> Enum.frequencies_by(fn ticket ->
          get_in(ticket, ["metadata", "severity"]) || "unknown"
        end)

      type_counts =
        tickets
        |> Enum.frequencies_by(fn ticket ->
          get_in(ticket, ["metadata", "violation_type"]) || "unknown"
        end)

      stats = %{
        queue_name: queue_name,
        total_tickets: total,
        priority_distribution: priority_counts,
        severity_distribution: severity_counts,
        type_distribution: type_counts,
        checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, stats}
    else
      {:error, reason} = error ->
        Logger.error("Failed to get queue stats: #{inspect(reason)}")
        error
    end
  end

  ## Private Functions

  defp emit_orchestration_started(frames) do
    :telemetry.execute(
      [:prismatic, :coherence, :orchestration, :started],
      %{count: 1, frames_count: Enum.count(frames)},
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  defp emit_orchestration_completed(result) do
    :telemetry.execute(
      [:prismatic, :coherence, :orchestration, :completed],
      %{
        count: 1,
        violations_detected: result.violations_detected,
        tickets_generated: result.tickets_generated,
        tickets_enqueued: result.tickets_enqueued,
        duration_ms: result.duration_ms
      },
      %{
        success: result.success,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  defp emit_orchestration_failed(reason, duration_ms) do
    :telemetry.execute(
      [:prismatic, :coherence, :orchestration, :failed],
      %{count: 1, duration_ms: duration_ms},
      %{
        reason: reason,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end
end
