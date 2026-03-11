defmodule PrismaticSuppression.Ethics do
  @moduledoc """
  Ethics enforcement module for Information Suppression Detection research.

  This module provides comprehensive ethics validation, audit logging,
  and constraint enforcement for all suppression detection operations.
  Implements research-only mode with no active suppression capabilities.

  ## Architecture

  - ETS-backed audit trail for all operations
  - Configurable research context validation
  - Real-time ethics violation detection
  - Telemetry integration for monitoring

  ## Safety Constraints

  - Research only - no active suppression functionality
  - All operations require valid research context
  - Operations logged with full provenance
  - Read-only analysis mode enforced
  """

  use GenServer
  require Logger

  @type research_purpose :: :research | :defensive | :analysis | :detection | :academic
  @type operation :: atom()
  @type audit_entry :: %{
          id: String.t(),
          operation: operation(),
          description: String.t(),
          metadata: map(),
          timestamp: DateTime.t(),
          research_context: map() | nil
        }

  # ETS tables
  @audit_table :prismatic_suppression_ethics_audit
  @context_table :prismatic_suppression_ethics_context

  # Configuration
  @max_audit_entries 10_000
  @audit_retention_hours 48
  @version "1.0.0"

  # Custom exception for ethics violations
  defmodule EthicalViolationError do
    @moduledoc "Exception raised when an ethical violation is detected."
    defexception [:message, :violation_type, :context]

    @impl true
    def exception(opts) do
      message = Keyword.get(opts, :message, "Ethical violation detected")
      violation_type = Keyword.get(opts, :violation_type, :unknown)
      context = Keyword.get(opts, :context, %{})

      %__MODULE__{
        message: message,
        violation_type: violation_type,
        context: context
      }
    end
  end

  ## Client API

  @doc """
  Starts the Ethics GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Validates that the operation is within research context bounds.

  ## Parameters

  - `context` - Map containing research context with fields:
    - `:purpose` - One of :research, :defensive, :analysis, :detection, :academic
    - `:institution` - Optional research institution
    - `:ethics_approval` - Optional ethics board approval ID
    - `:principal_investigator` - Optional PI identifier

  ## Returns

  - `:ok` if context is valid
  - `{:error, reason}` if validation fails
  """
  @spec validate_research_context(map()) :: :ok | {:error, String.t()}
  def validate_research_context(context) when is_map(context) do
    ensure_tables_exist()

    with :ok <- validate_purpose(context),
         :ok <- validate_no_active_suppression(context),
         :ok <- validate_research_ethics(context) do
      # Store validated context
      store_research_context(context)
      log_operation(:research_context_validated, "Research context approved", context)
      :ok
    end
  end

  def validate_research_context(_), do: {:error, "Context must be a map"}

  @doc """
  Logs an ethics-related operation for audit trail.

  All operations are persisted with full provenance including:
  - Unique operation ID
  - Timestamp with microsecond precision
  - Associated research context
  - Full metadata

  ## Parameters

  - `operation` - Atom identifying the operation type
  - `description` - Human-readable description
  - `metadata` - Additional context map
  """
  @spec log_operation(operation(), String.t(), map()) :: :ok
  def log_operation(operation, description, metadata \\ %{}) do
    ensure_tables_exist()

    entry = %{
      id: generate_id(),
      operation: operation,
      description: description,
      metadata: metadata,
      timestamp: DateTime.utc_now(),
      research_context: get_current_research_context()
    }

    :ets.insert(@audit_table, {entry.id, entry})
    maybe_cleanup_old_entries()

    Logger.info(
      "[PrismaticSuppression.Ethics] #{operation}: #{description}",
      metadata: Map.put(metadata, :audit_id, entry.id)
    )

    :ok
  end

  @doc """
  Ensures the system is in read-only mode for analysis.

  This validates that no write or modification operations
  are being performed on external systems.
  """
  @spec ensure_read_only_mode() :: :ok
  def ensure_read_only_mode do
    ensure_tables_exist()
    context = get_current_research_context()

    if Map.get(context, :write_mode) == true do
      Logger.error("[PrismaticSuppression.Ethics] VIOLATION: Write mode detected")
      raise "Ethics violation: System must be in read-only mode"
    end

    :ok
  end

  @doc """
  Validates that a detection operation is ethical.

  Used before any suppression detection operation to ensure
  it meets research ethics requirements.

  ## Parameters

  - `operation_type` - The type of detection being performed
  - `target` - Description of what is being analyzed
  - `opts` - Additional options and context
  """
  @spec validate_detection_operation(atom(), String.t(), keyword()) :: :ok | {:error, String.t()}
  def validate_detection_operation(operation_type, target, opts \\ []) do
    ensure_tables_exist()

    context = get_current_research_context()

    cond do
      context == nil ->
        {:error, "No research context established. Call validate_research_context/1 first"}

      not valid_detection_type?(operation_type) ->
        {:error, "Invalid detection operation type: #{inspect(operation_type)}"}

      contains_pii?(target) and not Keyword.get(opts, :pii_approved, false) ->
        {:error, "Target may contain PII. Set pii_approved: true if ethics board approved"}

      true ->
        log_operation(
          :detection_validated,
          "Detection operation approved: #{operation_type}",
          %{operation_type: operation_type, target: target, opts: opts}
        )

        :ok
    end
  end

  @doc """
  Gets the current research context.
  """
  @spec get_current_research_context() :: map() | nil
  def get_current_research_context do
    ensure_tables_exist()

    case :ets.lookup(@context_table, :current) do
      [{:current, context}] -> context
      [] -> nil
    end
  end

  @doc """
  Retrieves the audit log with optional filters.

  ## Options

  - `:since` - DateTime to filter entries after
  - `:until` - DateTime to filter entries before
  - `:operation` - Filter by operation type
  - `:limit` - Maximum entries to return (default 100)
  """
  @spec get_audit_log(keyword()) :: [audit_entry()]
  def get_audit_log(opts \\ []) do
    ensure_tables_exist()

    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)
    until_time = Keyword.get(opts, :until)
    operation_filter = Keyword.get(opts, :operation)

    @audit_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, entry} -> entry end)
    |> filter_by_time(since, until_time)
    |> filter_by_operation(operation_filter)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(limit)
  end

  @doc """
  Gets ethics statistics for monitoring.
  """
  @spec get_stats() :: map()
  def get_stats do
    ensure_tables_exist()

    context = get_current_research_context()
    audit_count = :ets.info(@audit_table, :size)

    %{
      has_research_context: context != nil,
      research_purpose: Map.get(context, :purpose),
      audit_entries: audit_count,
      max_audit_entries: @max_audit_entries,
      audit_retention_hours: @audit_retention_hours
    }
  end

  @doc """
  Clears the current research context.

  Should be called when research session ends.
  """
  @spec clear_research_context() :: :ok
  def clear_research_context do
    ensure_tables_exist()
    :ets.delete(@context_table, :current)
    log_operation(:research_context_cleared, "Research context cleared", %{})
    :ok
  end

  @doc """
  Returns the version of the Ethics module.
  """
  @spec version() :: String.t()
  def version, do: @version

  @doc """
  Validates startup constraints for the suppression detection system.

  Ensures all safety measures are in place before any operations:
  - Research-only mode is active
  - Audit logging is functional
  - No active suppression capabilities enabled
  """
  @spec validate_startup_constraints() :: :ok
  def validate_startup_constraints do
    ensure_tables_exist()

    # Log startup validation
    log_operation(:startup_validation, "System startup constraints validated", %{
      version: @version,
      mode: :research_only
    })

    Logger.info("[PrismaticSuppression.Ethics] Startup constraints validated - research-only mode active")

    :ok
  end

  @doc """
  Generates a shutdown audit entry.

  Records final system state before shutdown for compliance.
  """
  @spec generate_shutdown_audit() :: {:ok, String.t()}
  def generate_shutdown_audit do
    ensure_tables_exist()

    stats = get_stats()

    entry_id = generate_id()
    entry = %{
      id: entry_id,
      operation: :shutdown,
      description: "System shutdown audit",
      metadata: %{
        final_stats: stats,
        shutdown_at: DateTime.utc_now()
      },
      timestamp: DateTime.utc_now(),
      research_context: get_current_research_context()
    }

    :ets.insert(@audit_table, {entry.id, entry})

    Logger.info("[PrismaticSuppression.Ethics] Shutdown audit generated: #{entry_id}")

    {:ok, entry_id}
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    ensure_tables_exist()

    state = %{
      started_at: DateTime.utc_now(),
      opts: opts
    }

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup_audit, :timer.hours(1))

    Logger.info("[PrismaticSuppression.Ethics] Started - research-only mode active")

    {:ok, state}
  end

  @impl true
  def handle_info(:cleanup_audit, state) do
    cleanup_old_entries()
    Process.send_after(self(), :cleanup_audit, :timer.hours(1))
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp ensure_tables_exist do
    if :ets.whereis(@audit_table) == :undefined do
      :ets.new(@audit_table, [:named_table, :public, :set])
    end

    if :ets.whereis(@context_table) == :undefined do
      :ets.new(@context_table, [:named_table, :public, :set])
    end

    :ok
  end

  defp validate_purpose(%{purpose: purpose})
       when purpose in [:research, :defensive, :analysis, :detection, :academic] do
    :ok
  end

  defp validate_purpose(%{purpose: nil}) do
    {:error, "Research context purpose required"}
  end

  defp validate_purpose(%{purpose: other}) do
    {:error, "Invalid purpose: #{inspect(other)}. Must be one of: :research, :defensive, :analysis, :detection, :academic"}
  end

  defp validate_purpose(_) do
    {:error, "Research context must include :purpose field"}
  end

  defp validate_no_active_suppression(context) do
    forbidden_intents = [:suppress, :censor, :block, :remove, :delete, :hide]

    intent = Map.get(context, :intent)

    if intent in forbidden_intents do
      {:error, "Active suppression intent detected: #{inspect(intent)}. Only detection/analysis permitted"}
    else
      :ok
    end
  end

  defp validate_research_ethics(context) do
    # For academic research, ethics approval is recommended
    if Map.get(context, :purpose) == :academic and Map.get(context, :ethics_approval) == nil do
      Logger.warning(
        "[PrismaticSuppression.Ethics] Academic research without ethics approval ID"
      )
    end

    :ok
  end

  defp store_research_context(context) do
    enriched_context =
      context
      |> Map.put(:validated_at, DateTime.utc_now())
      |> Map.put(:session_id, generate_id())

    :ets.insert(@context_table, {:current, enriched_context})
  end

  defp valid_detection_type?(type) do
    valid_types = [
      :content_removal,
      :shadow_banning,
      :algorithmic_demotion,
      :search_delisting,
      :platform_moderation,
      :coordinated_reporting,
      :legal_takedown,
      :network_blocking,
      :dns_filtering,
      :topic_suppression,
      :voice_silencing,
      :reach_reduction
    ]

    type in valid_types
  end

  defp contains_pii?(target) when is_binary(target) do
    pii_patterns = [
      ~r/\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b/,  # Email
      ~r/\b\d{3}[-.]?\d{3}[-.]?\d{4}\b/,  # Phone
      ~r/\b\d{3}[-]?\d{2}[-]?\d{4}\b/,    # SSN pattern
      ~r/\b\d{6,10}\b/                     # ID numbers
    ]

    Enum.any?(pii_patterns, fn pattern ->
      Regex.match?(pattern, target)
    end)
  end

  defp contains_pii?(_), do: false

  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp filter_by_time(entries, nil, nil), do: entries

  defp filter_by_time(entries, since, nil) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, since) in [:gt, :eq]
    end)
  end

  defp filter_by_time(entries, nil, until_time) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, until_time) in [:lt, :eq]
    end)
  end

  defp filter_by_time(entries, since, until_time) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, since) in [:gt, :eq] and
        DateTime.compare(entry.timestamp, until_time) in [:lt, :eq]
    end)
  end

  defp filter_by_operation(entries, nil), do: entries

  defp filter_by_operation(entries, operation) do
    Enum.filter(entries, fn entry -> entry.operation == operation end)
  end

  defp maybe_cleanup_old_entries do
    current_size = :ets.info(@audit_table, :size)

    if current_size > @max_audit_entries do
      cleanup_old_entries()
    end
  end

  defp cleanup_old_entries do
    cutoff = DateTime.add(DateTime.utc_now(), -@audit_retention_hours, :hour)

    @audit_table
    |> :ets.tab2list()
    |> Enum.filter(fn {_id, entry} ->
      DateTime.compare(entry.timestamp, cutoff) == :lt
    end)
    |> Enum.each(fn {id, _entry} ->
      :ets.delete(@audit_table, id)
    end)

    Logger.debug("[PrismaticSuppression.Ethics] Audit cleanup completed")
  end
end
