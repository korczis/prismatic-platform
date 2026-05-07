defmodule PrismaticHealth.IncidentManager do
  @moduledoc """
  Production-grade incident management and alert coordination.

  Provides comprehensive incident lifecycle management including:
  - Alert correlation and deduplication
  - Escalation policies with time-based escalation
  - Incident tracking with unique IDs and state management
  - Recovery notifications and automated closure
  - Integration with external alerting services

  ## Architecture

  The incident manager operates as a stateful GenServer that:
  1. Receives alerts from various monitoring sources
  2. Correlates related alerts to prevent spam
  3. Creates incidents and manages their lifecycle
  4. Escalates incidents based on severity and time
  5. Coordinates with external alerting services
  6. Tracks resolution and recovery

  ## Alert Levels

  | Level | Escalation Time | Response SLA | Actions |
  |-------|----------------|--------------|---------|
  | :info | No escalation | No SLA | Log only |
  | :warning | 30 minutes | 30 minutes | Auto-recovery attempt |
  | :critical | 5 minutes | 5 minutes | Immediate escalation |
  | :emergency | 1 minute | 1 minute | Executive escalation |

  ## Usage

      # Create an incident
      {:ok, incident_id} = IncidentManager.create_incident(%{
        level: :critical,
        title: "Database connection failure",
        description: "Primary database unreachable",
        source: "database_monitor",
        metadata: %{database: "primary", host: "db1.prod"}
      })

      # Update incident status
      IncidentManager.update_incident(incident_id, :investigating)

      # Close incident
      IncidentManager.close_incident(incident_id, "Database recovered after restart")
  """

  use GenServer

  alias PrismaticHealth.AlertChannels

  require Logger

  @type alert_level :: :info | :warning | :critical | :emergency
  @type incident_status :: :open | :investigating | :resolved | :closed
  @type escalation_policy :: %{
          level: alert_level(),
          escalation_time_minutes: non_neg_integer(),
          channels: [atom()],
          assignees: [String.t()]
        }

  @type incident :: %{
          id: String.t(),
          level: alert_level(),
          status: incident_status(),
          title: String.t(),
          description: String.t(),
          source: String.t(),
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          assigned_to: String.t() | nil,
          resolution: String.t() | nil,
          escalated_at: DateTime.t() | nil,
          closed_at: DateTime.t() | nil,
          correlation_key: String.t() | nil
        }

  # Default escalation policies aligned with NO MERCY standards
  @default_escalation_policies [
    %{
      level: :info,
      # No escalation
      escalation_time_minutes: nil,
      channels: [:slack],
      assignees: []
    },
    %{
      level: :warning,
      escalation_time_minutes: 30,
      channels: [:slack, :email],
      assignees: ["oncall-engineer"]
    },
    %{
      level: :critical,
      escalation_time_minutes: 5,
      channels: [:slack, :email, :pagerduty],
      assignees: ["oncall-engineer", "team-lead"]
    },
    %{
      level: :emergency,
      escalation_time_minutes: 1,
      channels: [:slack, :email, :pagerduty, :sms],
      assignees: ["oncall-engineer", "team-lead", "engineering-manager", "cto"]
    }
  ]

  @correlation_window_minutes 10
  @cleanup_interval_hours 24

  defstruct [
    :incidents,
    :escalation_policies,
    :alert_correlations,
    :escalation_timers,
    :correlation_cache,
    :stats
  ]

  @type t :: %__MODULE__{
          incidents: %{optional(String.t()) => incident()},
          escalation_policies: %{optional(alert_level()) => escalation_policy()},
          alert_correlations: %{optional(String.t()) => map()},
          escalation_timers: %{optional(String.t()) => reference()},
          correlation_cache: %{optional(String.t()) => map()},
          stats: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the incident manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new incident from an alert.
  """
  @spec create_incident(map()) :: {:ok, String.t()} | {:error, term()}
  def create_incident(alert_data) do
    GenServer.call(__MODULE__, {:create_incident, alert_data}, 5_000)
  end

  @doc """
  Update incident status.
  """
  @spec update_incident(String.t(), incident_status(), map()) :: :ok | {:error, term()}
  def update_incident(incident_id, status, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:update_incident, incident_id, status, metadata}, 5_000)
  end

  @doc """
  Close an incident with resolution details.
  """
  @spec close_incident(String.t(), String.t()) :: :ok | {:error, term()}
  def close_incident(incident_id, resolution) do
    GenServer.call(__MODULE__, {:close_incident, incident_id, resolution}, 5_000)
  end

  @doc """
  Get current incident by ID.
  """
  @spec get_incident(String.t()) :: {:ok, incident()} | {:error, :not_found}
  def get_incident(incident_id) do
    GenServer.call(__MODULE__, {:get_incident, incident_id}, 5_000)
  end

  @doc """
  List all active incidents.
  """
  @spec list_active_incidents() :: [incident()]
  def list_active_incidents do
    GenServer.call(__MODULE__, :list_active_incidents, 5_000)
  end

  @doc """
  List incidents with filtering options.
  """
  @spec list_incidents(keyword()) :: [incident()]
  def list_incidents(filters \\ []) do
    GenServer.call(__MODULE__, {:list_incidents, filters}, 5_000)
  end

  @doc """
  Get incident statistics.
  """
  @spec get_incident_stats() :: map()
  def get_incident_stats do
    GenServer.call(__MODULE__, :get_incident_stats, 5_000)
  end

  @doc """
  Configure escalation policies.
  """
  @spec configure_escalation_policies([escalation_policy()]) :: :ok
  def configure_escalation_policies(policies) do
    GenServer.call(__MODULE__, {:configure_escalation_policies, policies}, 5_000)
  end

  @doc """
  Manually escalate an incident.
  """
  @spec escalate_incident(String.t(), String.t()) :: :ok | {:error, term()}
  def escalate_incident(incident_id, reason) do
    GenServer.call(__MODULE__, {:escalate_incident, incident_id, reason}, 5_000)
  end

  @doc """
  Assign an incident to a specific person.
  """
  @spec assign_incident(String.t(), String.t()) :: :ok | {:error, term()}
  def assign_incident(incident_id, assignee) do
    GenServer.call(__MODULE__, {:assign_incident, incident_id, assignee}, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    escalation_policies = Keyword.get(opts, :escalation_policies, @default_escalation_policies)

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %__MODULE__{
      incidents: %{},
      escalation_policies: index_policies_by_level(escalation_policies),
      alert_correlations: %{},
      escalation_timers: %{},
      correlation_cache: %{},
      stats: initialize_stats()
    }

    Logger.info("[IncidentManager] Started with #{length(escalation_policies)} escalation policies")

    {:ok, state}
  end

  @impl true
  def handle_call({:create_incident, alert_data}, _from, state) do
    case process_alert_for_incident(alert_data, state) do
      {:new_incident, incident, new_state} ->
        # Fire initial alerts
        fire_incident_alerts(incident, new_state.escalation_policies)

        # Schedule escalation if applicable
        new_state_with_timer = schedule_escalation(incident, new_state)

        {:reply, {:ok, incident.id}, new_state_with_timer}

      {:correlated, incident_id, new_state} ->
        Logger.info("[IncidentManager] Alert correlated to existing incident #{incident_id}")
        {:reply, {:ok, incident_id}, new_state}

      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  def handle_call({:update_incident, incident_id, status, metadata}, _from, state) do
    case Map.get(state.incidents, incident_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      incident ->
        updated_incident = %{
          incident
          | status: status,
            updated_at: DateTime.utc_now(),
            metadata: Map.merge(incident.metadata, metadata)
        }

        new_incidents = Map.put(state.incidents, incident_id, updated_incident)
        new_state = %{state | incidents: new_incidents}

        # Send status update notifications
        send_status_update_notifications(updated_incident, state.escalation_policies)

        # Update statistics
        new_stats =
          update_stats(state.stats, :incident_updated, %{
            status: status,
            level: incident.level
          })

        final_state = %{new_state | stats: new_stats}

        Logger.info("[IncidentManager] Incident #{incident_id} updated to #{status}")

        {:reply, :ok, final_state}
    end
  end

  def handle_call({:close_incident, incident_id, resolution}, _from, state) do
    case Map.get(state.incidents, incident_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      incident ->
        closed_incident = %{
          incident
          | status: :closed,
            resolution: resolution,
            closed_at: DateTime.utc_now(),
            updated_at: DateTime.utc_now()
        }

        new_incidents = Map.put(state.incidents, incident_id, closed_incident)

        # Cancel escalation timer if exists
        new_timers = cancel_escalation_timer(incident_id, state.escalation_timers)

        # Send closure notifications
        send_closure_notifications(closed_incident, state.escalation_policies)

        # Update statistics
        resolution_time = DateTime.diff(closed_incident.closed_at, incident.created_at, :second)

        new_stats =
          update_stats(state.stats, :incident_closed, %{
            level: incident.level,
            resolution_time_seconds: resolution_time
          })

        final_state = %{state | incidents: new_incidents, escalation_timers: new_timers, stats: new_stats}

        Logger.info("[IncidentManager] Incident #{incident_id} closed: #{resolution}")

        {:reply, :ok, final_state}
    end
  end

  def handle_call({:get_incident, incident_id}, _from, state) do
    case Map.get(state.incidents, incident_id) do
      nil -> {:reply, {:error, :not_found}, state}
      incident -> {:reply, {:ok, incident}, state}
    end
  end

  def handle_call(:list_active_incidents, _from, state) do
    active_incidents =
      state.incidents
      |> Enum.filter(fn {_id, incident} ->
        incident.status in [:open, :investigating]
      end)
      |> Enum.map(fn {_id, incident} -> incident end)
      |> Enum.sort_by(& &1.created_at, DateTime)

    {:reply, active_incidents, state}
  end

  def handle_call({:list_incidents, filters}, _from, state) do
    incidents = apply_incident_filters(state.incidents, filters)
    {:reply, incidents, state}
  end

  def handle_call(:get_incident_stats, _from, state) do
    {:reply, state.stats, state}
  end

  def handle_call({:configure_escalation_policies, policies}, _from, state) do
    indexed_policies = index_policies_by_level(policies)
    new_state = %{state | escalation_policies: indexed_policies}

    Logger.info("[IncidentManager] Updated escalation policies for #{map_size(indexed_policies)} levels")

    {:reply, :ok, new_state}
  end

  def handle_call({:escalate_incident, incident_id, reason}, _from, state) do
    case Map.get(state.incidents, incident_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      incident ->
        escalated_incident = %{
          incident
          | escalated_at: DateTime.utc_now(),
            updated_at: DateTime.utc_now(),
            metadata: Map.put(incident.metadata, :manual_escalation_reason, reason)
        }

        new_incidents = Map.put(state.incidents, incident_id, escalated_incident)

        # Fire escalation alerts
        fire_escalation_alerts(escalated_incident, state.escalation_policies, reason)

        # Update statistics
        new_stats =
          update_stats(state.stats, :incident_escalated, %{
            level: incident.level,
            manual: true
          })

        final_state = %{state | incidents: new_incidents, stats: new_stats}

        Logger.warning("[IncidentManager] Incident #{incident_id} manually escalated: #{reason}")

        {:reply, :ok, final_state}
    end
  end

  def handle_call({:assign_incident, incident_id, assignee}, _from, state) do
    case Map.get(state.incidents, incident_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      incident ->
        assigned_incident = %{incident | assigned_to: assignee, updated_at: DateTime.utc_now()}

        new_incidents = Map.put(state.incidents, incident_id, assigned_incident)

        # Send assignment notifications
        send_assignment_notifications(assigned_incident, state.escalation_policies)

        final_state = %{state | incidents: new_incidents}

        Logger.info("[IncidentManager] Incident #{incident_id} assigned to #{assignee}")

        {:reply, :ok, final_state}
    end
  end

  @impl true
  def handle_info({:escalate_incident, incident_id}, state) do
    case Map.get(state.incidents, incident_id) do
      nil ->
        # Incident may have been closed
        {:noreply, state}

      %{status: status} when status in [:resolved, :closed] ->
        # Don't escalate resolved/closed incidents
        {:noreply, state}

      incident ->
        escalated_incident = %{incident | escalated_at: DateTime.utc_now(), updated_at: DateTime.utc_now()}

        new_incidents = Map.put(state.incidents, incident_id, escalated_incident)

        # Fire escalation alerts
        fire_escalation_alerts(escalated_incident, state.escalation_policies, "Automatic escalation after timeout")

        # Update statistics
        new_stats =
          update_stats(state.stats, :incident_escalated, %{
            level: incident.level,
            manual: false
          })

        final_state = %{state | incidents: new_incidents, stats: new_stats}

        Logger.warning("[IncidentManager] Incident #{incident_id} auto-escalated after timeout")

        {:noreply, final_state}
    end
  end

  def handle_info(:cleanup_old_data, state) do
    new_state = cleanup_old_incidents_and_correlations(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  # ============================================================================
  # Alert Processing and Correlation
  # ============================================================================

  defp process_alert_for_incident(alert_data, state) do
    correlation_key = generate_correlation_key(alert_data)

    case check_existing_correlation(correlation_key, state) do
      {:existing, incident_id} ->
        # Update existing incident with new alert data
        new_state = add_alert_to_correlation(correlation_key, alert_data, state)
        {:correlated, incident_id, new_state}

      :none ->
        # Create new incident
        {:ok, incident, new_state} = create_new_incident(alert_data, correlation_key, state)
        {:new_incident, incident, new_state}
    end
  rescue
    error ->
      Logger.error("[IncidentManager] Error processing alert: #{inspect(error)}")
      {:error, {:processing_error, error}, state}
  end

  defp generate_correlation_key(alert_data) do
    # Generate correlation key based on alert source, type, and key fields
    source = Map.get(alert_data, :source, "unknown")
    title = Map.get(alert_data, :title, "")
    level = Map.get(alert_data, :level, :unknown)

    # Use metadata for more specific correlation
    metadata = Map.get(alert_data, :metadata, %{})
    component = Map.get(metadata, :component, "unknown")
    metric = Map.get(metadata, :metric, "unknown")

    # Create a hash-based correlation key
    correlation_data = "#{source}:#{title}:#{level}:#{component}:#{metric}"
    :crypto.hash(:sha256, correlation_data) |> Base.encode16(case: :lower)
  end

  defp check_existing_correlation(correlation_key, state) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -@correlation_window_minutes, :minute)

    case Map.get(state.alert_correlations, correlation_key) do
      nil ->
        :none

      %{incident_id: incident_id, last_seen: last_seen} ->
        if DateTime.after?(last_seen, cutoff_time) do
          {:existing, incident_id}
        else
          :none
        end
    end
  end

  defp create_new_incident(alert_data, correlation_key, state) do
    incident_id = generate_incident_id()

    incident = %{
      id: incident_id,
      level: Map.get(alert_data, :level, :warning),
      status: :open,
      title: Map.get(alert_data, :title, "Unknown incident"),
      description: Map.get(alert_data, :description, Map.get(alert_data, :message, "")),
      source: Map.get(alert_data, :source, "unknown"),
      metadata: Map.get(alert_data, :metadata, %{}),
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      assigned_to: nil,
      resolution: nil,
      escalated_at: nil,
      closed_at: nil,
      correlation_key: correlation_key
    }

    # Add to incidents
    new_incidents = Map.put(state.incidents, incident_id, incident)

    # Add to correlations
    new_correlations =
      Map.put(state.alert_correlations, correlation_key, %{
        incident_id: incident_id,
        first_seen: DateTime.utc_now(),
        last_seen: DateTime.utc_now(),
        alert_count: 1
      })

    # Update statistics
    new_stats = update_stats(state.stats, :incident_created, %{level: incident.level})

    new_state = %{state | incidents: new_incidents, alert_correlations: new_correlations, stats: new_stats}

    {:ok, incident, new_state}
  end

  defp add_alert_to_correlation(correlation_key, _alert_data, state) do
    case Map.get(state.alert_correlations, correlation_key) do
      nil ->
        state

      correlation ->
        updated_correlation = %{correlation | last_seen: DateTime.utc_now(), alert_count: correlation.alert_count + 1}

        new_correlations = Map.put(state.alert_correlations, correlation_key, updated_correlation)
        %{state | alert_correlations: new_correlations}
    end
  end

  # ============================================================================
  # Escalation Management
  # ============================================================================

  defp schedule_escalation(incident, state) do
    case Map.get(state.escalation_policies, incident.level) do
      %{escalation_time_minutes: nil} ->
        # No escalation for this level
        state

      %{escalation_time_minutes: minutes} when is_integer(minutes) and minutes > 0 ->
        escalation_delay_ms = minutes * 60 * 1000
        timer_ref = Process.send_after(self(), {:escalate_incident, incident.id}, escalation_delay_ms)

        new_timers = Map.put(state.escalation_timers, incident.id, timer_ref)
        %{state | escalation_timers: new_timers}

      _ ->
        state
    end
  end

  defp cancel_escalation_timer(incident_id, timers) do
    case Map.get(timers, incident_id) do
      nil ->
        timers

      timer_ref ->
        Process.cancel_timer(timer_ref)
        Map.delete(timers, incident_id)
    end
  end

  # ============================================================================
  # Alert Channel Integration
  # ============================================================================

  defp fire_incident_alerts(incident, escalation_policies) do
    case Map.get(escalation_policies, incident.level) do
      nil ->
        Logger.warning("[IncidentManager] No escalation policy for level #{incident.level}")

      policy ->
        alert_data = build_incident_alert_data(incident, :created)

        Enum.each(policy.channels, fn channel ->
          case AlertChannels.send_alert(channel, alert_data) do
            :ok ->
              Logger.info("[IncidentManager] Alert sent via #{channel} for incident #{incident.id}")

            {:error, reason} ->
              Logger.error("[IncidentManager] Failed to send alert via #{channel}: #{inspect(reason)}")
          end
        end)
    end
  end

  defp fire_escalation_alerts(incident, escalation_policies, reason) do
    case Map.get(escalation_policies, incident.level) do
      nil ->
        Logger.warning("[IncidentManager] No escalation policy for level #{incident.level}")

      policy ->
        alert_data = build_incident_alert_data(incident, :escalated, %{reason: reason})

        Enum.each(policy.channels, fn channel ->
          case AlertChannels.send_alert(channel, alert_data) do
            :ok ->
              Logger.info("[IncidentManager] Escalation alert sent via #{channel} for incident #{incident.id}")

            {:error, reason} ->
              Logger.error("[IncidentManager] Failed to send escalation alert via #{channel}: #{inspect(reason)}")
          end
        end)
    end
  end

  defp send_status_update_notifications(incident, escalation_policies) do
    case Map.get(escalation_policies, incident.level) do
      nil ->
        :ok

      policy ->
        alert_data = build_incident_alert_data(incident, :status_update)

        # Only send to primary channel for status updates
        primary_channel = List.first(policy.channels)

        if primary_channel do
          case AlertChannels.send_alert(primary_channel, alert_data) do
            :ok ->
              Logger.info("[IncidentManager] Status update sent via #{primary_channel} for incident #{incident.id}")

            {:error, reason} ->
              Logger.error("[IncidentManager] Failed to send status update via #{primary_channel}: #{inspect(reason)}")
          end
        end
    end
  end

  defp send_closure_notifications(incident, escalation_policies) do
    case Map.get(escalation_policies, incident.level) do
      nil ->
        :ok

      policy ->
        alert_data = build_incident_alert_data(incident, :closed)

        Enum.each(policy.channels, fn channel ->
          case AlertChannels.send_alert(channel, alert_data) do
            :ok ->
              Logger.info("[IncidentManager] Closure notification sent via #{channel} for incident #{incident.id}")

            {:error, reason} ->
              Logger.error("[IncidentManager] Failed to send closure notification via #{channel}: #{inspect(reason)}")
          end
        end)
    end
  end

  defp send_assignment_notifications(incident, escalation_policies) do
    case Map.get(escalation_policies, incident.level) do
      nil ->
        :ok

      policy ->
        alert_data = build_incident_alert_data(incident, :assigned)

        # Send assignment notification to primary channel
        primary_channel = List.first(policy.channels)

        if primary_channel do
          case AlertChannels.send_alert(primary_channel, alert_data) do
            :ok ->
              Logger.info(
                "[IncidentManager] Assignment notification sent via #{primary_channel} for incident #{incident.id}"
              )

            {:error, reason} ->
              Logger.error(
                "[IncidentManager] Failed to send assignment notification via #{primary_channel}: #{inspect(reason)}"
              )
          end
        end
    end
  end

  defp build_incident_alert_data(incident, event_type, extra_metadata \\ %{}) do
    base_data = %{
      incident_id: incident.id,
      level: incident.level,
      title: incident.title,
      description: incident.description,
      status: incident.status,
      source: incident.source,
      created_at: incident.created_at,
      updated_at: incident.updated_at,
      assigned_to: incident.assigned_to,
      event_type: event_type
    }

    Map.merge(base_data, extra_metadata)
  end

  # ============================================================================
  # Data Management
  # ============================================================================

  defp apply_incident_filters(incidents, filters) do
    incidents
    |> Enum.map(fn {_id, incident} -> incident end)
    |> filter_by_status(Keyword.get(filters, :status))
    |> filter_by_level(Keyword.get(filters, :level))
    |> filter_by_source(Keyword.get(filters, :source))
    |> filter_by_time_range(Keyword.get(filters, :from), Keyword.get(filters, :to))
    |> sort_incidents(Keyword.get(filters, :sort_by, :created_at))
    |> limit_incidents(Keyword.get(filters, :limit))
  end

  defp filter_by_status(incidents, nil), do: incidents

  defp filter_by_status(incidents, status) when is_atom(status) do
    Enum.filter(incidents, &(&1.status == status))
  end

  defp filter_by_status(incidents, statuses) when is_list(statuses) do
    Enum.filter(incidents, &(&1.status in statuses))
  end

  defp filter_by_level(incidents, nil), do: incidents

  defp filter_by_level(incidents, level) when is_atom(level) do
    Enum.filter(incidents, &(&1.level == level))
  end

  defp filter_by_level(incidents, levels) when is_list(levels) do
    Enum.filter(incidents, &(&1.level in levels))
  end

  defp filter_by_source(incidents, nil), do: incidents

  defp filter_by_source(incidents, source) do
    Enum.filter(incidents, &(&1.source == source))
  end

  defp filter_by_time_range(incidents, nil, nil), do: incidents

  defp filter_by_time_range(incidents, from, to) do
    Enum.filter(incidents, fn incident ->
      created_time = incident.created_at

      from_check = if from, do: DateTime.compare(created_time, from) != :lt, else: true
      to_check = if to, do: DateTime.compare(created_time, to) != :gt, else: true

      from_check && to_check
    end)
  end

  defp sort_incidents(incidents, :created_at) do
    Enum.sort_by(incidents, & &1.created_at, DateTime)
  end

  defp sort_incidents(incidents, :updated_at) do
    Enum.sort_by(incidents, & &1.updated_at, DateTime)
  end

  defp sort_incidents(incidents, :level) do
    level_order = %{emergency: 0, critical: 1, warning: 2, info: 3}
    Enum.sort_by(incidents, &Map.get(level_order, &1.level, 4))
  end

  defp sort_incidents(incidents, _), do: incidents

  defp limit_incidents(incidents, nil), do: incidents

  defp limit_incidents(incidents, limit) when is_integer(limit) and limit > 0 do
    Enum.take(incidents, limit)
  end

  defp limit_incidents(incidents, _), do: incidents

  defp cleanup_old_incidents_and_correlations(state) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -@cleanup_interval_hours, :hour)

    # Clean up old closed incidents
    new_incidents =
      state.incidents
      |> Enum.filter(fn {_id, incident} ->
        case incident.status do
          :closed ->
            incident.closed_at && DateTime.after?(incident.closed_at, cutoff_time)

          _ ->
            # Keep all non-closed incidents
            true
        end
      end)
      |> Map.new()

    # Clean up old correlations
    correlation_cutoff = DateTime.add(DateTime.utc_now(), -@correlation_window_minutes, :minute)

    new_correlations =
      state.alert_correlations
      |> Enum.filter(fn {_key, correlation} ->
        DateTime.after?(correlation.last_seen, correlation_cutoff)
      end)
      |> Map.new()

    cleaned_incidents = map_size(state.incidents) - map_size(new_incidents)
    cleaned_correlations = map_size(state.alert_correlations) - map_size(new_correlations)

    if cleaned_incidents > 0 || cleaned_correlations > 0 do
      Logger.info(
        "[IncidentManager] Cleanup completed: #{cleaned_incidents} incidents, #{cleaned_correlations} correlations"
      )
    end

    %{state | incidents: new_incidents, alert_correlations: new_correlations}
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp generate_incident_id do
    prefix = "INC"
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :rand.uniform(999) |> Integer.to_string() |> String.pad_leading(3, "0")
    "#{prefix}-#{timestamp}-#{random}"
  end

  defp index_policies_by_level(policies) do
    policies
    |> Map.new(fn policy -> {policy.level, policy} end)
  end

  defp schedule_cleanup do
    cleanup_interval_ms = @cleanup_interval_hours * 60 * 60 * 1000
    Process.send_after(self(), :cleanup_old_data, cleanup_interval_ms)
  end

  defp initialize_stats do
    %{
      incidents_created: 0,
      incidents_closed: 0,
      incidents_escalated: 0,
      incidents_updated: 0,
      average_resolution_time_seconds: 0,
      resolution_times_by_level: %{
        info: [],
        warning: [],
        critical: [],
        emergency: []
      },
      escalations_by_level: %{
        info: 0,
        warning: 0,
        critical: 0,
        emergency: 0
      },
      last_updated: DateTime.utc_now()
    }
  end

  defp update_stats(stats, event_type, metadata) do
    base_stats = %{stats | last_updated: DateTime.utc_now()}

    case event_type do
      :incident_created ->
        %{base_stats | incidents_created: stats.incidents_created + 1}

      :incident_closed ->
        level = Map.get(metadata, :level, :unknown)
        resolution_time = Map.get(metadata, :resolution_time_seconds, 0)

        # Update resolution times for this level
        current_times = Map.get(stats.resolution_times_by_level, level, [])
        # Keep last 100
        new_times = [resolution_time | Enum.take(current_times, 99)]
        new_resolution_times = Map.put(stats.resolution_times_by_level, level, new_times)

        # Calculate new average
        all_times = Map.values(new_resolution_times) |> List.flatten()

        new_average =
          if all_times == [] do
            0
          else
            Enum.sum(all_times) / length(all_times)
          end

        %{
          base_stats
          | incidents_closed: stats.incidents_closed + 1,
            average_resolution_time_seconds: Float.round(new_average, 2),
            resolution_times_by_level: new_resolution_times
        }

      :incident_escalated ->
        level = Map.get(metadata, :level, :unknown)
        current_escalations = Map.get(stats.escalations_by_level, level, 0)
        new_escalations = Map.put(stats.escalations_by_level, level, current_escalations + 1)

        %{base_stats | incidents_escalated: stats.incidents_escalated + 1, escalations_by_level: new_escalations}

      :incident_updated ->
        %{base_stats | incidents_updated: stats.incidents_updated + 1}

      _ ->
        base_stats
    end
  end
end
