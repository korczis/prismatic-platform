defmodule Prismatic.Coherence.RepairTicketGenerator do
  @moduledoc """
  Generates repair tickets (IRPackets) from coherence violations.

  Transforms detected violations into actionable repair tickets that can be
  routed through the queue system for resolution by appropriate handlers.

  ## Architecture

  - **Input**: Coherence violations from Detector
  - **Processing**: Violation analysis, priority calculation, ticket creation
  - **Output**: IRPacket repair tickets
  - **Integration**: Redix queue routing, telemetry events

  ## Ticket Structure

  Each repair ticket is an IRPacket with:
  - Source: `:coherence_detector`
  - Destination: Violation-specific handler
  - Operation: `:repair`
  - Payload: Violation details, affected frames, repair strategy
  - Metadata: Priority, correlation_id, TTL

  ## Examples

      iex> violation = %{
      ...>   id: "v-123",
      ...>   type: :contradiction,
      ...>   severity: :high,
      ...>   description: "Conflicting data",
      ...>   affected_frames: [frame1, frame2],
      ...>   metadata: %{},
      ...>   detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
      ...> }
      iex> {:ok, ticket} = RepairTicketGenerator.generate(violation)
      iex> ticket.operation
      :repair

  ## Telemetry Events

  - `[:prismatic, :coherence, :ticket, :generated]` - Ticket created
  - `[:prismatic, :coherence, :ticket, :enqueued]` - Ticket queued
  """

  alias Prismatic.Coherence.Detector
  alias Prismatic.IR.Packet

  require Logger

  @type repair_ticket :: Packet.t()
  @type violation :: Detector.violation()

  # Default TTL for repair tickets (1 hour)
  @default_ttl_ms :timer.hours(1)

  # Max retries for ticket processing
  @default_max_retries 3

  @doc """
  Generates a repair ticket from a coherence violation.

  ## Parameters

  - `violation` - Violation map from Detector
  - `opts` - Optional configuration

  ## Returns

  - `{:ok, repair_ticket}` - IRPacket repair ticket
  - `{:error, reason}` - Generation failed

  ## Options

  - `:ttl_ms` - Time-to-live in milliseconds (default: 1 hour)
  - `:max_retries` - Maximum retry attempts (default: 3)
  - `:correlation_id` - Correlation ID for tracking (default: auto-generated)
  - `:emit_telemetry` - Whether to emit telemetry (default: true)

  ## Examples

      iex> {:ok, ticket} = RepairTicketGenerator.generate(violation)
      iex> Packet.valid?(ticket)
      true

      iex> {:ok, ticket} = RepairTicketGenerator.generate(violation, ttl_ms: 3600_000)
      iex> ticket.metadata.ttl
      3_600_000
  """
  @spec generate(violation(), keyword()) :: {:ok, repair_ticket()} | {:error, term()}
  def generate(violation, opts \\ []) when is_map(violation) do
    emit_telemetry? = Keyword.get(opts, :emit_telemetry, true)

    with {:ok, destination} <- determine_destination(violation),
         {:ok, priority} <- calculate_priority(violation),
         {:ok, payload} <- build_payload(violation),
         {:ok, metadata} <- build_metadata(violation, opts, priority) do
      ticket =
        Packet.new(
          :coherence_detector,
          destination,
          :repair,
          payload,
          metadata
        )

      if emit_telemetry? do
        emit_ticket_generated(ticket, violation)
      end

      {:ok, ticket}
    else
      {:error, reason} = error ->
        Logger.error("Failed to generate repair ticket: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Generates repair tickets for a list of violations.

  ## Parameters

  - `violations` - List of violations from Detector
  - `opts` - Optional configuration (passed to generate/2)

  ## Returns

  - `{:ok, tickets}` - List of repair tickets
  - `{:error, reason}` - Generation failed

  ## Examples

      iex> {:ok, tickets} = RepairTicketGenerator.generate_batch(violations)
      iex> is_list(tickets)
      true

      iex> {:ok, tickets} = RepairTicketGenerator.generate_batch([])
      iex> tickets
      []
  """
  @spec generate_batch([violation()], keyword()) :: {:ok, [repair_ticket()]} | {:error, term()}
  def generate_batch(violations, opts \\ []) when is_list(violations) do
    results =
      violations
      |> Enum.map(&generate(&1, opts))

    # Check if any generation failed
    errors =
      results
      |> Enum.filter(&match?({:error, _}, &1))

    if errors == [] do
      tickets =
        results
        |> Enum.map(fn {:ok, ticket} -> ticket end)

      {:ok, tickets}
    else
      first_error = List.first(errors)
      {:error, {:batch_generation_failed, first_error}}
    end
  end

  @doc """
  Enqueues a repair ticket to Redix queue.

  ## Parameters

  - `ticket` - IRPacket repair ticket
  - `opts` - Optional configuration

  ## Returns

  - `:ok` - Ticket successfully enqueued
  - `{:error, reason}` - Enqueue failed

  ## Options

  - `:queue_name` - Redis queue name (default: "coherence:repair_tickets")
  - `:emit_telemetry` - Whether to emit telemetry (default: true)

  ## Examples

      iex> {:ok, ticket} = RepairTicketGenerator.generate(violation)
      iex> RepairTicketGenerator.enqueue(ticket)
      :ok
  """
  @spec enqueue(repair_ticket(), keyword()) :: :ok | {:error, term()}
  def enqueue(%Packet{} = ticket, opts \\ []) do
    queue_name = Keyword.get(opts, :queue_name, "coherence:repair_tickets")
    emit_telemetry? = Keyword.get(opts, :emit_telemetry, true)

    # Serialize ticket to JSON
    case Jason.encode(Packet.to_map(ticket)) do
      {:ok, json} ->
        # Push to Redis queue
        case push_to_queue(queue_name, json) do
          {:ok, _position} ->
            if emit_telemetry? do
              emit_ticket_enqueued(ticket, queue_name)
            end

            :ok

          {:error, reason} = error ->
            Logger.error("Failed to enqueue repair ticket: #{inspect(reason)}")
            error
        end

      {:error, reason} ->
        Logger.error("Failed to serialize ticket: #{inspect(reason)}")
        {:error, {:serialization_failed, reason}}
    end
  end

  @doc """
  Enqueues multiple repair tickets in a single Redis pipeline.

  ## Parameters

  - `tickets` - List of repair tickets
  - `opts` - Optional configuration

  ## Returns

  - `:ok` - All tickets enqueued successfully
  - `{:error, reason}` - Enqueue failed

  ## Examples

      iex> {:ok, tickets} = RepairTicketGenerator.generate_batch(violations)
      iex> RepairTicketGenerator.enqueue_batch(tickets)
      :ok
  """
  @spec enqueue_batch([repair_ticket()], keyword()) :: :ok | {:error, term()}
  def enqueue_batch(tickets, opts \\ []) when is_list(tickets) do
    queue_name = Keyword.get(opts, :queue_name, "coherence:repair_tickets")
    emit_telemetry? = Keyword.get(opts, :emit_telemetry, true)

    # Serialize all tickets
    case serialize_tickets(tickets) do
      {:ok, json_tickets} ->
        # Push all to queue in pipeline
        case push_batch_to_queue(queue_name, json_tickets) do
          {:ok, _results} ->
            if emit_telemetry? do
              Enum.each(tickets, &emit_ticket_enqueued(&1, queue_name))
            end

            :ok

          {:error, reason} = error ->
            Logger.error("Failed to enqueue ticket batch: #{inspect(reason)}")
            error
        end

      {:error, reason} ->
        {:error, {:batch_serialization_failed, reason}}
    end
  end

  @doc """
  Generates and enqueues repair tickets in one operation.

  ## Parameters

  - `violations` - List of violations
  - `opts` - Optional configuration

  ## Returns

  - `{:ok, ticket_count}` - Number of tickets generated and enqueued
  - `{:error, reason}` - Operation failed

  ## Examples

      iex> {:ok, count} = RepairTicketGenerator.process_violations(violations)
      iex> is_integer(count)
      true
  """
  @spec process_violations([violation()], keyword()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  @spec process_violations(term(), term()) :: term()
  def process_violations(violations, opts \\ []) when is_list(violations) do
    with {:ok, tickets} <- generate_batch(violations, opts),
         :ok <- enqueue_batch(tickets, opts) do
      {:ok, length(tickets)}
    else
      {:error, reason} = error ->
        Logger.error("Failed to process violations: #{inspect(reason)}")
        error
    end
  end

  ## Private Functions

  defp determine_destination(violation) do
    # Route to appropriate handler based on violation type
    destination =
      case violation.type do
        :contradiction -> :contradiction_resolver
        :missing_dependency -> :dependency_resolver
        :temporal_inconsistency -> :temporal_updater
        :logic_violation -> :logic_validator
        :data_integrity -> :integrity_repair
        _ -> :general_repair_handler
      end

    {:ok, destination}
  end

  defp calculate_priority(violation) do
    # Map severity to IRPacket priority
    priority =
      case violation.severity do
        :critical -> :critical
        :high -> :high
        :medium -> :normal
        :low -> :low
        _ -> :normal
      end

    {:ok, priority}
  end

  defp build_payload(violation) do
    payload = %{
      violation_id: violation.id,
      violation_type: violation.type,
      severity: violation.severity,
      description: violation.description,
      affected_frame_ids: Enum.map(violation.affected_frames, & &1.id),
      affected_frames: Enum.map(violation.affected_frames, &serialize_frame/1),
      violation_metadata: violation.metadata,
      detected_at: DateTime.to_iso8601(violation.detected_at),
      repair_strategy: determine_repair_strategy(violation)
    }

    {:ok, payload}
  end

  defp build_metadata(violation, opts, priority) do
    ttl_ms = Keyword.get(opts, :ttl_ms, @default_ttl_ms)
    max_retries = Keyword.get(opts, :max_retries, @default_max_retries)
    correlation_id = Keyword.get(opts, :correlation_id, Ecto.UUID.generate())

    metadata = %{
      priority: priority,
      ttl: ttl_ms,
      correlation_id: correlation_id,
      max_retries: max_retries,
      retry_count: 0,
      violation_type: violation.type,
      severity: violation.severity,
      created_at: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
    }

    {:ok, metadata}
  end

  defp determine_repair_strategy(violation) do
    case violation.type do
      :contradiction ->
        %{
          strategy: :conflict_resolution,
          method: :confidence_weighted_merge,
          requires_human_review: violation.severity in [:critical, :high]
        }

      :missing_dependency ->
        %{
          strategy: :dependency_injection,
          method: :fetch_or_create,
          requires_human_review: false
        }

      :temporal_inconsistency ->
        %{
          strategy: :temporal_update,
          method: :refresh_from_source,
          requires_human_review: false
        }

      :logic_violation ->
        %{
          strategy: :logic_correction,
          method: :validate_and_fix,
          requires_human_review: violation.severity in [:critical, :high]
        }

      :data_integrity ->
        %{
          strategy: :integrity_restoration,
          method: :reconstruct_or_discard,
          requires_human_review: violation.severity == :critical
        }

      _ ->
        %{
          strategy: :general_repair,
          method: :manual_intervention,
          requires_human_review: true
        }
    end
  end

  defp serialize_frame(frame) do
    %{
      id: frame.id,
      type: frame.type,
      level: frame.level,
      slots: frame.slots,
      tags: frame.tags,
      meta: %{
        created_at: DateTime.to_iso8601(frame.meta.created_at),
        version: frame.meta.version,
        source: frame.meta.source,
        provenance: frame.meta.provenance
      }
    }
  end

  defp serialize_tickets(tickets) do
    results =
      tickets
      |> Enum.map(fn ticket ->
        ticket
        |> Packet.to_map()
        |> Jason.encode()
      end)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if errors == [] do
      json_tickets = Enum.map(results, fn {:ok, json} -> json end)
      {:ok, json_tickets}
    else
      first_error = List.first(errors)
      {:error, first_error}
    end
  end

  defp push_to_queue(queue_name, json) do
    # Use Redis RPUSH to add to queue
    case Prismatic.Cache.Redis.command(["RPUSH", queue_name, json]) do
      {:ok, position} -> {:ok, position}
      {:error, reason} -> {:error, reason}
    end
  end

  defp push_batch_to_queue(queue_name, json_tickets) do
    # Use Redis pipeline for batch insert
    commands =
      json_tickets
      |> Enum.map(fn json ->
        ["RPUSH", queue_name, json]
      end)

    case Prismatic.Cache.Redis.pipeline(commands) do
      {:ok, results} -> {:ok, results}
      {:error, reason} -> {:error, reason}
    end
  end

  defp emit_ticket_generated(ticket, violation) do
    :telemetry.execute(
      [:prismatic, :coherence, :ticket, :generated],
      %{count: 1},
      %{
        ticket_id: ticket.id,
        violation_id: violation.id,
        violation_type: violation.type,
        severity: violation.severity,
        destination: ticket.destination,
        priority: ticket.metadata.priority
      }
    )
  end

  defp emit_ticket_enqueued(ticket, queue_name) do
    :telemetry.execute(
      [:prismatic, :coherence, :ticket, :enqueued],
      %{count: 1},
      %{
        ticket_id: ticket.id,
        queue_name: queue_name,
        priority: ticket.metadata.priority,
        destination: ticket.destination
      }
    )
  end
end
