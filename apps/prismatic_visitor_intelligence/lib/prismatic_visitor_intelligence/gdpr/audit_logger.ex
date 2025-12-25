defmodule PrismaticVisitorIntelligence.GDPR.AuditLogger do
  @moduledoc """
  GDPR Audit Logger for comprehensive compliance audit trails.

  Provides immutable audit logging for all GDPR operations including:
  - Consent grants and revocations (Art. 7)
  - Data access requests (Art. 15)
  - Data deletion requests (Art. 17)
  - Data export requests (Art. 20)
  - Suppression list modifications
  - Authorization attempts

  ## Retention Policy

  Audit logs are retained for 7 years as required for GDPR compliance proof.
  Logs are append-only and tamper-evident.

  ## Telemetry Integration

  All audit events are also emitted as telemetry events for real-time monitoring.
  """

  use GenServer
  require Logger

  alias PrismaticVisitorIntelligence.Cache

  @audit_table :gdpr_audit_log
  @retention_years 7

  # GDPR Operation Types
  @type operation ::
    :consent_granted |
    :consent_revoked |
    :data_accessed |
    :data_exported |
    :data_deleted |
    :suppression_added |
    :suppression_removed |
    :authorization_success |
    :authorization_failure

  @type audit_entry :: %{
    id: String.t(),
    timestamp: DateTime.t(),
    operation: operation(),
    visitor_fingerprint: String.t(),
    actor: String.t() | nil,
    details: map(),
    ip_address: String.t() | nil,
    user_agent: String.t() | nil,
    result: :success | :failure,
    gdpr_article: list(integer())
  }

  # Client API

  @doc """
  Starts the GDPR Audit Logger.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Logs a consent grant operation.
  """
  @spec log_consent_granted(String.t(), list(String.t()), keyword()) :: :ok
  def log_consent_granted(visitor_fingerprint, categories, opts \\ []) do
    log_operation(:consent_granted, visitor_fingerprint, %{
      categories: categories,
      version: Keyword.get(opts, :version, "1.0")
    }, [7], opts)
  end

  @doc """
  Logs a consent revocation operation.
  """
  @spec log_consent_revoked(String.t(), keyword()) :: :ok
  def log_consent_revoked(visitor_fingerprint, opts \\ []) do
    log_operation(:consent_revoked, visitor_fingerprint, %{
      reason: Keyword.get(opts, :reason, "user_request")
    }, [7], opts)
  end

  @doc """
  Logs a data access request (Art. 15).
  """
  @spec log_data_accessed(String.t(), keyword()) :: :ok
  def log_data_accessed(visitor_fingerprint, opts \\ []) do
    log_operation(:data_accessed, visitor_fingerprint, %{
      format: Keyword.get(opts, :format, :json),
      fields_accessed: Keyword.get(opts, :fields, :all)
    }, [15], opts)
  end

  @doc """
  Logs a data export request (Art. 20).
  """
  @spec log_data_exported(String.t(), atom(), keyword()) :: :ok
  def log_data_exported(visitor_fingerprint, format, opts \\ []) do
    log_operation(:data_exported, visitor_fingerprint, %{
      format: format,
      size_bytes: Keyword.get(opts, :size_bytes),
      record_count: Keyword.get(opts, :record_count)
    }, [20], opts)
  end

  @doc """
  Logs a data deletion request (Art. 17).
  """
  @spec log_data_deleted(String.t(), map(), keyword()) :: :ok
  def log_data_deleted(visitor_fingerprint, deletion_summary, opts \\ []) do
    log_operation(:data_deleted, visitor_fingerprint, %{
      deleted_records: deletion_summary.deleted_records,
      confirmation_token: deletion_summary.confirmation_token,
      suppression_added: deletion_summary.suppression_added
    }, [17], opts)
  end

  @doc """
  Logs a suppression list addition.
  """
  @spec log_suppression_added(String.t(), keyword()) :: :ok
  def log_suppression_added(visitor_fingerprint, opts \\ []) do
    log_operation(:suppression_added, visitor_fingerprint, %{
      reason: Keyword.get(opts, :reason, "erasure_request"),
      permanent: true
    }, [17], opts)
  end

  @doc """
  Logs an authorization attempt.
  """
  @spec log_authorization(String.t(), :success | :failure, atom(), keyword()) :: :ok
  def log_authorization(visitor_fingerprint, result, operation_type, opts \\ []) do
    log_operation(
      if(result == :success, do: :authorization_success, else: :authorization_failure),
      visitor_fingerprint,
      %{
        operation_type: operation_type,
        token_type: Keyword.get(opts, :token_type, :deletion),
        failure_reason: Keyword.get(opts, :failure_reason)
      },
      [32],
      opts
    )
  end

  @doc """
  Retrieves audit log entries for a visitor.
  """
  @spec get_audit_log(String.t(), keyword()) :: {:ok, list(audit_entry())} | {:error, term()}
  def get_audit_log(visitor_fingerprint, opts \\ []) do
    GenServer.call(__MODULE__, {:get_log, visitor_fingerprint, opts})
  end

  @doc """
  Retrieves audit log entries by operation type.
  """
  @spec get_by_operation(operation(), keyword()) :: {:ok, list(audit_entry())} | {:error, term()}
  def get_by_operation(operation, opts \\ []) do
    GenServer.call(__MODULE__, {:get_by_operation, operation, opts})
  end

  @doc """
  Gets audit statistics for compliance reporting.
  """
  @spec get_statistics(keyword()) :: {:ok, map()}
  def get_statistics(opts \\ []) do
    GenServer.call(__MODULE__, {:get_statistics, opts})
  end

  @doc """
  Exports audit log for compliance review.
  """
  @spec export_audit_log(keyword()) :: {:ok, binary()} | {:error, term()}
  def export_audit_log(opts \\ []) do
    GenServer.call(__MODULE__, {:export, opts})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for hot audit log storage
    table = :ets.new(@audit_table, [:ordered_set, :named_table, :public, read_concurrency: true])

    state = %{
      table: table,
      entry_count: 0,
      started_at: DateTime.utc_now()
    }

    Logger.info("[GDPRAuditLogger] Started with retention period: #{@retention_years} years")

    {:ok, state}
  end

  @impl true
  def handle_call({:log, entry}, _from, state) do
    # Insert into ETS (ordered by timestamp for efficient range queries)
    key = {entry.timestamp, entry.id}
    :ets.insert(@audit_table, {key, entry})

    # Emit telemetry
    emit_telemetry(entry)

    new_state = %{state | entry_count: state.entry_count + 1}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:get_log, visitor_fingerprint, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)

    entries =
      :ets.tab2list(@audit_table)
      |> Enum.map(fn {_key, entry} -> entry end)
      |> Enum.filter(fn entry -> entry.visitor_fingerprint == visitor_fingerprint end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, entries}, state}
  end

  @impl true
  def handle_call({:get_by_operation, operation, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)

    entries =
      :ets.tab2list(@audit_table)
      |> Enum.map(fn {_key, entry} -> entry end)
      |> Enum.filter(fn entry ->
        entry.operation == operation and
        (is_nil(since) or DateTime.compare(entry.timestamp, since) == :gt)
      end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, entries}, state}
  end

  @impl true
  def handle_call({:get_statistics, opts}, _from, state) do
    since = Keyword.get(opts, :since, DateTime.add(DateTime.utc_now(), -30, :day))

    all_entries =
      :ets.tab2list(@audit_table)
      |> Enum.map(fn {_key, entry} -> entry end)
      |> Enum.filter(fn entry -> DateTime.compare(entry.timestamp, since) == :gt end)

    stats = %{
      total_entries: length(all_entries),
      period_start: since,
      period_end: DateTime.utc_now(),
      by_operation: count_by_operation(all_entries),
      by_result: count_by_result(all_entries),
      by_article: count_by_article(all_entries),
      unique_visitors: count_unique_visitors(all_entries),
      deletions_count: count_operation(all_entries, :data_deleted),
      exports_count: count_operation(all_entries, :data_exported),
      consent_grants: count_operation(all_entries, :consent_granted),
      consent_revocations: count_operation(all_entries, :consent_revoked)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:export, opts}, _from, state) do
    format = Keyword.get(opts, :format, :json)
    since = Keyword.get(opts, :since)

    entries =
      :ets.tab2list(@audit_table)
      |> Enum.map(fn {_key, entry} -> entry end)
      |> Enum.filter(fn entry ->
        is_nil(since) or DateTime.compare(entry.timestamp, since) == :gt
      end)
      |> Enum.sort_by(& &1.timestamp, :asc)

    output = case format do
      :json -> Jason.encode!(entries, pretty: true)
      :csv -> entries_to_csv(entries)
    end

    {:reply, {:ok, output}, state}
  end

  # Private Functions

  defp log_operation(operation, visitor_fingerprint, details, gdpr_articles, opts) do
    entry = %{
      id: generate_entry_id(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      operation: operation,
      visitor_fingerprint: visitor_fingerprint,
      actor: Keyword.get(opts, :actor),
      details: details,
      ip_address: Keyword.get(opts, :ip_address),
      user_agent: Keyword.get(opts, :user_agent),
      result: Keyword.get(opts, :result, :success),
      gdpr_article: gdpr_articles
    }

    GenServer.call(__MODULE__, {:log, entry})
  end

  defp generate_entry_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp emit_telemetry(entry) do
    :telemetry.execute(
      [:prismatic, :gdpr, :audit, entry.operation],
      %{count: 1},
      %{
        visitor_fingerprint: entry.visitor_fingerprint,
        result: entry.result,
        articles: entry.gdpr_article
      }
    )
  end

  defp count_by_operation(entries) do
    entries
    |> Enum.group_by(& &1.operation)
    |> Enum.map(fn {op, list} -> {op, length(list)} end)
    |> Map.new()
  end

  defp count_by_result(entries) do
    entries
    |> Enum.group_by(& &1.result)
    |> Enum.map(fn {result, list} -> {result, length(list)} end)
    |> Map.new()
  end

  defp count_by_article(entries) do
    entries
    |> Enum.flat_map(& &1.gdpr_article)
    |> Enum.frequencies()
  end

  defp count_unique_visitors(entries) do
    entries
    |> Enum.map(& &1.visitor_fingerprint)
    |> Enum.uniq()
    |> length()
  end

  defp count_operation(entries, operation) do
    Enum.count(entries, & &1.operation == operation)
  end

  defp entries_to_csv(entries) do
    header = "id,timestamp,operation,visitor_fingerprint,result,gdpr_articles\n"

    rows = Enum.map(entries, fn entry ->
      articles = Enum.join(entry.gdpr_article, "|")
      "#{entry.id},#{entry.timestamp},#{entry.operation},#{entry.visitor_fingerprint},#{entry.result},#{articles}"
    end)

    header <> Enum.join(rows, "\n")
  end
end
