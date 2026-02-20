defmodule AppAiDrift.Governance.AlertRouter do
  @moduledoc """
  Role-Based Alert Routing System for AI Drift Governance.

  Routes governance alerts to appropriate stakeholders based on roles,
  responsibilities, and escalation policies. Ensures the right people
  receive the right information at the right time.

  ## Routing Features

  - Role-based distribution
  - Priority-based escalation
  - Alert aggregation and batching
  - Delivery channel selection
  - Acknowledgment tracking

  ## Governance Compliance

  This module ensures:
  - Appropriate stakeholder notification
  - Audit trail of notifications
  - Escalation for critical issues
  - Non-intrusive alert delivery
  """

  use GenServer
  require Logger

  @type role ::
          :executive
          | :compliance_officer
          | :risk_manager
          | :technical_lead
          | :data_scientist
          | :auditor
          | :operations

  @type alert :: %{
          id: String.t(),
          type: atom(),
          severity: :critical | :high | :medium | :low,
          title: String.t(),
          content: String.t(),
          system_id: String.t(),
          created_at: DateTime.t(),
          metadata: map()
        }

  @type routing_rule :: %{
          id: String.t(),
          role: role(),
          conditions: list(map()),
          channels: list(channel()),
          escalation_policy: escalation_policy(),
          active: boolean()
        }

  @type channel ::
          {:email, String.t()}
          | {:webhook, String.t()}
          | {:slack, String.t()}
          | {:dashboard, nil}

  @type escalation_policy :: %{
          timeout_minutes: integer(),
          escalate_to: role() | nil,
          max_escalations: integer()
        }

  @type delivery :: %{
          alert_id: String.t(),
          recipient_role: role(),
          channel: channel(),
          delivered_at: DateTime.t() | nil,
          acknowledged_at: DateTime.t() | nil,
          status: :pending | :delivered | :failed | :acknowledged
        }

  @type state :: %{
          routing_rules: list(routing_rule()),
          role_registry: %{role() => role_config()},
          pending_alerts: list(alert()),
          delivery_log: list(delivery()),
          escalation_queue: list(map()),
          config: map()
        }

  @type role_config :: %{
          name: String.t(),
          description: String.t(),
          contacts: list(map()),
          preferences: map(),
          active: boolean()
        }

  # Client API

  @doc """
  Starts the Alert Router GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Routes an alert to appropriate recipients.

  ## Examples

      iex> route_alert(%{
      ...>   type: :drift_detected,
      ...>   severity: :high,
      ...>   title: "Significant drift in Model A"
      ...> })
      {:ok, %{routed_to: [:risk_manager, :technical_lead]}}
  """
  @spec route_alert(map()) :: {:ok, map()} | {:error, term()}
  def route_alert(alert_data) do
    GenServer.call(__MODULE__, {:route_alert, alert_data})
  end

  @doc """
  Acknowledges an alert delivery.
  """
  @spec acknowledge_alert(String.t(), role()) :: :ok | {:error, term()}
  def acknowledge_alert(alert_id, role) do
    GenServer.call(__MODULE__, {:acknowledge_alert, alert_id, role})
  end

  @doc """
  Registers or updates a role configuration.
  """
  @spec configure_role(role(), role_config()) :: :ok
  def configure_role(role, config) do
    GenServer.cast(__MODULE__, {:configure_role, role, config})
  end

  @doc """
  Adds or updates a routing rule.
  """
  @spec add_routing_rule(routing_rule()) :: :ok
  def add_routing_rule(rule) do
    GenServer.cast(__MODULE__, {:add_routing_rule, rule})
  end

  @doc """
  Retrieves routing statistics.
  """
  @spec get_routing_statistics() :: {:ok, map()}
  def get_routing_statistics do
    GenServer.call(__MODULE__, :get_routing_statistics)
  end

  @doc """
  Processes escalations for unacknowledged alerts.
  """
  @spec process_escalations() :: {:ok, integer()}
  def process_escalations do
    GenServer.call(__MODULE__, :process_escalations)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      routing_rules: load_default_routing_rules(),
      role_registry: load_default_role_registry(),
      pending_alerts: [],
      delivery_log: [],
      escalation_queue: [],
      config: %{
        max_log_size: 10_000,
        batch_window_minutes: 5,
        default_timeout_minutes: 30,
        max_retries: 3
      }
    }

    # Schedule periodic escalation processing
    schedule_escalation_check()

    {:ok, state}
  end

  @impl true
  def handle_call({:route_alert, alert_data}, _from, state) do
    alert = create_alert(alert_data)

    # Determine applicable roles based on routing rules
    applicable_roles = determine_applicable_roles(alert, state.routing_rules)

    # Create deliveries for each role
    deliveries = create_deliveries(alert, applicable_roles, state.role_registry)

    # Queue alert for delivery
    new_pending = [alert | state.pending_alerts]

    # Log deliveries
    new_delivery_log =
      (deliveries ++ state.delivery_log)
      |> Enum.take(state.config.max_log_size)

    # Add to escalation queue if needed
    escalation_entries = create_escalation_entries(alert, deliveries, state.routing_rules)
    new_escalation_queue = escalation_entries ++ state.escalation_queue

    new_state = %{
      state
      | pending_alerts: new_pending,
        delivery_log: new_delivery_log,
        escalation_queue: new_escalation_queue
    }

    # Simulate delivery (in production, would use actual delivery mechanisms)
    Enum.each(deliveries, &simulate_delivery/1)

    routed_roles = Enum.map(deliveries, & &1.recipient_role) |> Enum.uniq()

    Logger.info("[AlertRouter] Routed alert #{alert.id} to roles: #{inspect(routed_roles)}")

    {:reply, {:ok, %{alert_id: alert.id, routed_to: routed_roles}}, new_state}
  end

  @impl true
  def handle_call({:acknowledge_alert, alert_id, role}, _from, state) do
    case find_delivery(state.delivery_log, alert_id, role) do
      nil ->
        {:reply, {:error, :delivery_not_found}, state}

      delivery ->
        acknowledged_delivery = %{
          delivery
          | acknowledged_at: DateTime.utc_now(),
            status: :acknowledged
        }

        new_delivery_log = update_delivery_log(state.delivery_log, acknowledged_delivery)

        # Remove from escalation queue
        new_escalation_queue =
          Enum.filter(state.escalation_queue, fn entry ->
            not (entry.alert_id == alert_id and entry.role == role)
          end)

        new_state = %{
          state
          | delivery_log: new_delivery_log,
            escalation_queue: new_escalation_queue
        }

        Logger.info("[AlertRouter] Alert #{alert_id} acknowledged by #{role}")

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_routing_statistics, _from, state) do
    stats = %{
      total_alerts: length(state.pending_alerts),
      total_deliveries: length(state.delivery_log),
      pending_escalations: length(state.escalation_queue),
      delivery_by_status: group_deliveries_by_status(state.delivery_log),
      alerts_by_severity: group_alerts_by_severity(state.pending_alerts),
      acknowledgment_rate: calculate_acknowledgment_rate(state.delivery_log),
      average_acknowledgment_time: calculate_avg_ack_time(state.delivery_log)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:process_escalations, _from, state) do
    now = DateTime.utc_now()

    {ready_for_escalation, remaining} =
      Enum.split_with(state.escalation_queue, fn entry ->
        DateTime.diff(now, entry.created_at, :minute) >= entry.timeout_minutes
      end)

    # Process escalations
    escalation_deliveries =
      ready_for_escalation
      |> Enum.map(&create_escalation_delivery(&1, state))
      |> Enum.filter(& &1)

    # Update state
    new_delivery_log =
      (escalation_deliveries ++ state.delivery_log)
      |> Enum.take(state.config.max_log_size)

    new_state = %{
      state
      | delivery_log: new_delivery_log,
        escalation_queue: remaining
    }

    escalation_count = length(escalation_deliveries)

    if escalation_count > 0 do
      Logger.warning("[AlertRouter] Processed #{escalation_count} escalations")
    end

    {:reply, {:ok, escalation_count}, new_state}
  end

  @impl true
  def handle_cast({:configure_role, role, config}, state) do
    new_role_registry = Map.put(state.role_registry, role, config)
    {:noreply, %{state | role_registry: new_role_registry}}
  end

  @impl true
  def handle_cast({:add_routing_rule, rule}, state) do
    new_routing_rules = [rule | state.routing_rules]
    {:noreply, %{state | routing_rules: new_routing_rules}}
  end

  @impl true
  def handle_info(:check_escalations, state) do
    {:ok, _count} = process_escalations()
    schedule_escalation_check()
    {:noreply, state}
  end

  # Private Functions

  defp create_alert(alert_data) do
    %{
      id: generate_alert_id(),
      type: Map.get(alert_data, :type, :general),
      severity: Map.get(alert_data, :severity, :medium),
      title: Map.get(alert_data, :title, "Alert"),
      content: Map.get(alert_data, :content, ""),
      system_id: Map.get(alert_data, :system_id, "unknown"),
      created_at: DateTime.utc_now(),
      metadata: Map.get(alert_data, :metadata, %{})
    }
  end

  defp determine_applicable_roles(alert, routing_rules) do
    routing_rules
    |> Enum.filter(&evaluate_routing_conditions(&1, alert))
    |> Enum.map(& &1.role)
    |> Enum.uniq()
  end

  defp evaluate_routing_conditions(rule, alert) do
    rule.active && Enum.all?(rule.conditions, &evaluate_condition(&1, alert))
  end

  defp evaluate_condition(%{field: field, operator: op, value: value}, alert) do
    alert_value = Map.get(alert, field)

    case op do
      :eq -> alert_value == value
      :neq -> alert_value != value
      :in -> alert_value in value
      :gte -> alert_value >= value
      :lte -> alert_value <= value
      _ -> false
    end
  end

  defp create_deliveries(alert, roles, role_registry) do
    roles
    |> Enum.flat_map(fn role ->
      case Map.get(role_registry, role) do
        nil ->
          []

        role_config when role_config.active ->
          channels = determine_delivery_channels(alert, role, role_config)

          Enum.map(channels, fn channel ->
            %{
              alert_id: alert.id,
              recipient_role: role,
              channel: channel,
              delivered_at: nil,
              acknowledged_at: nil,
              status: :pending
            }
          end)

        _ ->
          []
      end
    end)
  end

  defp determine_delivery_channels(alert, _role, role_config) do
    # Priority-based channel selection
    severity_channels =
      case alert.severity do
        :critical ->
          [{:email, get_contact_email(role_config)}, {:webhook, get_webhook_url(role_config)}]

        :high ->
          [{:email, get_contact_email(role_config)}]

        _ ->
          [{:dashboard, nil}]
      end

    # Add role-specific preferences
    preference_channels =
      if Map.get(role_config.preferences, :always_email) do
        [{:email, get_contact_email(role_config)}]
      else
        []
      end

    (severity_channels ++ preference_channels)
    |> Enum.uniq()
    |> Enum.filter(fn
      {:email, nil} -> false
      {:webhook, nil} -> false
      _ -> true
    end)
  end

  defp get_contact_email(role_config) do
    case Enum.find(role_config.contacts, &(&1.type == :email)) do
      nil -> nil
      contact -> contact.value
    end
  end

  defp get_webhook_url(role_config) do
    case Enum.find(role_config.contacts, &(&1.type == :webhook)) do
      nil -> nil
      contact -> contact.value
    end
  end

  defp create_escalation_entries(alert, deliveries, routing_rules) do
    deliveries
    |> Enum.map(fn delivery ->
      rule = Enum.find(routing_rules, &(&1.role == delivery.recipient_role))

      if rule && rule.escalation_policy do
        %{
          alert_id: alert.id,
          role: delivery.recipient_role,
          escalate_to: rule.escalation_policy.escalate_to,
          timeout_minutes: rule.escalation_policy.timeout_minutes,
          created_at: DateTime.utc_now(),
          escalation_count: 0,
          max_escalations: rule.escalation_policy.max_escalations
        }
      else
        nil
      end
    end)
    |> Enum.filter(& &1)
  end

  defp simulate_delivery(delivery) do
    # In production, would actually send email/webhook/etc
    Logger.debug(
      "[AlertRouter] Simulated delivery to #{delivery.recipient_role} via #{elem(delivery.channel, 0)}"
    )
  end

  defp find_delivery(delivery_log, alert_id, role) do
    Enum.find(delivery_log, fn delivery ->
      delivery.alert_id == alert_id && delivery.recipient_role == role
    end)
  end

  defp update_delivery_log(delivery_log, updated_delivery) do
    Enum.map(delivery_log, fn delivery ->
      if delivery.alert_id == updated_delivery.alert_id &&
           delivery.recipient_role == updated_delivery.recipient_role do
        updated_delivery
      else
        delivery
      end
    end)
  end

  defp create_escalation_delivery(escalation_entry, state) do
    if escalation_entry.escalation_count < escalation_entry.max_escalations do
      escalate_to_role = escalation_entry.escalate_to
      role_config = Map.get(state.role_registry, escalate_to_role)

      if role_config && role_config.active do
        %{
          alert_id: escalation_entry.alert_id,
          recipient_role: escalate_to_role,
          channel: {:email, get_contact_email(role_config)},
          delivered_at: DateTime.utc_now(),
          acknowledged_at: nil,
          status: :delivered
        }
      else
        nil
      end
    else
      nil
    end
  end

  defp load_default_routing_rules do
    [
      # Executive alerts for critical issues
      %{
        id: "rule_exec_critical",
        role: :executive,
        conditions: [
          %{field: :severity, operator: :eq, value: :critical}
        ],
        channels: [:email, :webhook],
        # No escalation for executives
        escalation_policy: nil,
        active: true
      },

      # Compliance officer for regulatory issues
      %{
        id: "rule_compliance_regulatory",
        role: :compliance_officer,
        conditions: [
          %{field: :type, operator: :in, value: [:regulatory_compliance, :policy_change]}
        ],
        channels: [:email],
        escalation_policy: %{
          timeout_minutes: 30,
          escalate_to: :executive,
          max_escalations: 1
        },
        active: true
      },

      # Risk manager for high severity
      %{
        id: "rule_risk_high",
        role: :risk_manager,
        conditions: [
          %{field: :severity, operator: :in, value: [:high, :critical]}
        ],
        channels: [:email, :dashboard],
        escalation_policy: %{
          timeout_minutes: 60,
          escalate_to: :compliance_officer,
          max_escalations: 2
        },
        active: true
      },

      # Technical lead for all drift events
      %{
        id: "rule_tech_drift",
        role: :technical_lead,
        conditions: [
          %{field: :type, operator: :eq, value: :drift_detected}
        ],
        channels: [:dashboard, :slack],
        escalation_policy: %{
          timeout_minutes: 120,
          escalate_to: :risk_manager,
          max_escalations: 1
        },
        active: true
      },

      # Auditor for all events (read-only)
      %{
        id: "rule_audit_all",
        role: :auditor,
        # All events
        conditions: [],
        channels: [:dashboard],
        escalation_policy: nil,
        active: true
      }
    ]
  end

  defp load_default_role_registry do
    %{
      executive: %{
        name: "Executive Team",
        description: "C-level executives and senior leadership",
        contacts: [
          %{type: :email, value: "executive@company.com"}
        ],
        preferences: %{
          always_email: true,
          batch_low_priority: false
        },
        active: true
      },
      compliance_officer: %{
        name: "Compliance Officer",
        description: "Regulatory compliance and governance oversight",
        contacts: [
          %{type: :email, value: "compliance@company.com"},
          %{type: :webhook, value: "https://compliance.company.com/webhook"}
        ],
        preferences: %{
          always_email: true,
          include_evidence: true
        },
        active: true
      },
      risk_manager: %{
        name: "Risk Management",
        description: "Risk assessment and mitigation",
        contacts: [
          %{type: :email, value: "risk@company.com"}
        ],
        preferences: %{
          batch_low_priority: true,
          daily_digest: true
        },
        active: true
      },
      technical_lead: %{
        name: "Technical Leadership",
        description: "Technical teams and engineering leads",
        contacts: [
          %{type: :slack, value: "#ai-monitoring"},
          %{type: :email, value: "tech-lead@company.com"}
        ],
        preferences: %{
          prefer_slack: true,
          include_technical_details: true
        },
        active: true
      },
      data_scientist: %{
        name: "Data Science Team",
        description: "ML engineers and data scientists",
        contacts: [
          %{type: :email, value: "datascience@company.com"}
        ],
        preferences: %{
          batch_low_priority: true,
          include_statistical_analysis: true
        },
        active: true
      },
      auditor: %{
        name: "Audit Team",
        description: "Internal and external auditors",
        contacts: [
          %{type: :email, value: "audit@company.com"}
        ],
        preferences: %{
          read_only: true,
          complete_trail: true
        },
        active: true
      },
      operations: %{
        name: "Operations",
        description: "Operations and support teams",
        contacts: [
          %{type: :email, value: "ops@company.com"},
          %{type: :slack, value: "#ops-alerts"}
        ],
        preferences: %{
          immediate_critical: true,
          batch_others: true
        },
        active: true
      }
    }
  end

  defp generate_alert_id do
    "alert_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp group_deliveries_by_status(delivery_log) do
    delivery_log
    |> Enum.group_by(& &1.status)
    |> Enum.map(fn {status, deliveries} -> {status, length(deliveries)} end)
    |> Map.new()
  end

  defp group_alerts_by_severity(alerts) do
    alerts
    |> Enum.group_by(& &1.severity)
    |> Enum.map(fn {severity, alert_list} -> {severity, length(alert_list)} end)
    |> Map.new()
  end

  defp calculate_acknowledgment_rate([]), do: 0.0

  defp calculate_acknowledgment_rate(delivery_log) do
    acknowledged = Enum.count(delivery_log, &(&1.status == :acknowledged))
    total = length(delivery_log)
    Float.round(acknowledged / total * 100, 1)
  end

  defp calculate_avg_ack_time(delivery_log) do
    ack_times =
      delivery_log
      |> Enum.filter(&(&1.acknowledged_at && &1.delivered_at))
      |> Enum.map(fn delivery ->
        DateTime.diff(delivery.acknowledged_at, delivery.delivered_at, :minute)
      end)

    if Enum.empty?(ack_times) do
      nil
    else
      Float.round(Enum.sum(ack_times) / length(ack_times), 1)
    end
  end

  defp schedule_escalation_check do
    # Check for escalations every 5 minutes
    Process.send_after(self(), :check_escalations, 5 * 60_000)
  end
end
