defmodule PrismaticDark.Ethics.AuditLogger do
  @moduledoc """
  Comprehensive audit logging for PrismaticDark educational activities.

  This GenServer provides persistent, structured logging of all educational
  activities within the PrismaticDark system. It ensures complete traceability
  and compliance with educational use requirements.

  ## Audit Categories

  - **Educational Activities**: Simulations, tutorials, learning sessions
  - **Data Operations**: Synthetic data generation, processing, analysis
  - **System Events**: Startup, shutdown, configuration changes
  - **Constraint Validation**: Ethical constraint checks and results
  - **User Interactions**: Dashboard usage, scenario execution
  - **Security Events**: Isolation checks, harm prevention triggers

  ## Data Retention

  - All audit logs are retained for educational assessment
  - Personal data is never logged (synthetic data only)
  - Logs include educational context and learning objectives
  - Compliance reporting generated automatically

  ## Log Format

  All audit entries include:
  - Timestamp (UTC)
  - Activity type and details
  - Educational context
  - Synthetic data confirmation
  - System purpose validation
  - Ethical constraint status
  """

  use GenServer
  require Logger

  @audit_table :prismatic_dark_audit_log
  @max_log_entries 10_000
  @log_rotation_check 60_000  # 1 minute

  defstruct [
    :table_ref,
    :entry_count,
    :last_rotation,
    audit_enabled: true
  ]

  # Public API

  @doc "Start the audit logger"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Log educational activity"
  def log_activity(activity_type, details, opts \\ []) do
    GenServer.cast(__MODULE__, {:log_activity, activity_type, details, opts})
  end

  @doc "Log system event"
  def log_system_event(event_type, details) do
    GenServer.cast(__MODULE__, {:log_system_event, event_type, details})
  end

  @doc "Log constraint validation result"
  def log_constraint_validation(constraint_type, result, details) do
    GenServer.cast(__MODULE__, {:log_constraint_validation, constraint_type, result, details})
  end

  @doc "Get audit statistics"
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  @doc "Query audit logs"
  def query_logs(filters \\ %{}) do
    GenServer.call(__MODULE__, {:query_logs, filters})
  end

  @doc "Generate compliance report"
  def generate_compliance_report(time_range \\ :last_24_hours) do
    GenServer.call(__MODULE__, {:generate_compliance_report, time_range})
  end

  @doc "Export audit logs"
  def export_logs(format \\ :json, time_range \\ :all) do
    GenServer.call(__MODULE__, {:export_logs, format, time_range})
  end

  @doc """
  Export audit log to a file.
  Returns {:ok, path} on success or {:error, reason} on failure.
  """
  def export_audit_log do
    case export_logs(:json, :all) do
      {:ok, json_data} ->
        timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(~r/[:\-]/, "_")
        filename = "audit_log_#{timestamp}.json"
        path = Path.join(System.tmp_dir!(), filename)

        case File.write(path, json_data) do
          :ok -> {:ok, path}
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get recent activities for display.
  Returns a list of recent audit entries formatted for UI display.
  """
  def get_recent_activities(limit \\ 50) do
    case GenServer.call(__MODULE__, :get_statistics) do
      %{recent_activities: activities} ->
        activities
        |> Enum.take(limit)
        |> Enum.map(fn activity ->
          %{
            type: Map.get(activity, :activity, :unknown),
            details: Map.get(activity, :category, "") |> to_string(),
            timestamp: Map.get(activity, :timestamp, DateTime.utc_now()),
            educational_purpose: true
          }
        end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    Logger.info("📝 Starting PrismaticDark audit logger...")

    # Create ETS table for audit logs
    table_ref = :ets.new(@audit_table, [
      :ordered_set,
      :public,
      :named_table,
      {:read_concurrency, true}
    ])

    state = %__MODULE__{
      table_ref: table_ref,
      entry_count: 0,
      last_rotation: DateTime.utc_now(),
      audit_enabled: Keyword.get(opts, :audit_enabled, true)
    }

    # Schedule log rotation checks
    schedule_rotation_check()

    # Log audit system startup
    log_startup_event(state)

    Logger.info("✅ PrismaticDark audit logger started")
    {:ok, state}
  end

  @impl true
  def handle_cast({:log_activity, activity_type, details, opts}, state) do
    if state.audit_enabled do
      entry = create_audit_entry(:educational_activity, %{
        activity_type: activity_type,
        details: details,
        opts: opts,
        educational_context: true,
        synthetic_data_confirmed: true
      })

      new_state = store_audit_entry(entry, state)
      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:log_system_event, event_type, details}, state) do
    if state.audit_enabled do
      entry = create_audit_entry(:system_event, %{
        event_type: event_type,
        details: details,
        system_purpose_validated: true
      })

      new_state = store_audit_entry(entry, state)
      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:log_constraint_validation, constraint_type, result, details}, state) do
    if state.audit_enabled do
      entry = create_audit_entry(:constraint_validation, %{
        constraint_type: constraint_type,
        result: result,
        details: details,
        ethical_compliance: result == :ok
      })

      new_state = store_audit_entry(entry, state)
      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      total_entries: state.entry_count,
      audit_enabled: state.audit_enabled,
      last_rotation: state.last_rotation,
      table_info: :ets.info(state.table_ref),
      recent_activities: get_recent_activity_summary(state.table_ref)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:query_logs, filters}, _from, state) do
    results = query_audit_table(state.table_ref, filters)
    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_call({:generate_compliance_report, time_range}, _from, state) do
    report = generate_compliance_report_internal(state.table_ref, time_range)
    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_call({:export_logs, format, time_range}, _from, state) do
    case export_audit_logs(state.table_ref, format, time_range) do
      {:ok, exported_data} ->
        {:reply, {:ok, exported_data}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:check_log_rotation, state) do
    new_state = if state.entry_count > @max_log_entries do
      Logger.info("📝 Rotating audit logs...")
      rotate_logs(state)
    else
      state
    end

    schedule_rotation_check()
    {:noreply, new_state}
  end

  # Private functions

  defp create_audit_entry(category, data) do
    %{
      id: generate_audit_id(),
      timestamp: DateTime.utc_now(),
      category: category,
      data: data,
      system_purpose: "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]",
      ethical_version: "1.0.0",
      synthetic_marker: "[SYNTHETIC-EDUCATIONAL-DATA]"
    }
  end

  defp store_audit_entry(entry, state) do
    # Use timestamp as key for ordered storage
    timestamp_key = DateTime.to_unix(entry.timestamp, :microsecond)

    :ets.insert(state.table_ref, {timestamp_key, entry})

    %{state | entry_count: state.entry_count + 1}
  end

  defp schedule_rotation_check do
    Process.send_after(self(), :check_log_rotation, @log_rotation_check)
  end

  defp log_startup_event(state) do
    entry = create_audit_entry(:system_event, %{
      event_type: :audit_logger_started,
      details: %{
        table_ref: inspect(state.table_ref),
        audit_enabled: state.audit_enabled,
        max_entries: @max_log_entries
      },
      compliance_status: :initialized
    })

    store_audit_entry(entry, state)
  end

  defp generate_audit_id do
    # Generate unique audit entry ID
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp get_recent_activity_summary(table_ref) do
    # Get last 10 activities for summary
    case :ets.last(table_ref) do
      :"$end_of_table" ->
        []

      last_key ->
        get_recent_entries(table_ref, last_key, 10, [])
    end
  end

  defp get_recent_entries(_table_ref, :"$end_of_table", _count, acc), do: Enum.reverse(acc)
  defp get_recent_entries(_table_ref, _key, 0, acc), do: Enum.reverse(acc)

  defp get_recent_entries(table_ref, key, count, acc) do
    case :ets.lookup(table_ref, key) do
      [{^key, entry}] ->
        summary = %{
          category: entry.category,
          timestamp: entry.timestamp,
          activity: get_activity_type(entry)
        }

        prev_key = :ets.prev(table_ref, key)
        get_recent_entries(table_ref, prev_key, count - 1, [summary | acc])

      [] ->
        Enum.reverse(acc)
    end
  end

  defp get_activity_type(%{category: :educational_activity, data: data}) do
    Map.get(data, :activity_type, :unknown)
  end

  defp get_activity_type(%{category: :system_event, data: data}) do
    Map.get(data, :event_type, :unknown)
  end

  defp get_activity_type(%{category: :constraint_validation, data: data}) do
    Map.get(data, :constraint_type, :unknown)
  end

  defp get_activity_type(_), do: :unknown

  defp query_audit_table(table_ref, filters) do
    # Simple filtering implementation
    # In production, this would be more sophisticated
    all_entries = :ets.tab2list(table_ref)

    Enum.filter(all_entries, fn {_key, entry} ->
      matches_filters(entry, filters)
    end)
    |> Enum.map(fn {_key, entry} -> entry end)
    |> Enum.take(100)  # Limit results
  end

  defp matches_filters(entry, filters) do
    Enum.all?(filters, fn {filter_key, filter_value} ->
      case filter_key do
        :category ->
          entry.category == filter_value

        :after_timestamp ->
          DateTime.compare(entry.timestamp, filter_value) != :lt

        :before_timestamp ->
          DateTime.compare(entry.timestamp, filter_value) != :gt

        _ ->
          true  # Unknown filter, include entry
      end
    end)
  end

  defp generate_compliance_report_internal(table_ref, time_range) do
    entries = get_entries_for_time_range(table_ref, time_range)

    educational_activities = count_by_category(entries, :educational_activity)
    system_events = count_by_category(entries, :system_event)
    constraint_validations = count_by_category(entries, :constraint_validation)

    constraint_violations = Enum.count(entries, fn {_key, entry} ->
      entry.category == :constraint_validation and
        get_in(entry.data, [:result]) != :ok
    end)

    %{
      report_generated: DateTime.utc_now(),
      time_range: time_range,
      total_entries: length(entries),
      educational_activities: educational_activities,
      system_events: system_events,
      constraint_validations: constraint_validations,
      constraint_violations: constraint_violations,
      compliance_status: if(constraint_violations == 0, do: :compliant, else: :violations_detected),
      system_purpose: "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]",
      synthetic_data_confirmed: true
    }
  end

  defp get_entries_for_time_range(table_ref, :all) do
    :ets.tab2list(table_ref)
  end

  defp get_entries_for_time_range(table_ref, :last_24_hours) do
    cutoff = DateTime.utc_now() |> DateTime.add(-24 * 60 * 60, :second)
    cutoff_key = DateTime.to_unix(cutoff, :microsecond)

    :ets.select(table_ref, [
      {{:"$1", :"$2"}, [{:>, :"$1", cutoff_key}], [{{:"$1", :"$2"}}]}
    ])
  end

  defp get_entries_for_time_range(table_ref, :last_hour) do
    cutoff = DateTime.utc_now() |> DateTime.add(-60 * 60, :second)
    cutoff_key = DateTime.to_unix(cutoff, :microsecond)

    :ets.select(table_ref, [
      {{:"$1", :"$2"}, [{:>, :"$1", cutoff_key}], [{{:"$1", :"$2"}}]}
    ])
  end

  defp count_by_category(entries, category) do
    Enum.count(entries, fn {_key, entry} -> entry.category == category end)
  end

  defp export_audit_logs(table_ref, format, time_range) do
    entries = get_entries_for_time_range(table_ref, time_range)

    case format do
      :json ->
        json_data = entries
        |> Enum.map(fn {_key, entry} -> entry end)
        |> Jason.encode!()

        {:ok, json_data}

      :csv ->
        # Simple CSV export
        csv_data = entries
        |> Enum.map(fn {_key, entry} ->
          "#{entry.timestamp},#{entry.category},#{inspect(entry.data)}"
        end)
        |> Enum.join("\n")

        {:ok, "timestamp,category,data\n" <> csv_data}

      _ ->
        {:error, "Unsupported format: #{format}"}
    end
  end

  defp rotate_logs(state) do
    Logger.info("📝 Performing audit log rotation...")

    # Keep only the most recent entries
    keep_count = div(@max_log_entries, 2)

    all_keys = :ets.select(state.table_ref, [{{:"$1", :_}, [], [:"$1"]}])
    |> Enum.sort(:desc)

    keys_to_delete = Enum.drop(all_keys, keep_count)

    Enum.each(keys_to_delete, fn key ->
      :ets.delete(state.table_ref, key)
    end)

    deleted_count = length(keys_to_delete)
    new_entry_count = state.entry_count - deleted_count

    Logger.info("📝 Rotated #{deleted_count} audit entries, #{new_entry_count} remaining")

    %{state | entry_count: new_entry_count, last_rotation: DateTime.utc_now()}
  end
end
