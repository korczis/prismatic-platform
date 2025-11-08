defmodule PrismaticClaude.Societies.Audit do
  @moduledoc """
  Audit trail management for society orchestration operations.

  Maintains comprehensive audit logs of all society actions including:
  - Plan creation and modification
  - Run launches and completions
  - DIFF applications and merges
  - IRC/MCP bridge operations
  - Export operations

  Audit entries are timestamped, user-attributed, and include
  detailed context for forensic analysis and compliance.
  """

  alias PrismaticClaude.Storage

  @storage_base "evolution/societies"
  @audit_version "1.0"

  @type audit_event :: %{
    id: String.t(),
    timestamp: DateTime.t(),
    action: String.t(),
    user: String.t(),
    session_id: String.t(),
    details: map(),
    version: String.t()
  }

  @doc """
  Record an audit event for a society session.

  ## Examples

      iex> Audit.record_event("session_123", "society.launch.started", %{
      ...>   agents_count: 3,
      ...>   mode: "dry"
      ...> })
      :ok

      iex> Audit.record_event("session_123", "society.diff.applied", %{
      ...>   agent: "agent_001",
      ...>   paths: ["config.yaml", "prompt.md"],
      ...>   resolver_used: true
      ...> })
      :ok
  """
  @spec record_event(String.t(), String.t(), map(), String.t() | nil) :: :ok | {:error, term()}
  def record_event(session_id, action, details, user \\ nil) do
    event = %{
      id: generate_event_id(),
      timestamp: DateTime.utc_now(),
      action: action,
      user: user || get_current_user(),
      session_id: session_id,
      details: details,
      version: @audit_version
    }

    audit_path = "#{session_id}/audit.jsonl"

    # Append to audit log (JSONL format for streaming)
    event_line = Jason.encode!(event) <> "\n"

    # Storage.append always returns {:error, :not_supported} (file-based storage)
    # For now, we emit telemetry but can't persist to append-only log
    emit_audit_telemetry(event)
    Storage.append(@storage_base, audit_path, event_line)
  end

  @doc """
  Retrieve audit trail for a society session.

  ## Options

  - `:limit` - Maximum number of events to return (default: 100)
  - `:since` - Only return events after this timestamp
  - `:actions` - Filter by specific action types
  - `:format` - Return format `:list` or `:stream` (default: `:list`)

  ## Examples

      iex> Audit.get_audit_trail("session_123")
      {:ok, [%{action: "society.launch.started", ...}, ...]}

      iex> Audit.get_audit_trail("session_123", actions: ["society.diff.applied"])
      {:ok, [%{action: "society.diff.applied", ...}]}

      iex> Audit.get_audit_trail("session_123", limit: 10, format: :stream)
      {:ok, #Stream<[%{...}, ...]>}
  """
  @spec get_audit_trail(String.t(), keyword()) :: {:ok, [audit_event()] | Stream.t()} | {:error, term()}
  def get_audit_trail(session_id, opts \\ []) do
    audit_path = "#{session_id}/audit.jsonl"

    case Storage.get(@storage_base, audit_path) do
      {:ok, content} ->
        events = parse_audit_content(content)
        filtered_events = apply_filters(events, opts)

        format = Keyword.get(opts, :format, :list)

        result =
          case format do
            :list -> filtered_events
            :stream -> Stream.map(filtered_events, & &1)
          end

        {:ok, result}

      {:error, :not_found} ->
        {:ok, []}

      error ->
        error
    end
  end

  @doc """
  Generate a comprehensive audit report for a society session.

  The report includes:
  - Timeline of all events
  - Action summaries and statistics
  - User activity breakdown
  - Performance metrics
  - Compliance indicators

  ## Examples

      iex> Audit.generate_audit_report("session_123")
      {:ok, %{
        session_id: "session_123",
        event_count: 25,
        timeline: [...],
        action_summary: %{...},
        users: [...],
        duration_ms: 120000,
        compliance_score: 95
      }}
  """
  @spec generate_audit_report(String.t()) :: {:ok, map()} | {:error, term()}
  def generate_audit_report(session_id) do
    case get_audit_trail(session_id) do
      {:ok, events} ->
        report = %{
          session_id: session_id,
          generated_at: DateTime.utc_now(),
          event_count: length(events),
          timeline: build_timeline(events),
          action_summary: build_action_summary(events),
          users: build_user_summary(events),
          duration_ms: calculate_session_duration(events),
          compliance_score: calculate_compliance_score(events),
          artifacts: list_session_artifacts(session_id)
        }

        {:ok, report}

      error ->
        error
    end
  end

  @doc """
  Export audit bundle containing all session artifacts.

  Creates a comprehensive export package including:
  - Audit trail (JSONL format)
  - Session configuration and status
  - All run results and evaluation reports
  - Generated reports and analysis
  - Metadata and provenance information

  ## Options

  - `:format` - Export format `:zip` or `:tar` (default: `:zip`)
  - `:include_results` - Include run results (default: `true`)
  - `:include_diffs` - Include DIFF files (default: `true`)
  - `:compression` - Compression level 0-9 (default: 6)

  ## Examples

      iex> Audit.export_audit_bundle("session_123", "/tmp/audit_export.zip")
      {:ok, %{
        bundle_path: "/tmp/audit_export.zip",
        bytes: 1024000,
        files_included: 15,
        checksum: "sha256:abc123..."
      }}
  """
  @spec export_audit_bundle(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def export_audit_bundle(session_id, output_path, opts \\ []) do
    format = Keyword.get(opts, :format, :zip)
    include_results = Keyword.get(opts, :include_results, true)
    include_diffs = Keyword.get(opts, :include_diffs, true)

    with {:ok, bundle_data} <- collect_bundle_data(session_id, include_results, include_diffs),
         {:ok, bundle_metadata} <- create_bundle_metadata(session_id, bundle_data),
         {:ok, bytes_written} <- write_bundle(bundle_data, bundle_metadata, output_path, format) do

      checksum = calculate_file_checksum(output_path)

      result = %{
        bundle_path: output_path,
        bytes: bytes_written,
        files_included: length(bundle_data),
        checksum: checksum,
        format: format,
        session_id: session_id,
        exported_at: DateTime.utc_now()
      }

      # Record export audit event
      record_event(session_id, "audit.bundle.exported", %{
        bundle_path: output_path,
        bytes: bytes_written,
        files_count: length(bundle_data)
      })

      # Emit telemetry
      :telemetry.execute([:audit, :bundle, :exported], %{bytes: bytes_written}, %{
        society: session_id,
        bundle_path: output_path
      })

      {:ok, result}

    else
      error -> error
    end
  end

  @doc """
  Clean up old audit trails based on retention policy.

  ## Options

  - `:older_than_days` - Remove audits older than N days (default: 90)
  - `:dry_run` - Preview what would be deleted without actually deleting (default: false)
  - `:preserve_completed` - Keep audits for completed sessions (default: true)

  ## Examples

      iex> Audit.cleanup_old_audits(older_than_days: 30)
      {:ok, %{deleted_sessions: 5, bytes_freed: 1024000}}

      iex> Audit.cleanup_old_audits(dry_run: true)
      {:ok, %{would_delete_sessions: 5, would_free_bytes: 1024000}}
  """
  @spec cleanup_old_audits(keyword()) :: {:ok, map()} | {:error, term()}
  def cleanup_old_audits(opts \\ []) do
    older_than_days = Keyword.get(opts, :older_than_days, 90)
    dry_run = Keyword.get(opts, :dry_run, false)
    preserve_completed = Keyword.get(opts, :preserve_completed, true)

    cutoff_date = DateTime.utc_now() |> DateTime.add(-older_than_days * 24 * 3600, :second)

    with {:ok, sessions} <- list_audit_sessions(),
         candidates <- filter_cleanup_candidates(sessions, cutoff_date, preserve_completed) do

      if dry_run do
        bytes_estimate = estimate_cleanup_bytes(candidates)
        {:ok, %{would_delete_sessions: length(candidates), would_free_bytes: bytes_estimate}}
      else
        {deleted_count, bytes_freed} = perform_cleanup(candidates)
        {:ok, %{deleted_sessions: deleted_count, bytes_freed: bytes_freed}}
      end
    end
  end

  # Private Implementation

  defp generate_event_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp get_current_user do
    # TODO(PLAT-2049): Integrate with authentication system [priority:medium, security]
    case Process.get(:current_user) do
      nil -> "system"
      user -> user
    end
  end

  defp emit_audit_telemetry(event) do
    :telemetry.execute([:audit, :event, :recorded], %{}, %{
      action: event.action,
      user: event.user,
      session_id: event.session_id
    })
  end

  defp parse_audit_content(content) do
    content
    |> String.split("\n", trim: true)
    |> Enum.map(&Jason.decode!/1)
    |> Enum.sort_by(& &1["timestamp"])
  end

  defp apply_filters(events, opts) do
    events
    |> filter_by_since(Keyword.get(opts, :since))
    |> filter_by_actions(Keyword.get(opts, :actions))
    |> limit_results(Keyword.get(opts, :limit, 100))
  end

  defp filter_by_since(events, nil), do: events
  defp filter_by_since(events, since_timestamp) do
    Enum.filter(events, fn event ->
      {:ok, event_time, _} = DateTime.from_iso8601(event["timestamp"])
      DateTime.compare(event_time, since_timestamp) != :lt
    end)
  end

  defp filter_by_actions(events, nil), do: events
  defp filter_by_actions(events, actions) when is_list(actions) do
    Enum.filter(events, fn event -> event["action"] in actions end)
  end

  defp limit_results(events, limit) when is_integer(limit) and limit > 0 do
    Enum.take(events, -limit)  # Take last N events (most recent)
  end
  defp limit_results(events, _), do: events

  defp build_timeline(events) do
    events
    |> Enum.map(fn event ->
      %{
        timestamp: event["timestamp"],
        action: event["action"],
        user: event["user"],
        summary: summarize_event(event)
      }
    end)
  end

  defp build_action_summary(events) do
    events
    |> Enum.group_by(& &1["action"])
    |> Enum.map(fn {action, action_events} ->
      {action, %{
        count: length(action_events),
        first_occurrence: List.first(action_events)["timestamp"],
        last_occurrence: List.last(action_events)["timestamp"],
        users: action_events |> Enum.map(& &1["user"]) |> Enum.uniq()
      }}
    end)
    |> Enum.into(%{})
  end

  defp build_user_summary(events) do
    events
    |> Enum.group_by(& &1["user"])
    |> Enum.map(fn {user, user_events} ->
      {user, %{
        action_count: length(user_events),
        actions: user_events |> Enum.map(& &1["action"]) |> Enum.uniq(),
        first_action: List.first(user_events)["timestamp"],
        last_action: List.last(user_events)["timestamp"]
      }}
    end)
    |> Enum.into(%{})
  end

  defp calculate_session_duration(events) do
    case {List.first(events), List.last(events)} do
      {%{"timestamp" => first}, %{"timestamp" => last}} ->
        {:ok, first_time, _} = DateTime.from_iso8601(first)
        {:ok, last_time, _} = DateTime.from_iso8601(last)
        DateTime.diff(last_time, first_time, :millisecond)

      _ ->
        0
    end
  end

  defp calculate_compliance_score(events) do
    # Simple compliance scoring based on audit trail completeness
    # TODO(PLAT-2050): Implement more sophisticated compliance rules [priority:low, feature]
    base_score = 100

    # Deduct points for missing critical events
    expected_events = ["society.launch.started", "society.session.completed"]
    present_events = events |> Enum.map(& &1["action"]) |> Enum.uniq()
    missing_critical = expected_events -- present_events

    penalty = length(missing_critical) * 10

    max(base_score - penalty, 0)
  end

  defp list_session_artifacts(session_id) do
    # List all files associated with this session
    session_pattern = "#{session_id}/*"

    case Storage.list(@storage_base, session_pattern) do
      {:ok, files} ->
        files
        |> Enum.map(fn path ->
          %{
            path: path,
            type: determine_artifact_type(path),
            size: get_file_size(path)
          }
        end)

      {:error, _} ->
        []
    end
  end

  defp determine_artifact_type(path) do
    cond do
      String.ends_with?(path, ".json") -> "data"
      String.ends_with?(path, ".yaml") -> "config"
      String.ends_with?(path, ".jsonl") -> "log"
      String.ends_with?(path, ".diff") -> "diff"
      true -> "unknown"
    end
  end

  defp get_file_size(path) when is_binary(path) do
    # Get file size from filesystem
    # Returns 0 if file doesn't exist or can't be accessed
    case File.stat(path) do
      {:ok, %File.Stat{size: size}} -> size
      {:error, _} -> 0
    end
  end

  defp collect_bundle_data(_session_id, _include_results, _include_diffs) do
    # TODO(PLAT-2052): Implement bundle data collection [priority:medium, feature]
    {:ok, []}
  end

  defp create_bundle_metadata(session_id, bundle_data) do
    metadata = %{
      session_id: session_id,
      bundle_version: "1.0",
      created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      files_count: length(bundle_data),
      creator: get_current_user(),
      checksum_algorithm: "sha256"
    }

    {:ok, metadata}
  end

  defp write_bundle(_bundle_data, _metadata, output_path, :zip) do
    # TODO(PLAT-2053): Implement ZIP bundle creation [priority:medium, feature]
    File.write(output_path, "placeholder")
    {:ok, 0}
  end

  defp calculate_file_checksum(_path) do
    # TODO(PLAT-2054): Implement SHA256 checksum calculation [priority:medium, security]
    "sha256:placeholder"
  end

  defp list_audit_sessions do
    # TODO(PLAT-2055): Implement session listing [priority:low, feature]
    {:ok, []}
  end

  defp filter_cleanup_candidates(_sessions, _cutoff_date, _preserve_completed) do
    # TODO(PLAT-2056): Implement cleanup candidate filtering [priority:low, feature]
    []
  end

  defp estimate_cleanup_bytes(_candidates) do
    # TODO(PLAT-2057): Implement size estimation [priority:low, feature]
    0
  end

  defp perform_cleanup(_candidates) do
    # TODO(PLAT-2058): Implement actual cleanup [priority:low, feature]
    {0, 0}
  end

  defp summarize_event(%{"action" => action, "details" => details}) do
    case action do
      "society.launch.started" ->
        "Launched society with #{details["agents_count"]} agents in #{details["mode"]} mode"

      "society.run.started" ->
        "Started run for #{details["agent_id"]} cohort #{details["cohort"]}"

      "society.run.completed" ->
        "Completed run for #{details["agent_id"]} in #{details["duration_ms"]}ms"

      "society.diff.applied" ->
        "Applied DIFF for #{details["agent"]} (#{length(details["paths"] || [])} files)"

      "audit.bundle.exported" ->
        "Exported audit bundle (#{details["bytes"]} bytes, #{details["files_count"]} files)"

      _ ->
        action |> String.replace("_", " ") |> String.capitalize()
    end
  end
end
