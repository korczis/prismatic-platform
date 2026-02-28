defmodule PrismaticBifurcation.DecisionEnvelope.Audit do
  @moduledoc """
  Decision Integrity Layer - Audit Trail Management.

  Provides comprehensive audit logging for DecisionEnvelope lifecycle
  events. Every mutation, validation, and seal operation is recorded
  with timestamps and context.

  ## Event Types

  - `:created` - Envelope creation
  - `:validated` - Successful validation
  - `:validation_failed` - Failed validation
  - `:payload_updated` - Payload modification
  - `:confidence_updated` - Confidence/uncertainty change
  - `:evidence_added` - New evidence added
  - `:uncertainty_source_added` - New uncertainty source
  - `:version_incremented` - Version bump
  - `:sealed` - Envelope sealed
  - `:signature_verified` - Signature verification

  ## Usage

      # Record an event
      envelope = Audit.record(envelope, :created, %{opts: [:decision_type, :confidence]})

      # Get audit trail
      events = Audit.get_events(envelope)

      # Filter by event type
      validations = Audit.get_events(envelope, type: :validated)

  """

  alias PrismaticBifurcation.DecisionEnvelope

  @type event_type ::
          :created
          | :validated
          | :validation_failed
          | :payload_updated
          | :confidence_updated
          | :evidence_added
          | :uncertainty_source_added
          | :version_incremented
          | :sealed
          | :signature_verified

  @type event :: %{
          type: event_type(),
          timestamp: DateTime.t(),
          context: map(),
          envelope_version: pos_integer()
        }

  @doc """
  Record an audit event on an envelope.

  Returns the envelope with the event added to its audit trail.

  """
  @spec record(DecisionEnvelope.t(), event_type(), map()) :: DecisionEnvelope.t()
  def record(%DecisionEnvelope{} = envelope, event_type, context \\ %{}) do
    event = %{
      type: event_type,
      timestamp: DateTime.utc_now(),
      context: context,
      envelope_version: envelope.version
    }

    %{envelope | audit_events: [event | envelope.audit_events]}
  end

  @doc """
  Get all audit events from an envelope.

  ## Options

  - `:type` - Filter by event type
  - `:since` - Only events after this timestamp
  - `:until` - Only events before this timestamp
  - `:limit` - Maximum number of events to return

  """
  @spec get_events(DecisionEnvelope.t(), keyword()) :: [event()]
  def get_events(%DecisionEnvelope{audit_events: events}, opts \\ []) do
    events
    |> filter_by_type(Keyword.get(opts, :type))
    |> filter_by_time(Keyword.get(opts, :since), Keyword.get(opts, :until))
    |> maybe_limit(Keyword.get(opts, :limit))
    |> Enum.reverse()  # Return in chronological order
  end

  @doc """
  Get the most recent event of a specific type.

  """
  @spec last_event(DecisionEnvelope.t(), event_type()) :: event() | nil
  def last_event(%DecisionEnvelope{audit_events: events}, event_type) do
    Enum.find(events, &(&1.type == event_type))
  end

  @doc """
  Check if envelope has been validated.

  """
  @spec validated?(DecisionEnvelope.t()) :: boolean()
  def validated?(%DecisionEnvelope{} = envelope) do
    Enum.any?(envelope.audit_events, &(&1.type == :validated))
  end

  @doc """
  Get validation history.

  """
  @spec validation_history(DecisionEnvelope.t()) :: [event()]
  def validation_history(%DecisionEnvelope{} = envelope) do
    envelope.audit_events
    |> Enum.filter(&(&1.type in [:validated, :validation_failed]))
    |> Enum.reverse()
  end

  @doc """
  Get mutation history (all changes to envelope).

  """
  @spec mutation_history(DecisionEnvelope.t()) :: [event()]
  def mutation_history(%DecisionEnvelope{} = envelope) do
    mutation_types = [
      :payload_updated,
      :confidence_updated,
      :evidence_added,
      :uncertainty_source_added,
      :version_incremented
    ]

    envelope.audit_events
    |> Enum.filter(&(&1.type in mutation_types))
    |> Enum.reverse()
  end

  @doc """
  Get audit summary statistics.

  """
  @spec summary(DecisionEnvelope.t()) :: map()
  def summary(%DecisionEnvelope{audit_events: events} = envelope) do
    event_counts =
      events
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, list} -> {type, length(list)} end)
      |> Enum.into(%{})

    first_event = List.last(events)
    last_event = List.first(events)

    %{
      envelope_id: envelope.id,
      total_events: length(events),
      event_counts: event_counts,
      first_event_at: first_event && first_event.timestamp,
      last_event_at: last_event && last_event.timestamp,
      validated: validated?(envelope),
      sealed: envelope.sealed,
      mutations: length(mutation_history(envelope))
    }
  end

  @doc """
  Export audit trail as a list of maps for serialization.

  """
  @spec export(DecisionEnvelope.t()) :: [map()]
  def export(%DecisionEnvelope{} = envelope) do
    envelope
    |> get_events()
    |> Enum.map(fn event ->
      %{
        type: event.type,
        timestamp: DateTime.to_iso8601(event.timestamp),
        context: event.context,
        envelope_version: event.envelope_version
      }
    end)
  end

  @doc """
  Create audit report for an envelope.

  """
  @spec report(DecisionEnvelope.t()) :: String.t()
  def report(%DecisionEnvelope{} = envelope) do
    events = get_events(envelope)
    summary = summary(envelope)

    header = """
    ========================================
    DECISION ENVELOPE AUDIT REPORT
    ========================================
    Envelope ID: #{envelope.id}
    Version: #{envelope.version}
    Sealed: #{envelope.sealed}
    Total Events: #{summary.total_events}
    ========================================

    """

    event_lines =
      events
      |> Enum.with_index(1)
      |> Enum.map(fn {event, idx} ->
        timestamp = DateTime.to_iso8601(event.timestamp)
        context = inspect(event.context, pretty: true, limit: 50)

        """
        #{idx}. [#{event.type}] @ #{timestamp}
           Version: #{event.envelope_version}
           Context: #{context}
        """
      end)
      |> Enum.join("\n")

    header <> event_lines
  end

  # Private helpers

  defp filter_by_type(events, nil), do: events
  defp filter_by_type(events, type), do: Enum.filter(events, &(&1.type == type))

  defp filter_by_time(events, nil, nil), do: events

  defp filter_by_time(events, since, nil) do
    Enum.filter(events, &(DateTime.compare(&1.timestamp, since) in [:gt, :eq]))
  end

  defp filter_by_time(events, nil, until) do
    Enum.filter(events, &(DateTime.compare(&1.timestamp, until) in [:lt, :eq]))
  end

  defp filter_by_time(events, since, until) do
    events
    |> filter_by_time(since, nil)
    |> filter_by_time(nil, until)
  end

  defp maybe_limit(events, nil), do: events
  defp maybe_limit(events, limit), do: Enum.take(events, limit)
end
