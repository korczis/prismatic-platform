defmodule AppAiDrift.Governance.DecisionRegistry do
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

  alias AppAiDrift.Repo
  alias AppAiDrift.Schemas.Decision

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

  @type decision_record :: %{
          id: String.t(),
          request_id: String.t(),
          model_id: String.t(),
          system_id: system_id() | nil,
          decision_type: String.t(),
          confidence_score: float(),
          risk_level: String.t(),
          compliance_status: String.t(),
          metadata: map(),
          narrative: String.t() | nil,
          audit_trail: list(map()),
          recorded_at: DateTime.t()
        }

  @type state :: %{
          registry: %{system_id() => system_record()},
          decisions: %{String.t() => decision_record()},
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

  @doc """
  Records an individual AI decision for governance tracking.

  ## Examples

      iex> record_decision(%{
      ...>   model_id: "credit-scorer-v2",
      ...>   request_id: "req_123",
      ...>   decision_type: "classification",
      ...>   confidence_score: 0.85
      ...> })
      {:ok, %{id: "dec_01J...", risk_level: "medium"}}
  """
  @spec record_decision(map()) :: {:ok, decision_record()} | {:error, term()}
  def record_decision(params) do
    GenServer.call(__MODULE__, {:record_decision, params})
  end

  @doc """
  Retrieves a specific decision by ID.
  """
  @spec get_decision(String.t()) :: {:ok, decision_record()} | {:error, :not_found | :invalid_id}
  def get_decision(decision_id) do
    GenServer.call(__MODULE__, {:get_decision, decision_id})
  end

  @doc """
  Lists decisions with optional filtering.
  """
  @spec list_decisions(map()) :: {:ok, list(decision_record())}
  def list_decisions(filters \\ %{}) do
    GenServer.call(__MODULE__, {:list_decisions, filters})
  end

  @doc """
  Lists recent decisions with limit.
  """
  @spec list_recent(integer() | map()) :: {:ok, list(decision_record())}
  def list_recent(limit_or_opts \\ 10) do
    limit =
      case limit_or_opts do
        n when is_integer(n) -> n
        %{limit: l} -> l
        %{} -> 10
      end

    GenServer.call(__MODULE__, {:list_recent, limit})
  end

  @doc """
  Retrieves metrics for decisions.
  """
  @spec get_metrics(map() | String.t()) :: {:ok, map()}
  def get_metrics(filters_or_period \\ %{}) do
    filters =
      case filters_or_period do
        period when is_binary(period) -> %{period: period}
        f when is_map(f) -> f
      end

    GenServer.call(__MODULE__, {:get_metrics, filters})
  end

  @doc """
  Adds an audit trail entry to a decision.
  """
  @spec add_audit_entry(String.t(), map()) :: :ok | {:error, term()}
  def add_audit_entry(decision_id, entry) do
    GenServer.call(__MODULE__, {:add_audit_entry, decision_id, entry})
  end

  @doc """
  Retrieves the audit trail for a decision.
  """
  @spec get_audit_trail(String.t()) :: {:ok, list(map())} | {:error, term()}
  def get_audit_trail(decision_id) do
    GenServer.call(__MODULE__, {:get_audit_trail, decision_id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      registry: %{},
      decisions: %{},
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
      name: Map.get(attrs, :name, "Unnamed System"),
      description: Map.get(attrs, :description, ""),
      version: Map.get(attrs, :version, "1.0.0"),
      owner: Map.get(attrs, :owner, "unassigned"),
      status: :active,
      compliance_metadata: Map.get(attrs, :compliance_metadata, %{}),
      parent_system_id: Map.get(attrs, :parent_system_id),
      registered_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      deactivated_at: nil,
      governance_flags: %{
        requires_audit: Map.get(attrs, :requires_audit, false),
        compliance_frameworks: Map.get(attrs, :compliance_frameworks, []),
        risk_level: Map.get(attrs, :risk_level, :medium),
        decision_criticality: Map.get(attrs, :decision_criticality, :normal)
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
      state
      | registry: new_registry,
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
          state
          | registry: new_registry,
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
          state
          | registry: new_registry,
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
          state
          | registry: new_registry,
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
            Map.get(entry, :system_id) == system_id &&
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
            compliance_frameworks:
              Map.get(system_record.governance_flags, :compliance_frameworks),
            risk_level: Map.get(system_record.governance_flags, :risk_level),
            requires_audit: Map.get(system_record.governance_flags, :requires_audit)
          },
          generated_at: DateTime.utc_now()
        }

        {:reply, {:ok, report}, state}
    end
  end

  @impl true
  def handle_call({:record_decision, params}, _from, state) do
    # Validate required fields
    with :ok <- validate_decision_params(params) do
      decision_id = "dec_#{generate_ulid()}"

      # Calculate risk level based on confidence and decision type
      risk_level =
        calculate_risk_level(Map.get(params, :confidence_score), Map.get(params, :decision_type))

      # Generate compliance narrative
      narrative = generate_decision_narrative(params)

      decision_record = %{
        id: decision_id,
        request_id: Map.get(params, :request_id, generate_ulid()),
        model_id: Map.get(params, :model_id),
        system_id: Map.get(params, :system_id),
        decision_type: Map.get(params, :decision_type),
        confidence_score: Map.get(params, :confidence_score),
        risk_level: risk_level,
        compliance_status: determine_compliance_status(params),
        metadata: Map.get(params, :metadata, %{}),
        narrative: narrative,
        audit_trail: [
          %{
            action: "decision_recorded",
            timestamp: DateTime.utc_now(),
            metadata: params
          }
        ],
        recorded_at: DateTime.utc_now()
      }

      # Persist decision to database
      db_attrs = %{
        decision_id: decision_id,
        request_id: decision_record.request_id,
        model_id: decision_record.model_id,
        system_id: decision_record.system_id,
        tenant_id: Map.get(params, :tenant_id),
        decision_type: decision_record.decision_type,
        confidence_score: decision_record.confidence_score,
        risk_level: decision_record.risk_level,
        compliance_status: decision_record.compliance_status,
        metadata: decision_record.metadata,
        narrative: decision_record.narrative,
        audit_trail: decision_record.audit_trail,
        recorded_at: decision_record.recorded_at
      }

      case Repo.insert(Decision.changeset(%Decision{}, db_attrs)) do
        {:ok, _db_decision} ->
          Logger.info("[DecisionRegistry] Decision persisted to database: #{decision_id}")

        {:error, changeset} ->
          Logger.error("[DecisionRegistry] Failed to persist decision: #{inspect(changeset)}")
      end

      new_decisions = Map.put(state.decisions, decision_id, decision_record)

      audit_entry = %{
        action: :decision_recorded,
        decision_id: decision_id,
        model_id: Map.get(params, :model_id),
        timestamp: DateTime.utc_now(),
        metadata: params
      }

      new_state = %{
        state
        | decisions: new_decisions,
          audit_buffer: [audit_entry | state.audit_buffer]
      }

      Logger.info(
        "[DecisionRegistry] Decision recorded: #{decision_id} for model: #{Map.get(params, :model_id)}"
      )

      {:reply, {:ok, decision_record}, new_state}
    else
      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_decision, decision_id}, _from, state) do
    # Validate UUID format
    if String.match?(
         decision_id,
         ~r/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i
       ) or
         String.starts_with?(decision_id, "dec_") do
      case Map.get(state.decisions, decision_id) do
        nil -> {:reply, {:error, :not_found}, state}
        decision -> {:reply, {:ok, decision}, state}
      end
    else
      {:reply, {:error, :invalid_id}, state}
    end
  end

  @impl true
  def handle_call({:list_decisions, filters}, _from, state) do
    decisions =
      state.decisions
      |> Map.values()
      |> filter_decisions(filters)
      |> Enum.sort_by(& &1.recorded_at, {:desc, DateTime})

    limit = Map.get(filters, :limit)
    decisions = if limit, do: Enum.take(decisions, limit), else: decisions

    {:reply, {:ok, decisions}, state}
  end

  @impl true
  def handle_call({:list_recent, limit}, _from, state) do
    decisions =
      state.decisions
      |> Map.values()
      |> Enum.sort_by(& &1.recorded_at, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, decisions}, state}
  end

  @impl true
  def handle_call({:get_metrics, filters}, _from, state) do
    decisions =
      state.decisions
      |> Map.values()
      |> filter_decisions(filters)

    metrics = %{
      total_decisions: length(decisions),
      risk_distribution: calculate_risk_distribution(decisions),
      average_confidence: calculate_average_confidence(decisions),
      decision_types: group_by_decision_type(decisions),
      compliance_rate: calculate_compliance_rate(decisions),
      generated_at: DateTime.utc_now()
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call({:add_audit_entry, decision_id, entry}, _from, state) do
    case Map.get(state.decisions, decision_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      decision ->
        audit_entry =
          Map.merge(entry, %{
            timestamp: DateTime.utc_now()
          })

        updated_decision =
          Map.update!(decision, :audit_trail, fn trail ->
            trail ++ [audit_entry]
          end)

        new_decisions = Map.put(state.decisions, decision_id, updated_decision)
        new_state = %{state | decisions: new_decisions}

        Logger.info("[DecisionRegistry] Audit entry added to decision #{decision_id}")

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:get_audit_trail, decision_id}, _from, state) do
    case Map.get(state.decisions, decision_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      decision ->
        {:reply, {:ok, decision.audit_trail}, state}
    end
  end

  @impl true
  def handle_info(:flush_audit_buffer, state) do
    # Persist audit entries to database
    if length(state.audit_buffer) > 0 do
      Logger.debug("[DecisionRegistry] Flushing #{length(state.audit_buffer)} audit entries")

      # Persist each audit entry to the ai_drift_audit_trail table
      Enum.each(state.audit_buffer, &persist_audit_entry/1)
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

  # Decision-related private functions

  defp validate_decision_params(params) do
    required = [:model_id, :decision_type, :confidence_score]

    missing =
      Enum.filter(required, fn field ->
        Map.get(params, field) == nil or Map.get(params, field) == ""
      end)

    if missing == [] do
      if Map.get(params, :confidence_score) > 1.0 do
        {:error, {:validation_error, "confidence_score must be less than or equal to 1.0"}}
      else
        :ok
      end
    else
      {:error, {:validation_error, "Missing required fields: #{inspect(missing)}"}}
    end
  end

  defp calculate_risk_level(confidence_score, decision_type) do
    # High-stakes decisions with low confidence = high risk
    high_stakes_types = ["hiring", "lending", "fraud_detection", "medical_diagnosis"]

    is_high_stakes = decision_type in high_stakes_types

    cond do
      is_high_stakes and confidence_score < 0.5 -> "critical"
      is_high_stakes and confidence_score < 0.7 -> "high"
      confidence_score < 0.5 -> "high"
      confidence_score < 0.7 -> "medium"
      confidence_score >= 0.95 -> "low"
      true -> "medium"
    end
  end

  defp generate_decision_narrative(params) do
    confidence_pct = round(Map.get(params, :confidence_score) * 100)

    "AI decision of type '#{Map.get(params, :decision_type)}' recorded with #{confidence_pct}% confidence. " <>
      "Model: #{Map.get(params, :model_id)}. " <>
      if Map.get(params, :metadata) && Map.get(Map.get(params, :metadata, %{}), :position) do
        "Context: #{Map.get(Map.get(params, :metadata, %{}), :position)}."
      else
        "Governance tracking enabled."
      end
  end

  defp determine_compliance_status(_params) do
    # In production, this would check against compliance rules
    "compliant"
  end

  defp filter_decisions(decisions, filters) do
    decisions
    |> filter_by_field(:model_id, Map.get(filters, :model_id))
    |> filter_by_field(:decision_type, Map.get(filters, :decision_type))
    |> filter_by_field(:risk_level, Map.get(filters, :risk_level))
  end

  defp filter_by_field(decisions, _field, nil), do: decisions

  defp filter_by_field(decisions, field, value) do
    Enum.filter(decisions, fn decision ->
      Map.get(decision, field) == value
    end)
  end

  defp calculate_risk_distribution(decisions) do
    Enum.reduce(decisions, %{}, fn decision, acc ->
      Map.update(acc, decision.risk_level, 1, &(&1 + 1))
    end)
  end

  defp calculate_average_confidence(decisions) do
    if decisions == [] do
      0.0
    else
      total = Enum.reduce(decisions, 0, fn d, acc -> acc + d.confidence_score end)
      total / length(decisions)
    end
  end

  defp group_by_decision_type(decisions) do
    Enum.group_by(decisions, & &1.decision_type)
    |> Enum.map(fn {type, decs} -> {type, length(decs)} end)
    |> Enum.into(%{})
  end

  defp calculate_compliance_rate(decisions) do
    if decisions == [] do
      1.0
    else
      compliant = Enum.count(decisions, &(&1.compliance_status == "compliant"))
      compliant / length(decisions)
    end
  end

  defp persist_audit_entry(entry) do
    # Build the SQL insert for ai_drift_audit_trail table
    # We map the generic audit entry to the expected table columns
    tenant_id = Map.get(entry, :tenant_id, "system")
    action = to_string(Map.get(entry, :action))
    actor = Map.get(entry, :actor, "system")

    # Determine resource type and ID from the entry
    {resource_type, resource_id} =
      cond do
        Map.get(entry, :system_id) -> {"system", Map.get(entry, :system_id)}
        Map.get(entry, :decision_id) -> {"decision", Map.get(entry, :decision_id)}
        Map.get(entry, :parent_id) -> {"hierarchy", Map.get(entry, :parent_id)}
        true -> {"unknown", generate_ulid()}
      end

    # Build the audit record
    audit_attrs = %{
      tenant_id: tenant_id,
      action: action,
      actor: actor,
      resource_type: resource_type,
      resource_id: resource_id,
      changes: Map.drop(entry, [:action, :timestamp, :tenant_id, :actor]),
      metadata: Map.get(entry, :metadata, %{}),
      timestamp: Map.get(entry, :timestamp, DateTime.utc_now())
    }

    # Use Ecto.Adapters.SQL.query to insert directly
    # This avoids needing a schema for the audit_trail table
    sql = """
    INSERT INTO ai_drift_audit_trail
      (id, tenant_id, action, actor, resource_type, resource_id, changes, metadata, timestamp)
    VALUES
      (gen_random_uuid(), $1, $2, $3, $4, $5, $6, $7, $8)
    """

    case Ecto.Adapters.SQL.query(
           Repo,
           sql,
           [
             audit_attrs.tenant_id,
             audit_attrs.action,
             audit_attrs.actor,
             audit_attrs.resource_type,
             audit_attrs.resource_id,
             audit_attrs.changes,
             audit_attrs.metadata,
             audit_attrs.timestamp
           ]
         ) do
      {:ok, _result} ->
        :ok

      {:error, error} ->
        Logger.error("[DecisionRegistry] Failed to persist audit entry: #{inspect(error)}")
        :error
    end
  end
end
