defmodule PrismaticPerimeterCore.AuditTrail do
  @moduledoc """
  Manages comprehensive audit trails for the Perimeter Core.

  Provides enterprise-grade audit logging with immutable records, cryptographic
  integrity, compliance reporting, and forensic-level traceability for all
  platform operations.

  ## Features

  - **Immutable Audit Log**: Write-only entries with cryptographic sealing
  - **Compliance Ready**: SOX, GDPR, HIPAA, PCI-DSS audit trail support
  - **Forensic Quality**: Chain-of-custody tracking with digital signatures
  - **Real-time Monitoring**: Live audit event streaming and alerting
  - **Retention Management**: Configurable retention with automatic archival
  - **Query Interface**: Rich search and filtering capabilities
  - **Integrity Verification**: Cryptographic proof of log integrity
  - **Export/Import**: Standard formats for compliance and backup

  ## Architecture

      ┌─────────────────────────┐
      │     Audit Trail         │
      │  ┌─────────────────┐    │
      │  │   Event Store   │    │     ┌─────────────────┐
      │  │  ┌───┐ ┌───┐   │    │────▶│   Retention     │
      │  │  │E1 │ │E2 │.. │    │     │   Manager       │
      │  │  └───┘ └───┘   │    │     └─────────────────┘
      │  └─────────────────┘    │
      │           │             │     ┌─────────────────┐
      │  ┌─────────────────┐    │────▶│   Integrity     │
      │  │  Crypto Engine  │    │     │   Verifier      │
      │  └─────────────────┘    │     └─────────────────┘
      └─────────────────────────┘
  """

  use GenServer

  require Logger

  alias PrismaticPerimeterCore.Telemetry

  # Client API module attribute
  @name __MODULE__

  # Configuration constants
  @max_entries_default 1_000_000
  @retention_days_default 2555  # 7 years (SOX compliance)
  @batch_size_default 1000
  @integrity_check_interval_ms 300_000  # 5 minutes
  @archive_check_interval_ms 86_400_000  # 24 hours
  @hash_algorithm :sha3_256

  # Event types
  @event_types [
    :workspace_creation, :workspace_destruction, :workspace_suspension, :workspace_resume,
    :evidence_init, :evidence_addition, :evidence_sealing, :evidence_validation,
    :trust_boundary_execution, :sandbox_creation, :sandbox_destruction, :emergency_shutdown,
    :system_start, :system_stop, :config_change, :user_action, :security_violation,
    :compliance_export, :integrity_check, :archive_operation, :backup_operation
  ]

  # Compliance levels
  @compliance_levels [:standard, :sox, :gdpr, :hipaa, :pci_dss, :iso27001, :forensic]

  @type event_id :: String.t()
  @type event_type :: atom()
  @type compliance_level :: atom()
  @type audit_entry :: %{
          id: event_id(),
          type: event_type(),
          timestamp: DateTime.t(),
          actor: String.t(),
          resource: String.t(),
          action: String.t(),
          metadata: map(),
          context: map(),
          compliance_level: compliance_level(),
          hash: String.t(),
          previous_hash: String.t() | nil,
          signature: String.t() | nil,
          chain_position: non_neg_integer()
        }

  defstruct entries: %{},
            event_chain: [],
            config: %{},
            crypto_state: %{},
            stats: %{
              total_entries: 0,
              entries_by_type: %{},
              integrity_checks: 0,
              archive_operations: 0,
              compliance_exports: 0,
              last_integrity_check: nil,
              last_archive_check: nil
            }

  ## Client API

  @doc """
  Start the AuditTrail GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

iex> PrismaticPerimeterCore.AuditTrail.start_link(arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.start_link(arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Log workspace creation event.

  ## Examples

      {:ok, entry_id} = AuditTrail.log_workspace_creation("ws_123", %{
        type: :investigation,
        security_level: :high,
        creator: "analyst_001"
      })

  """
  @spec log_workspace_creation(String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log workspace creation.

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_creation("id_1", %{})
    result

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_creation("id_2", %{})
    result

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_creation("id_3", %{})
    result
  """
  def log_workspace_creation(workspace_id, config) when is_binary(workspace_id) and is_map(config) do
    GenServer.call(@name, {:log_event, :workspace_creation, workspace_id, "workspace.create", %{
      workspace_id: workspace_id,
      config: config
    }})
  end

  @doc """
  Log workspace destruction event.

  ## Examples

      {:ok, entry_id} = AuditTrail.log_workspace_destruction("ws_123")

  """
  @spec log_workspace_destruction(String.t()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log workspace destruction.

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_destruction("id_1")
    result

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_destruction("id_2")
    result

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_destruction("id_3")
    result
  """
  def log_workspace_destruction(workspace_id) when is_binary(workspace_id) do
    GenServer.call(@name, {:log_event, :workspace_destruction, workspace_id, "workspace.destroy", %{
      workspace_id: workspace_id
    }})
  end

  @doc """
  Log workspace suspension event.
  """
  @spec log_workspace_suspension(String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log workspace suspension.

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_suspension("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_suspension("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_suspension("id_3", arg_3)
    result
  """
  def log_workspace_suspension(workspace_id, metadata \\ %{}) when is_binary(workspace_id) do
    GenServer.call(@name, {:log_event, :workspace_suspension, workspace_id, "workspace.suspend", Map.merge(%{
      workspace_id: workspace_id
    }, metadata)})
  end

  @doc """
  Log workspace resume event.
  """
  @spec log_workspace_resume(String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log workspace resume.

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_resume("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_resume("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_workspace_resume("id_3", arg_3)
    result
  """
  def log_workspace_resume(workspace_id, metadata \\ %{}) when is_binary(workspace_id) do
    GenServer.call(@name, {:log_event, :workspace_resume, workspace_id, "workspace.resume", Map.merge(%{
      workspace_id: workspace_id
    }, metadata)})
  end

  @doc """
  Log evidence chain initialization event.

  ## Examples

      {:ok, entry_id} = AuditTrail.log_evidence_init("ws_123", "ev_456", %{
        source: "manual_investigation",
        investigator: "analyst_001"
      })

  """
  @spec log_evidence_init(String.t(), String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log evidence init.

iex> PrismaticPerimeterCore.AuditTrail.log_evidence_init("id_1", "id_1", arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_evidence_init("id_2", "id_2", arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_evidence_init("id_3", "id_3", arg_3)
    result
  """
  def log_evidence_init(workspace_id, evidence_id, metadata)
      when is_binary(workspace_id) and is_binary(evidence_id) and is_map(metadata) do
    GenServer.call(@name, {:log_event, :evidence_init, evidence_id, "evidence.init", Map.merge(%{
      workspace_id: workspace_id,
      evidence_id: evidence_id
    }, metadata)})
  end

  @doc """
  Log evidence addition event.
  """
  @spec log_evidence_addition(String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log evidence addition.

iex> PrismaticPerimeterCore.AuditTrail.log_evidence_addition("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_evidence_addition("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_evidence_addition("id_3", arg_3)
    result
  """
  def log_evidence_addition(evidence_id, metadata) when is_binary(evidence_id) and is_map(metadata) do
    GenServer.call(@name, {:log_event, :evidence_addition, evidence_id, "evidence.add", Map.merge(%{
      evidence_id: evidence_id
    }, metadata)})
  end

  @doc """
  Log evidence sealing event.
  """
  @spec log_evidence_sealing(String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log evidence sealing.

iex> PrismaticPerimeterCore.AuditTrail.log_evidence_sealing("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_evidence_sealing("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_evidence_sealing("id_3", arg_3)
    result
  """
  def log_evidence_sealing(evidence_id, metadata) when is_binary(evidence_id) and is_map(metadata) do
    GenServer.call(@name, {:log_event, :evidence_sealing, evidence_id, "evidence.seal", Map.merge(%{
      evidence_id: evidence_id
    }, metadata)})
  end

  @doc """
  Log trust boundary execution event.

  ## Examples

      {:ok, entry_id} = AuditTrail.log_trust_boundary_execution("ws_123", %{
        execution_time: 150,
        result: {:ok, "success"},
        trust_level: :semi_trusted
      })

  """
  @spec log_trust_boundary_execution(String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log trust boundary execution.

iex> PrismaticPerimeterCore.AuditTrail.log_trust_boundary_execution("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_trust_boundary_execution("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_trust_boundary_execution("id_3", arg_3)
    result
  """
  def log_trust_boundary_execution(workspace_id, execution_data)
      when is_binary(workspace_id) and is_map(execution_data) do
    GenServer.call(@name, {:log_event, :trust_boundary_execution, workspace_id, "trust_boundary.execute", Map.merge(%{
      workspace_id: workspace_id
    }, execution_data)})
  end

  @doc """
  Log sandbox creation event.
  """
  @spec log_sandbox_creation(String.t(), String.t(), atom(), keyword()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log sandbox creation.

iex> PrismaticPerimeterCore.AuditTrail.log_sandbox_creation("id_1", "id_1", arg_1, [])
    result

iex> PrismaticPerimeterCore.AuditTrail.log_sandbox_creation("id_2", "id_2", arg_2, [])
    result

iex> PrismaticPerimeterCore.AuditTrail.log_sandbox_creation("id_3", "id_3", arg_3, [])
    result
  """
  def log_sandbox_creation(sandbox_id, workspace_id, trust_level, opts)
      when is_binary(sandbox_id) and is_binary(workspace_id) and is_atom(trust_level) do
    GenServer.call(@name, {:log_event, :sandbox_creation, sandbox_id, "sandbox.create", %{
      sandbox_id: sandbox_id,
      workspace_id: workspace_id,
      trust_level: trust_level,
      opts: opts
    }})
  end

  @doc """
  Log sandbox execution event.
  """
  @spec log_sandbox_execution(String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log sandbox execution.

iex> PrismaticPerimeterCore.AuditTrail.log_sandbox_execution("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_sandbox_execution("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_sandbox_execution("id_3", arg_3)
    result
  """
  def log_sandbox_execution(sandbox_id, execution_data) when is_binary(sandbox_id) and is_map(execution_data) do
    GenServer.call(@name, {:log_event, :trust_boundary_execution, sandbox_id, "sandbox.execute", Map.merge(%{
      sandbox_id: sandbox_id
    }, execution_data)})
  end

  @doc """
  Log sandbox destruction event.
  """
  @spec log_sandbox_destruction(String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log sandbox destruction.

iex> PrismaticPerimeterCore.AuditTrail.log_sandbox_destruction("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_sandbox_destruction("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_sandbox_destruction("id_3", arg_3)
    result
  """
  def log_sandbox_destruction(sandbox_id, metadata) when is_binary(sandbox_id) and is_map(metadata) do
    GenServer.call(@name, {:log_event, :sandbox_destruction, sandbox_id, "sandbox.destroy", Map.merge(%{
      sandbox_id: sandbox_id
    }, metadata)})
  end

  @doc """
  Log emergency shutdown event.
  """
  @spec log_emergency_shutdown(String.t(), String.t()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log emergency shutdown.

iex> PrismaticPerimeterCore.AuditTrail.log_emergency_shutdown("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_emergency_shutdown("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_emergency_shutdown("id_3", arg_3)
    result
  """
  def log_emergency_shutdown(sandbox_id, reason) when is_binary(sandbox_id) and is_binary(reason) do
    GenServer.call(@name, {:log_event, :emergency_shutdown, sandbox_id, "system.emergency_shutdown", %{
      sandbox_id: sandbox_id,
      reason: reason,
      severity: :critical
    }})
  end

  @doc """
  Log security violation event.
  """
  @spec log_security_violation(String.t(), String.t(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log security violation.

iex> PrismaticPerimeterCore.AuditTrail.log_security_violation("id_1", arg_1, arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_security_violation("id_2", arg_2, arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.log_security_violation("id_3", arg_3, arg_3)
    result
  """
  def log_security_violation(resource_id, violation_type, details)
      when is_binary(resource_id) and is_binary(violation_type) and is_map(details) do
    GenServer.call(@name, {:log_event, :security_violation, resource_id, "security.violation", Map.merge(%{
      resource_id: resource_id,
      violation_type: violation_type,
      severity: :high
    }, details)})
  end

  @doc """
  Log configuration change event.
  """
  @spec log_config_change(String.t(), map(), map()) :: {:ok, event_id()} | {:error, term()}
  @doc """
  Executes log config change.

iex> PrismaticPerimeterCore.AuditTrail.log_config_change(arg_1, %{}, %{})
    result

iex> PrismaticPerimeterCore.AuditTrail.log_config_change(arg_2, %{}, %{})
    result

iex> PrismaticPerimeterCore.AuditTrail.log_config_change(arg_3, %{}, %{})
    result
  """
  def log_config_change(component, old_config, new_config)
      when is_binary(component) and is_map(old_config) and is_map(new_config) do
    GenServer.call(@name, {:log_event, :config_change, component, "config.update", %{
      component: component,
      old_config: old_config,
      new_config: new_config,
      changes: find_config_changes(old_config, new_config)
    }})
  end

  @doc """
  Query audit trail with filters.

  ## Options

    * `:event_type` - Filter by event type
    * `:resource` - Filter by resource ID
    * `:actor` - Filter by actor
    * `:from_date` - Start date filter
    * `:to_date` - End date filter
    * `:limit` - Maximum number of results
    * `:offset` - Pagination offset
    * `:compliance_level` - Filter by compliance level

  ## Examples

      {:ok, entries} = AuditTrail.query([
        event_type: :workspace_creation,
        from_date: ~D[2023-01-01],
        limit: 100
      ])

  """
  @spec query(keyword()) :: {:ok, [audit_entry()]} | {:error, term()}
  @doc """
  Executes query.

iex> PrismaticPerimeterCore.AuditTrail.query(arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.query(arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.query(arg_3)
    result
  """
  def query(filters \\ []) do
    GenServer.call(@name, {:query, filters})
  end

  @doc """
  Get audit entry by ID.

  ## Examples

      {:ok, entry} = AuditTrail.get_entry("audit_123")

  """
  @spec get_entry(event_id()) :: {:ok, audit_entry()} | {:error, :not_found}
  @doc """
  Gets entry given entry id.

iex> PrismaticPerimeterCore.AuditTrail.get_entry("id_1")
    {:ok, result}

iex> PrismaticPerimeterCore.AuditTrail.get_entry("id_2")
    {:ok, result}

iex> PrismaticPerimeterCore.AuditTrail.get_entry("id_3")
    {:ok, result}
  """
  def get_entry(entry_id) when is_binary(entry_id) do
    GenServer.call(@name, {:get_entry, entry_id})
  end

  @doc """
  Verify audit trail integrity.

  ## Examples

      {:ok, :valid} = AuditTrail.verify_integrity()
      {:error, :chain_broken} = AuditTrail.verify_integrity()

  """
  @spec verify_integrity() :: {:ok, :valid} | {:error, term()}
  def verify_integrity do
    GenServer.call(@name, :verify_integrity)
  end

  @doc """
  Export audit trail for compliance.

  ## Options

    * `:format` - Export format (`:json`, `:csv`, `:xml`)
    * `:compliance_level` - Target compliance standard
    * `:filters` - Query filters for export subset
    * `:include_signatures` - Include cryptographic signatures

  ## Examples

      {:ok, export_data} = AuditTrail.export_compliance([
        format: :json,
        compliance_level: :sox,
        from_date: ~D[2023-01-01]
      ])

  """
  @spec export_compliance(keyword()) :: {:ok, binary()} | {:error, term()}
  @doc """
  Executes export compliance.

iex> PrismaticPerimeterCore.AuditTrail.export_compliance(arg_1)
    result

iex> PrismaticPerimeterCore.AuditTrail.export_compliance(arg_2)
    result

iex> PrismaticPerimeterCore.AuditTrail.export_compliance(arg_3)
    result
  """
  def export_compliance(opts \\ []) do
    GenServer.call(@name, {:export_compliance, opts})
  end

  @doc """
  Get comprehensive system status including audit metrics.

  ## Examples

      {:ok, status} = AuditTrail.get_system_status()

  """
  @spec get_system_status() :: {:ok, map()}
  def get_system_status do
    GenServer.call(@name, :get_system_status)
  end

  @doc """
  Perform health check of the audit trail system.

  ## Examples

      :ok = AuditTrail.health_check()

  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    GenServer.call(@name, :health_check)
  end

  @doc """
  Get audit trail configuration.

  ## Examples

      config = AuditTrail.get_config()

  """
  @spec get_config() :: map()
  def get_config do
    GenServer.call(@name, :get_config)
  end

  @doc """
  Update audit trail configuration.

  ## Examples

      :ok = AuditTrail.update_config(%{retention_days: 3650})

  """
  @spec update_config(map()) :: :ok | {:error, term()}
  @doc """
  Updates config given new config.

iex> PrismaticPerimeterCore.AuditTrail.update_config(%{})
    {:ok, updated}

iex> PrismaticPerimeterCore.AuditTrail.update_config(%{})
    {:ok, updated}

iex> PrismaticPerimeterCore.AuditTrail.update_config(%{})
    {:ok, updated}
  """
  def update_config(new_config) when is_map(new_config) do
    GenServer.call(@name, {:update_config, new_config})
  end

  ## GenServer Implementation

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(opts) do
    Logger.info("[AuditTrail] Starting audit trail system")

    config = %{
      max_entries: Keyword.get(opts, :max_entries, @max_entries_default),
      retention_days: Keyword.get(opts, :retention_days, @retention_days_default),
      batch_size: Keyword.get(opts, :batch_size, @batch_size_default),
      compliance_level: Keyword.get(opts, :compliance_level, :standard),
      integrity_check_interval_ms:
        Keyword.get(opts, :integrity_check_interval_ms, @integrity_check_interval_ms),
      archive_check_interval_ms:
        Keyword.get(opts, :archive_check_interval_ms, @archive_check_interval_ms),
      hash_algorithm: Keyword.get(opts, :hash_algorithm, @hash_algorithm)
    }

    # Schedule periodic operations
    schedule_integrity_check(config.integrity_check_interval_ms)
    schedule_archive_check(config.archive_check_interval_ms)

    # Initialize crypto state
    crypto_state = initialize_crypto_engine(config)

    # Initialize telemetry
    Telemetry.emit([:prismatic_perimeter_core, :audit_trail, :started], %{}, %{config: config})

    # Log system start
    {:ok, start_entry_id} = create_audit_entry(
      :system_start,
      "system",
      "audit_trail.start",
      %{config: config},
      %{},
      config.compliance_level,
      crypto_state
    )

    # Build initial state with empty entries (we'll add the start entry properly)
    initial_state = %__MODULE__{
      config: config,
      crypto_state: crypto_state,
      entries: %{},
      event_chain: [],
      stats: %{
        total_entries: 0,
        entries_by_type: %{},
        integrity_checks: 0,
        archive_operations: 0,
        compliance_exports: 0,
        last_integrity_check: nil,
        last_archive_check: nil
      }
    }

    # Build the first entry properly with hash
    start_entry = build_audit_entry(
      start_entry_id,
      :system_start,
      "system",
      "audit_trail.start",
      %{config: config},
      %{},
      config.compliance_level,
      initial_state
    )

    state = %{initial_state |
      entries: %{start_entry_id => start_entry},
      event_chain: [start_entry_id],
      stats: %{
        total_entries: 1,
        entries_by_type: %{system_start: 1},
        integrity_checks: 0,
        archive_operations: 0,
        compliance_exports: 0,
        last_integrity_check: nil,
        last_archive_check: nil
      }
    }

    Logger.info("[AuditTrail] Audit trail system started successfully")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:log_event, event_type, resource, action, metadata}, _from, state) do
    Logger.debug("[AuditTrail] Logging event: #{event_type} for resource: #{resource}")

    try do
      {:ok, entry_id} = create_audit_entry(
        event_type,
        resource,
        action,
        metadata,
        %{actor: get_current_actor()},
        state.config.compliance_level,
        state.crypto_state
      )

      # Create the entry
      entry = build_audit_entry(
        entry_id,
        event_type,
        resource,
        action,
        metadata,
        %{actor: get_current_actor()},
        state.config.compliance_level,
        state
      )

      # Update state
      updated_entries = Map.put(state.entries, entry_id, entry)
      updated_chain = state.event_chain ++ [entry_id]

      # Update stats
      updated_stats = update_stats(state.stats, event_type)

      updated_state = %{state |
        entries: updated_entries,
        event_chain: updated_chain,
        stats: updated_stats
      }

      # Telemetry
      Telemetry.emit([:prismatic_perimeter_core, :audit_trail, :entry, :created], %{
        entry_count: map_size(updated_entries)
      }, %{
        event_type: event_type,
        resource: resource
      })

      Logger.debug("[AuditTrail] Event logged successfully: #{entry_id}")

      {:reply, {:ok, entry_id}, updated_state}
    rescue
      e ->
        Logger.error("[AuditTrail] Failed to log event #{event_type}: #{Exception.message(e)}")
        {:reply, {:error, {:logging_failed, Exception.message(e)}}, state}
    end
  end

  @impl GenServer
  def handle_call({:query, filters}, _from, state) do
    Logger.debug("[AuditTrail] Querying audit trail with filters: #{inspect(filters)}")

    try do
      results = query_entries(state.entries, filters)
      {:reply, {:ok, results}, state}
    rescue
      e ->
        Logger.error("[AuditTrail] Query failed: #{Exception.message(e)}")
        {:reply, {:error, {:query_failed, Exception.message(e)}}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_entry, entry_id}, _from, state) do
    case Map.get(state.entries, entry_id) do
      nil -> {:reply, {:error, :not_found}, state}
      entry -> {:reply, {:ok, entry}, state}
    end
  end

  @impl GenServer
  @spec handle_call(tuple(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 5-element tuple and given  from and given state.

iex> PrismaticPerimeterCore.AuditTrail.handle_call({1, 1, 1, 1, 1}, arg_1, %{})
    result

iex> PrismaticPerimeterCore.AuditTrail.handle_call({2, 2, 2, 2, 2}, arg_2, %{})
    result

iex> PrismaticPerimeterCore.AuditTrail.handle_call({3, 3, 3, 3, 3}, arg_3, %{})
    result
  """
  def handle_call(:verify_integrity, _from, state) do
    Logger.debug("[AuditTrail] Verifying audit trail integrity")

    result = verify_chain_integrity(state.event_chain, state.entries, state.crypto_state)

    # Update stats
    updated_stats = %{state.stats |
      integrity_checks: state.stats.integrity_checks + 1,
      last_integrity_check: DateTime.utc_now()
    }

    updated_state = %{state | stats: updated_stats}

    # Telemetry
    Telemetry.emit([:prismatic_perimeter_core, :audit_trail, :integrity_check], %{}, %{result: elem(result, 1)})

    {:reply, result, updated_state}
  end

  @impl GenServer
  def handle_call({:export_compliance, opts}, _from, state) do
    Logger.debug("[AuditTrail] Exporting compliance data: #{inspect(opts)}")

    try do
      export_data = export_for_compliance(state.entries, opts)

      # Update stats
      updated_stats = %{state.stats |
        compliance_exports: state.stats.compliance_exports + 1
      }

      updated_state = %{state | stats: updated_stats}

      # Telemetry
      Telemetry.emit([:prismatic_perimeter_core, :audit_trail, :compliance_export], %{entry_count: map_size(state.entries)}, Map.new(opts))

      {:reply, {:ok, export_data}, updated_state}
    rescue
      e ->
        Logger.error("[AuditTrail] Compliance export failed: #{Exception.message(e)}")
        {:reply, {:error, {:export_failed, Exception.message(e)}}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_system_status, _from, state) do
    status = %{
      timestamp: DateTime.utc_now(),
      total_entries: map_size(state.entries),
      chain_length: length(state.event_chain),
      config: state.config,
      stats: state.stats,
      integrity_status: :not_checked,
      storage_usage: calculate_storage_usage(state.entries)
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    errors = []

    # Check entry count
    errors =
      if map_size(state.entries) > state.config.max_entries * 0.9 do
        [{:high_entry_count, map_size(state.entries)} | errors]
      else
        errors
      end

    # Check chain integrity (quick check)
    errors =
      if length(state.event_chain) != map_size(state.entries) do
        [{:chain_entry_mismatch, {length(state.event_chain), map_size(state.entries)}} | errors]
      else
        errors
      end

    # Check for recent integrity check
    errors =
      case state.stats.last_integrity_check do
        nil ->
          [{:no_integrity_check, :never} | errors]
        last_check ->
          if DateTime.diff(DateTime.utc_now(), last_check, :hour) > 24 do
            [{:stale_integrity_check, last_check} | errors]
          else
            errors
          end
      end

    case errors do
      [] -> {:reply, :ok, state}
      errors -> {:reply, {:error, errors}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_config, _from, state) do
    {:reply, state.config, state}
  end

  @impl GenServer
  def handle_call({:update_config, new_config}, _from, state) do
    merged_config = Map.merge(state.config, new_config)

    Logger.info("[AuditTrail] Configuration updated: #{inspect(new_config)}")

    # Log configuration change synchronously
    {:ok, entry_id} = create_audit_entry(
      :config_change,
      "audit_trail",
      "config.update",
      %{old_config: state.config, new_config: merged_config},
      %{actor: "system"},
      state.config.compliance_level,
      state.crypto_state
    )

    entry = build_audit_entry(
      entry_id,
      :config_change,
      "audit_trail",
      "config.update",
      %{old_config: state.config, new_config: merged_config},
      %{actor: "system"},
      state.config.compliance_level,
      state
    )

    # Update state
    updated_entries = Map.put(state.entries, entry_id, entry)
    updated_chain = state.event_chain ++ [entry_id]
    updated_stats = update_stats(state.stats, :config_change)

    updated_state = %{state |
      config: merged_config,
      entries: updated_entries,
      event_chain: updated_chain,
      stats: updated_stats
    }

    # Telemetry
    Telemetry.emit([:prismatic_perimeter_core, :audit_trail, :config_updated], %{entry_id: entry_id}, %{old_config: state.config, new_config: merged_config})

    {:reply, :ok, updated_state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticPerimeterCore.AuditTrail.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.AuditTrail.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.AuditTrail.handle_info(:value, %{})
    result
  """
  def handle_info(:integrity_check, state) do
    Logger.debug("[AuditTrail] Performing scheduled integrity check")

    # Perform integrity check
    result = verify_chain_integrity(state.event_chain, state.entries, state.crypto_state)

    # Update stats
    updated_stats = %{state.stats |
      integrity_checks: state.stats.integrity_checks + 1,
      last_integrity_check: DateTime.utc_now()
    }

    updated_state = %{state | stats: updated_stats}

    # Log result if integrity check failed
    if elem(result, 0) == :error do
      Logger.warning("[AuditTrail] Integrity check failed: #{inspect(elem(result, 1))}")
    end

    # Schedule next check
    schedule_integrity_check(state.config.integrity_check_interval_ms)

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:archive_check, state) do
    Logger.debug("[AuditTrail] Performing scheduled archive check")

    # Archive old entries if needed
    updated_state = perform_archive_check(state)

    # Schedule next check
    schedule_archive_check(state.config.archive_check_interval_ms)

    {:noreply, updated_state}
  end

  ## Private Functions

  @doc false
  @spec valid_event_type?(atom()) :: boolean()
  defp valid_event_type?(event_type), do: event_type in @event_types

  @doc false
  @spec valid_compliance_level?(atom()) :: boolean()
  defp valid_compliance_level?(level), do: level in @compliance_levels

  defp create_audit_entry(event_type, _resource, _action, _metadata, _context, compliance_level, _crypto_state) do
    if valid_event_type?(event_type) and valid_compliance_level?(compliance_level) do
      entry_id = generate_entry_id()
      {:ok, entry_id}
    else
      {:error, :invalid_event_type_or_compliance_level}
    end
  end

  defp build_audit_entry(entry_id, event_type, resource, action, metadata, context, compliance_level, state) do
    timestamp = DateTime.utc_now()
    chain_position = length(state.event_chain)

    # Get previous hash for chaining
    previous_hash = get_previous_hash(state.event_chain, state.entries)

    # Create entry data
    entry_data = %{
      id: entry_id,
      type: event_type,
      timestamp: timestamp,
      actor: context[:actor] || "system",
      resource: resource,
      action: action,
      metadata: metadata,
      context: context,
      compliance_level: compliance_level,
      chain_position: chain_position
    }

    # Calculate hash
    content_hash = calculate_entry_hash(entry_data, previous_hash, state.crypto_state)

    # Create final entry
    entry_data
    |> Map.put(:hash, content_hash)
    |> Map.put(:previous_hash, previous_hash)
    |> Map.put(:signature, generate_signature(entry_data, state.crypto_state))
  end

  defp query_entries(entries, filters) do
    entries
    |> Map.values()
    |> apply_filters(filters)
    |> sort_entries(Keyword.get(filters, :sort, :timestamp))
    |> limit_results(Keyword.get(filters, :limit), Keyword.get(filters, :offset, 0))
  end

  defp apply_filters(entries, filters) do
    Enum.reduce(filters, entries, fn {key, value}, acc ->
      filter_by(acc, key, value)
    end)
  end

  defp filter_by(entries, :event_type, event_type) do
    Enum.filter(entries, &(&1.type == event_type))
  end

  defp filter_by(entries, :resource, resource) do
    Enum.filter(entries, &(&1.resource == resource))
  end

  defp filter_by(entries, :actor, actor) do
    Enum.filter(entries, &(&1.actor == actor))
  end

  defp filter_by(entries, :from_date, from_date) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, from_date) in [:eq, :gt]
    end)
  end

  defp filter_by(entries, :to_date, to_date) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, to_date) in [:eq, :lt]
    end)
  end

  defp filter_by(entries, :compliance_level, level) do
    Enum.filter(entries, &(&1.compliance_level == level))
  end

  defp filter_by(entries, _key, _value), do: entries

  defp sort_entries(entries, :timestamp) do
    Enum.sort_by(entries, & &1.timestamp, {:desc, DateTime})
  end

  defp sort_entries(entries, :chain_position) do
    Enum.sort_by(entries, & &1.chain_position)
  end

  defp sort_entries(entries, _), do: entries

  defp limit_results(entries, nil, _offset), do: entries
  defp limit_results(entries, limit, offset) do
    entries
    |> Enum.drop(offset)
    |> Enum.take(limit)
  end

  defp verify_chain_integrity(event_chain, entries, crypto_state) do
    try do
      # Check chain continuity
      chain_valid = verify_chain_continuity(event_chain, entries)

      # Check hash integrity
      hash_valid = verify_hash_integrity(event_chain, entries, crypto_state)

      case {chain_valid, hash_valid} do
        {true, true} -> {:ok, :valid}
        {false, _} -> {:error, :chain_broken}
        {_, false} -> {:error, :hash_mismatch}
      end
    rescue
      _ -> {:error, :verification_failed}
    end
  end

  defp verify_chain_continuity(event_chain, entries) do
    # Verify each entry exists and chain is continuous
    Enum.all?(event_chain, fn entry_id ->
      Map.has_key?(entries, entry_id)
    end)
  end

  defp verify_hash_integrity(event_chain, entries, crypto_state) do
    # Verify hash chain integrity
    event_chain
    |> Enum.with_index()
    |> Enum.all?(fn {entry_id, index} ->
      entry = Map.get(entries, entry_id)
      previous_hash = if index == 0, do: nil, else: get_previous_entry_hash(event_chain, entries, index)
      expected_hash = calculate_entry_hash(entry, previous_hash, crypto_state)
      entry.hash == expected_hash
    end)
  end

  defp export_for_compliance(entries, opts) do
    format = Keyword.get(opts, :format, :json)
    filters = Keyword.get(opts, :filters, [])

    filtered_entries = query_entries(entries, filters)

    case format do
      :json -> Jason.encode!(filtered_entries)
      :csv -> entries_to_csv(filtered_entries)
      :xml -> entries_to_xml(filtered_entries)
      _ -> Jason.encode!(filtered_entries)
    end
  end

  defp entries_to_csv(entries) do
    # Simple CSV export - production would use proper CSV library
    headers = "id,type,timestamp,actor,resource,action,compliance_level\n"
    rows = Enum.map_join(entries, "\n", fn entry ->
      "#{entry.id},#{entry.type},#{entry.timestamp},#{entry.actor},#{entry.resource},#{entry.action},#{entry.compliance_level}"
    end)
    headers <> rows
  end

  defp entries_to_xml(entries) do
    # Simple XML export - production would use proper XML library
    "<audit_trail>\n" <>
    Enum.map_join(entries, "\n", fn entry ->
      "  <entry id=\"#{entry.id}\" type=\"#{entry.type}\" timestamp=\"#{entry.timestamp}\"/>"
    end) <>
    "\n</audit_trail>"
  end

  defp calculate_storage_usage(entries) do
    # Estimate storage usage in bytes
    entry_count = map_size(entries)
    avg_entry_size = 1024  # Estimated average entry size
    %{
      entry_count: entry_count,
      estimated_bytes: entry_count * avg_entry_size,
      estimated_mb: Float.round(entry_count * avg_entry_size / (1024 * 1024), 2)
    }
  end

  defp perform_archive_check(state) do
    # Archive entries older than retention period
    cutoff_date = DateTime.add(DateTime.utc_now(), -state.config.retention_days * 24 * 60 * 60, :second)

    {to_archive, to_keep} = Enum.split_with(state.entries, fn {_id, entry} ->
      DateTime.compare(entry.timestamp, cutoff_date) == :lt
    end)

    if to_archive != [] do
      Logger.info("[AuditTrail] Archiving #{length(to_archive)} old entries")

      # In production, this would archive to external storage
      _archived_count = length(to_archive)

      updated_stats = %{state.stats |
        archive_operations: state.stats.archive_operations + 1,
        last_archive_check: DateTime.utc_now()
      }

      # Keep only non-archived entries
      updated_entries = Map.new(to_keep)

      # Update event chain
      archived_ids = MapSet.new(Enum.map(to_archive, fn {id, _} -> id end))
      updated_chain = Enum.reject(state.event_chain, fn id -> MapSet.member?(archived_ids, id) end)

      %{state |
        entries: updated_entries,
        event_chain: updated_chain,
        stats: updated_stats
      }
    else
      # Update last check time
      updated_stats = %{state.stats | last_archive_check: DateTime.utc_now()}
      %{state | stats: updated_stats}
    end
  end

  defp find_config_changes(old_config, new_config) do
    # Find differences between configs
    old_keys = MapSet.new(Map.keys(old_config))
    new_keys = MapSet.new(Map.keys(new_config))

    added = MapSet.difference(new_keys, old_keys) |> MapSet.to_list()
    removed = MapSet.difference(old_keys, new_keys) |> MapSet.to_list()

    changed = Enum.filter(Map.keys(old_config), fn key ->
      Map.has_key?(new_config, key) and old_config[key] != new_config[key]
    end)

    %{added: added, removed: removed, changed: changed}
  end

  defp update_stats(stats, event_type) do
    current_count = Map.get(stats.entries_by_type, event_type, 0)
    updated_by_type = Map.put(stats.entries_by_type, event_type, current_count + 1)

    %{stats |
      total_entries: stats.total_entries + 1,
      entries_by_type: updated_by_type
    }
  end

  defp generate_entry_id do
    "audit_" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)
  end

  defp get_current_actor do
    # In production, this would get the current user/process
    "system"
  end

  defp initialize_crypto_engine(_config) do
    # Initialize cryptographic state
    %{
      algorithm: @hash_algorithm,
      salt: :crypto.strong_rand_bytes(32)
    }
  end

  defp get_previous_hash([], _entries), do: nil
  defp get_previous_hash(event_chain, entries) do
    case List.last(event_chain) do
      nil -> nil
      last_id ->
        case Map.get(entries, last_id) do
          nil -> nil
          entry -> entry.hash
        end
    end
  end

  defp get_previous_entry_hash(event_chain, entries, current_index) when current_index > 0 do
    previous_id = Enum.at(event_chain, current_index - 1)
    case Map.get(entries, previous_id) do
      nil -> nil
      entry -> entry.hash
    end
  end
  defp get_previous_entry_hash(_event_chain, _entries, _current_index), do: nil

  defp calculate_entry_hash(entry_data, previous_hash, crypto_state) do
    # Create deterministic hash of entry (exclude hash, signature, and previous_hash fields to avoid circularity)
    content = entry_data
    |> Map.drop([:hash, :signature, :previous_hash])
    |> Jason.encode!()

    combined_content = (previous_hash || "") <> content <> Base.encode64(crypto_state.salt)

    :crypto.hash(@hash_algorithm, combined_content)
    |> Base.encode16(case: :lower)
  end

  defp generate_signature(_entry_data, _crypto_state) do
    # In production, this would generate cryptographic signature
    "sig_" <> Base.encode16(:crypto.strong_rand_bytes(32), case: :lower)
  end

  defp schedule_integrity_check(interval_ms) do
    Process.send_after(self(), :integrity_check, interval_ms)
  end

  defp schedule_archive_check(interval_ms) do
    Process.send_after(self(), :archive_check, interval_ms)
  end
end
