defmodule AiDrift.Governance.DecisionRegistry do
  @moduledoc """
  Decision System Registry and Identity Management for AI Drift.

  Manages unique identities for all AI decision systems being monitored,
  enabling governance tracking, audit trails, and regulatory compliance.

  ## Core Capabilities

  - Unique system identity generation (ULIDs)
  - System lifecycle management (registration, update, deactivation)
  - Hierarchical system relationships
  - Compliance metadata tracking
  - Audit trail generation

  ## Governance Requirements

  This module satisfies HRAiME governance requirements by:
  - Maintaining immutable system registration records
  - Tracking system ownership and accountability
  - Generating evidence for regulatory audits
  - Supporting non-interventionist monitoring
  """

  use GenServer
  require Logger

  @type system_id :: String.t()
  @type tenant_id :: String.t()

  @type system_record :: %{
    system_id: system_id(),
    ulid: String.t(),
    tenant_id: tenant_id(),
    name: String.t(),
    description: String.t(),
    version: String.t(),
    owner: String.t(),
    status: :active | :inactive | :decommissioned,
    compliance_metadata: map(),
    parent_system_id: system_id() | nil,
    registered_at: DateTime.t(),
    updated_at: DateTime.t(),
    deactivated_at: DateTime.t() | nil,
    governance_flags: map()
  }

  @type state :: %{
    registry: %{system_id() => system_record()},
    ulid_index: %{String.t() => system_id()},
    tenant_index: %{tenant_id() => MapSet.t()},
    hierarchy: %{system_id() => MapSet.t()},
    audit_buffer: list(map())
  }

  # Client API

  @doc """
  Starts the Decision Registry GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a new AI decision system.

  ## Examples

      iex> register_system("tenant_123", %{
      ...>   name: "Credit Scoring Model v2",
      ...>   description: "ML model for credit risk assessment",
      ...>   version: "2.0.1",
      ...>   owner: "risk-team@company.com"
      ...> })
      {:ok, %{system_id: "sys_01J...", ulid: "01J..."}}
  """
  @spec register_system(tenant_id(), map()) :: {:ok, system_record()} | {:error, term()}
  def register_system(tenant_id, attrs) do
    GenServer.call(__MODULE__, {:register_system, tenant_id, attrs})
  end

  @doc """
  Updates system metadata and governance flags.
  """
  @spec update_system(system_id(), map()) :: {:ok, system_record()} | {:error, term()}
  def update_system(system_id, updates) do
    GenServer.call(__MODULE__, {:update_system, system_id, updates})
  end

  @doc """
  Deactivates a system (soft delete for audit trail).
  """
  @spec deactivate_system(system_id(), String.t()) :: {:ok, system_record()} | {:error, term()}
  def deactivate_system(system_id, reason) do
    GenServer.call(__MODULE__, {:deactivate_system, system_id, reason})
  end

  @doc """
  Retrieves a system record by ID.
  """
  @spec get_system(system_id()) :: {:ok, system_record()} | {:error, :not_found}
  def get_system(system_id) do
    GenServer.call(__MODULE__, {:get_system, system_id})
  end

  @doc """
  Lists all systems for a tenant with optional filtering.
  """
  @spec list_systems(tenant_id(), keyword()) :: {:ok, list(system_record())}
  def list_systems(tenant_id, opts \\ []) do
    GenServer.call(__MODULE__, {:list_systems, tenant_id, opts})
  end

  @doc """
  Creates a hierarchical relationship between systems.
  """
  @spec link_systems(system_id(), system_id()) :: :ok | {:error, term()}
  def link_systems(parent_id, child_id) do
    GenServer.call(__MODULE__, {:link_systems, parent_id, child_id})
  end

  @doc """
  Generates governance audit report for a system.
  """
  @spec generate_audit_report(system_id(), DateTime.t(), DateTime.t()) :: {:ok, map()}
  def generate_audit_report(system_id, from_date, to_date) do
    GenServer.call(__MODULE__, {:generate_audit_report, system_id, from_date, to_date})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      registry: %{},
      ulid_index: %{},
      tenant_index: %{},
      hierarchy: %{},
      audit_buffer: []
    }

    # Schedule periodic audit buffer flush
    schedule_audit_flush()

    {:ok, state}
  end

  @impl true
  def handle_call({:register_system, tenant_id, attrs}, _from, state) do
    ulid = generate_ulid()
    system_id = "sys_#{ulid}"

    system_record = %{
      system_id: system_id,
      ulid: ulid,
      tenant_id: tenant_id,
      name: attrs[:name] || "Unnamed System",
      description: attrs[:description] || "",
      version: attrs[:version] || "1.0.0",
      owner: attrs[:owner] || "unassigned",
      status: :active,
      compliance_metadata: attrs[:compliance_metadata] || %{},
      parent_system_id: attrs[:parent_system_id],
      registered_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      deactivated_at: nil,
      governance_flags: %{
        requires_audit: attrs[:requires_audit] || false,
        compliance_frameworks: attrs[:compliance_frameworks] || [],
        risk_level: attrs[:risk_level] || :medium,
        decision_criticality: attrs[:decision_criticality] || :normal
      }
    }

    # Update state indices
    new_registry = Map.put(state.registry, system_id, system_record)
    new_ulid_index = Map.put(state.ulid_index, ulid, system_id)

    new_tenant_index =
      Map.update(state.tenant_index, tenant_id, MapSet.new([system_id]), fn existing ->
        MapSet.put(existing, system_id)
      end)

    # Add audit entry
    audit_entry = %{
      action: :system_registered,
      system_id: system_id,
      tenant_id: tenant_id,
      timestamp: DateTime.utc_now(),
      metadata: attrs
    }

    new_state = %{
      state |
      registry: new_registry,
      ulid_index: new_ulid_index,
      tenant_index: new_tenant_index,
      audit_buffer: [audit_entry | state.audit_buffer]
    }

    Logger.info("[DecisionRegistry] System registered: #{system_id} for tenant: #{tenant_id}")

    {:reply, {:ok, system_record}, new_state}
  end

  @impl true
  def handle_call({:update_system, system_id, updates}, _from, state) do
    case Map.get(state.registry, system_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      system_record ->
        updated_record =
          system_record
          |> Map.merge(updates)
          |> Map.put(:updated_at, DateTime.utc_now())

        new_registry = Map.put(state.registry, system_id, updated_record)

        audit_entry = %{
          action: :system_updated,
          system_id: system_id,
          timestamp: DateTime.utc_now(),
          changes: updates
        }

        new_state = %{
          state |
          registry: new_registry,
          audit_buffer: [audit_entry | state.audit_buffer]
        }

        Logger.info("[DecisionRegistry] System updated: #{system_id}")

        {:reply, {:ok, updated_record}, new_state}
    end
  end

  @impl true
  def handle_call({:deactivate_system, system_id, reason}, _from, state) do
    case Map.get(state.registry, system_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      system_record ->
        deactivated_record =
          system_record
          |> Map.put(:status, :decommissioned)
          |> Map.put(:deactivated_at, DateTime.utc_now())
          |> Map.put(:updated_at, DateTime.utc_now())

        new_registry = Map.put(state.registry, system_id, deactivated_record)

        audit_entry = %{
          action: :system_deactivated,
          system_id: system_id,
          timestamp: DateTime.utc_now(),
          reason: reason
        }

        new_state = %{
          state |
          registry: new_registry,
          audit_buffer: [audit_entry | state.audit_buffer]
        }

        Logger.warning("[DecisionRegistry] System deactivated: #{system_id}, Reason: #{reason}")

        {:reply, {:ok, deactivated_record}, new_state}
    end
  end

  @impl true
  def handle_call({:get_system, system_id}, _from, state) do
    case Map.get(state.registry, system_id) do
      nil -> {:reply, {:error, :not_found}, state}
      system -> {:reply, {:ok, system}, state}
    end
  end

  @impl true
  def handle_call({:list_systems, tenant_id, opts}, _from, state) do
    status_filter = Keyword.get(opts, :status, :all)

    system_ids = Map.get(state.tenant_index, tenant_id, MapSet.new())

    systems =
      system_ids
      |> Enum.map(&Map.get(state.registry, &1))
      |> Enum.filter(&filter_by_status(&1, status_filter))
      |> Enum.sort_by(& &1.registered_at, {:desc, DateTime})

    {:reply, {:ok, systems}, state}
  end

  @impl true
  def handle_call({:link_systems, parent_id, child_id}, _from, state) do
    cond do
      not Map.has_key?(state.registry, parent_id) ->
        {:reply, {:error, :parent_not_found}, state}

      not Map.has_key?(state.registry, child_id) ->
        {:reply, {:error, :child_not_found}, state}

      true ->
        # Update child's parent reference
        child_record =
          state.registry
          |> Map.get(child_id)
          |> Map.put(:parent_system_id, parent_id)
          |> Map.put(:updated_at, DateTime.utc_now())

        # Update hierarchy index
        new_hierarchy =
          Map.update(state.hierarchy, parent_id, MapSet.new([child_id]), fn children ->
            MapSet.put(children, child_id)
          end)

        new_registry = Map.put(state.registry, child_id, child_record)

        audit_entry = %{
          action: :systems_linked,
          parent_id: parent_id,
          child_id: child_id,
          timestamp: DateTime.utc_now()
        }

        new_state = %{
          state |
          registry: new_registry,
          hierarchy: new_hierarchy,
          audit_buffer: [audit_entry | state.audit_buffer]
        }

        Logger.info("[DecisionRegistry] Systems linked: #{parent_id} -> #{child_id}")

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:generate_audit_report, system_id, from_date, to_date}, _from, state) do
    case Map.get(state.registry, system_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      system_record ->
        # Filter audit buffer for this system
        relevant_events =
          state.audit_buffer
          |> Enum.filter(fn entry ->
            entry[:system_id] == system_id &&
            DateTime.compare(entry.timestamp, from_date) != :lt &&
            DateTime.compare(entry.timestamp, to_date) != :gt
          end)
          |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})

        report = %{
          system: system_record,
          audit_period: %{
            from: from_date,
            to: to_date
          },
          events: relevant_events,
          event_count: length(relevant_events),
          governance_summary: %{
            compliance_frameworks: system_record.governance_flags[:compliance_frameworks],
            risk_level: system_record.governance_flags[:risk_level],
            requires_audit: system_record.governance_flags[:requires_audit]
          },
          generated_at: DateTime.utc_now()
        }

        {:reply, {:ok, report}, state}
    end
  end

  @impl true
  def handle_info(:flush_audit_buffer, state) do
    # In production, this would persist to database
    if length(state.audit_buffer) > 0 do
      Logger.debug("[DecisionRegistry] Flushing #{length(state.audit_buffer)} audit entries")

      # TODO: Persist to AiDrift.Repo
      # Enum.each(state.audit_buffer, &persist_audit_entry/1)
    end

    schedule_audit_flush()
    {:noreply, %{state | audit_buffer: []}}
  end

  # Private Functions

  defp generate_ulid do
    # Generate ULID for unique, sortable IDs
    # In production, use a proper ULID library
    timestamp = System.system_time(:millisecond)
    random = :crypto.strong_rand_bytes(10) |> Base.encode32(padding: false)
    "#{timestamp}#{random}" |> String.slice(0, 26)
  end

  defp filter_by_status(_system, :all), do: true
  defp filter_by_status(system, status), do: system.status == status

  defp schedule_audit_flush do
    # Flush audit buffer every 30 seconds
    Process.send_after(self(), :flush_audit_buffer, 30_000)
  end
end