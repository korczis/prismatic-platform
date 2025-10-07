defmodule PrismaticWeb.Ops.AuditStore do
  @moduledoc """
  AuditStore - Append-only audit logging for command operations.

  This module provides:
  - Immutable audit event logging
  - Cryptographic integrity verification
  - Command audit trail reconstruction
  - Compliance reporting and export

  All audit entries are signed and tamper-evident.
  """

  import Ecto.Query, warn: false
  alias PrismaticWeb.Repo
  alias PrismaticWeb.Ops.AuditEvent

  require Logger

  @doc """
  Logs an audit event with cryptographic signature.

  Events are immutable once written and include:
  - Event type and metadata
  - Timestamp and correlation ID
  - Actor information
  - Cryptographic signature for integrity
  """
  def log_event(event_type, metadata, opts \\ []) do
    actor_id = Keyword.get(opts, :actor_id)
    correlation_id = Keyword.get(opts, :correlation_id, generate_correlation_id())

    event_data = %{
      event_type: event_type,
      metadata: metadata,
      actor_id: actor_id,
      correlation_id: correlation_id,
      timestamp: DateTime.utc_now(),
      node: Node.self(),
      process_id: inspect(self())
    }

    signature = sign_event(event_data)

    attrs = %{
      event_type: event_type,
      metadata: metadata,
      actor_id: actor_id,
      correlation_id: correlation_id,
      signature: signature,
      node: Atom.to_string(Node.self()),
      process_id: inspect(self())
    }

    case create_audit_event(attrs) do
      {:ok, event} ->
        Logger.info("Audit event logged", %{
          event_type: event_type,
          correlation_id: correlation_id,
          event_id: event.id
        })
        {:ok, event}

      {:error, changeset} ->
        Logger.error("Failed to log audit event", %{
          event_type: event_type,
          errors: changeset.errors
        })
        {:error, changeset}
    end
  end

  @doc """
  Gets all audit events for a specific command.
  """
  def get_events_for_command(command_id) do
    AuditEvent
    |> where([e], fragment("?->>'command_id' = ?", e.metadata, ^command_id))
    |> order_by([e], asc: e.inserted_at)
    |> Repo.all()
  end

  @doc """
  Gets audit events by correlation ID.
  """
  def get_events_by_correlation(correlation_id) do
    AuditEvent
    |> where([e], e.correlation_id == ^correlation_id)
    |> order_by([e], asc: e.inserted_at)
    |> Repo.all()
  end

  @doc """
  Creates an audit bundle for a command with all related events.

  The bundle includes:
  - Command data
  - All audit events
  - Execution results
  - Cryptographic signatures
  - Replay metadata
  """
  def create_audit_bundle(command_id) do
    with {:ok, command} <- get_command(command_id),
         events <- get_events_for_command(command_id) do

      bundle = %{
        command_id: command_id,
        command_data: serialize_command(command),
        audit_events: Enum.map(events, &serialize_event/1),
        bundle_created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        bundle_version: "1.0"
      }

      bundle_signature = sign_bundle(bundle)

      final_bundle = Map.put(bundle, :bundle_signature, bundle_signature)

      {:ok, final_bundle}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Verifies the integrity of an audit bundle.
  """
  def verify_bundle_integrity(bundle) do
    with {:ok, expected_signature} <- extract_bundle_signature(bundle),
         bundle_without_sig <- Map.delete(bundle, :bundle_signature),
         computed_signature <- sign_bundle(bundle_without_sig) do

      if secure_compare(expected_signature, computed_signature) do
        {:ok, :verified}
      else
        {:error, :signature_mismatch}
      end
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Exports audit events for compliance reporting.

  Supports multiple formats: JSON, CSV, XML
  """
  def export_audit_events(filters, format \\ :json) do
    events =
      AuditEvent
      |> apply_export_filters(filters)
      |> order_by([e], asc: e.inserted_at)
      |> Repo.all()

    case format do
      :json -> export_as_json(events)
      :csv -> export_as_csv(events)
      :xml -> export_as_xml(events)
      _ -> {:error, "Unsupported export format"}
    end
  end

  @doc """
  Searches audit events with full-text search capabilities.
  """
  def search_events(query, filters \\ %{}) do
    base_query =
      AuditEvent
      |> apply_search_filters(filters)
      |> order_by([e], desc: e.inserted_at)

    if String.trim(query) != "" do
      base_query
      |> where([e], fragment("? @@ plainto_tsquery(?)", e.search_vector, ^query))
    else
      base_query
    end
    |> limit(1000)  # Prevent excessive results
    |> Repo.all()
  end

  @doc """
  Gets audit statistics for monitoring and alerting.
  """
  def get_audit_stats(time_range \\ :last_24h) do
    {start_time, end_time} = get_time_range(time_range)

    base_query =
      AuditEvent
      |> where([e], e.inserted_at >= ^start_time and e.inserted_at <= ^end_time)

    %{
      total_events: Repo.aggregate(base_query, :count),
      events_by_type: get_events_by_type(base_query),
      error_events: get_error_events_count(base_query),
      unique_actors: get_unique_actors_count(base_query),
      time_range: %{start: start_time, end: end_time}
    }
  end

  # Private functions

  defp create_audit_event(attrs) do
    %AuditEvent{}
    |> AuditEvent.changeset(attrs)
    |> Repo.insert()
  end

  defp get_command(command_id) do
    case Repo.get(PrismaticWeb.Ops.Command, command_id) do
      nil -> {:error, :command_not_found}
      command -> {:ok, command}
    end
  end

  defp serialize_command(command) do
    %{
      id: command.id,
      created_by: command.created_by,
      intent: command.intent,
      priority: command.priority,
      target: command.target,
      payload_hash: hash_payload(command.payload),
      dry_run: command.dry_run,
      policy_tags: command.policy_tags,
      status: command.status,
      inserted_at: command.inserted_at,
      updated_at: command.updated_at
    }
  end

  defp serialize_event(event) do
    %{
      id: event.id,
      event_type: event.event_type,
      metadata: event.metadata,
      actor_id: event.actor_id,
      correlation_id: event.correlation_id,
      signature: event.signature,
      inserted_at: event.inserted_at
    }
  end

  defp sign_event(event_data) do
    # TODO: Implement proper cryptographic signing
    # For now, use HMAC with a secret key
    secret = get_signing_secret()
    data_string = Jason.encode!(event_data)
    :crypto.mac(:hmac, :sha256, secret, data_string) |> Base.encode64()
  end

  defp sign_bundle(bundle) do
    secret = get_signing_secret()
    bundle_string = Jason.encode!(bundle)
    :crypto.mac(:hmac, :sha256, secret, bundle_string) |> Base.encode64()
  end

  defp get_signing_secret do
    # TODO: Load from secure configuration or HSM
    Application.get_env(:prismatic_web, :audit_signing_secret, "default-secret-change-in-production")
  end

  defp extract_bundle_signature(bundle) do
    case Map.get(bundle, :bundle_signature) do
      nil -> {:error, :missing_signature}
      signature -> {:ok, signature}
    end
  end

  defp secure_compare(a, b) when is_binary(a) and is_binary(b) do
    if byte_size(a) == byte_size(b) do
      secure_compare(a, b, 0) == 0
    else
      false
    end
  end

  defp secure_compare(<<a, rest_a::binary>>, <<b, rest_b::binary>>, acc) do
    import Bitwise
    secure_compare(rest_a, rest_b, acc ||| (a ^^^ b))
  end

  defp secure_compare(<<>>, <<>>, acc), do: acc

  defp hash_payload(payload) do
    :crypto.hash(:sha256, Jason.encode!(payload)) |> Base.encode64()
  end

  defp generate_correlation_id do
    Ecto.UUID.generate()
  end

  defp apply_export_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:start_date, date}, query -> where(query, [e], e.inserted_at >= ^date)
      {:end_date, date}, query -> where(query, [e], e.inserted_at <= ^date)
      {:event_type, type}, query -> where(query, [e], e.event_type == ^type)
      {:actor_id, actor}, query -> where(query, [e], e.actor_id == ^actor)
      _, query -> query
    end)
  end

  defp apply_search_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:event_type, type}, query -> where(query, [e], e.event_type == ^type)
      {:actor_id, actor}, query -> where(query, [e], e.actor_id == ^actor)
      {:correlation_id, corr_id}, query -> where(query, [e], e.correlation_id == ^corr_id)
      _, query -> query
    end)
  end

  defp export_as_json(events) do
    json_data = Jason.encode!(events, pretty: true)
    {:ok, json_data, "application/json"}
  end

  defp export_as_csv(events) do
    # TODO: Implement CSV export
    {:error, "CSV export not yet implemented"}
  end

  defp export_as_xml(events) do
    # TODO: Implement XML export
    {:error, "XML export not yet implemented"}
  end

  defp get_time_range(:last_24h) do
    end_time = DateTime.utc_now()
    start_time = DateTime.add(end_time, -24, :hour)
    {start_time, end_time}
  end

  defp get_time_range(:last_week) do
    end_time = DateTime.utc_now()
    start_time = DateTime.add(end_time, -7, :day)
    {start_time, end_time}
  end

  defp get_events_by_type(base_query) do
    base_query
    |> group_by([e], e.event_type)
    |> select([e], {e.event_type, count(e.id)})
    |> Repo.all()
    |> Enum.into(%{})
  end

  defp get_error_events_count(base_query) do
    base_query
    |> where([e], like(e.event_type, "%error%") or like(e.event_type, "%failed%"))
    |> Repo.aggregate(:count)
  end

  defp get_unique_actors_count(base_query) do
    base_query
    |> select([e], e.actor_id)
    |> distinct(true)
    |> Repo.aggregate(:count)
  end
end
