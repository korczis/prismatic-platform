defmodule PrismaticPerimeterCore do
  @moduledoc """
  Prismatic Perimeter Core - Enterprise-grade workspace isolation and evidence management.

  Provides the foundational layer for secure, isolated workspaces with deterministic
  replay capabilities and comprehensive audit trails. Part of the MVP-01 Core Architecture.

  ## Key Components

  - **Workspace Management**: Secure isolation boundaries and resource allocation
  - **Evidence Management**: Immutable evidence chain with cryptographic validation
  - **Trust Boundaries**: Clear separation between trusted and untrusted code execution
  - **Deterministic Replay**: Full reproducibility of investigation workflows
  - **Audit Trails**: Comprehensive logging for compliance and forensic analysis

  ## Architecture

      ┌─────────────────────────┐
      │  Workspace Controller   │
      │  (Isolation & Security) │
      └────────┬────────────────┘
               │
      ┌────────▼────────────────┐
      │   Evidence Manager      │
      │  (Chain & Validation)   │
      └────────┬────────────────┘
               │
      ┌────────▼────────────────┐
      │    Trust Boundary       │
      │  (Safe Code Execution)  │
      └─────────────────────────┘

  ## Usage

      # Create isolated workspace
      {:ok, workspace_id} = PrismaticPerimeterCore.create_workspace(%{
        type: :investigation,
        security_level: :high,
        resource_limits: %{memory: "1GB", cpu: "2 cores"}
      })

      # Initialize evidence chain
      {:ok, evidence_id} = PrismaticPerimeterCore.init_evidence_chain(workspace_id, %{
        source: "manual_investigation",
        metadata: %{investigator: "analyst_001"}
      })

      # Execute in trust boundary
      {:ok, result} = PrismaticPerimeterCore.execute_in_trust_boundary(workspace_id, fn ->
        # Safe code execution with full isolation
        perform_analysis()
      end)

  ## Trust Boundaries

  The system enforces strict trust boundaries:

  - **Trusted Zone**: Core platform code, verified modules
  - **Semi-Trusted Zone**: Validated user scripts with sandboxing
  - **Untrusted Zone**: External code, user input processing
  - **Evidence Zone**: Immutable data storage with cryptographic seals

  ## Security Features

  - Memory isolation between workspaces
  - Resource quotas and enforcement
  - Code execution sandboxing
  - Cryptographic evidence validation
  - Comprehensive audit logging
  - Replay attack prevention
  """

  alias PrismaticPerimeterCore.{WorkspaceManager, EvidenceManager, TrustBoundary, AuditTrail}

  require Logger

  @type workspace_id :: String.t()
  @type evidence_id :: String.t()
  @type workspace_config :: %{
          optional(any()) => any(),
          type: :investigation | :analysis | :sandbox,
          security_level: :low | :medium | :high | :critical,
          resource_limits: map(),
          trust_level: :untrusted | :semi_trusted | :trusted
        }

  ## Workspace Management API

  @doc """
  Create a new isolated workspace with specified configuration.

  ## Examples

      {:ok, workspace_id} = create_workspace(%{
        type: :investigation,
        security_level: :high,
        resource_limits: %{memory: "1GB", cpu: "2 cores"},
        trust_level: :semi_trusted
      })

  """
  @spec create_workspace(workspace_config()) :: {:ok, workspace_id()} | {:error, term()}
  @doc """
  Creates workspace given config.

iex> PrismaticPerimeterCore.create_workspace(%{})
    {:ok, struct}

iex> PrismaticPerimeterCore.create_workspace(%{})
    {:ok, struct}

iex> PrismaticPerimeterCore.create_workspace(%{})
    {:ok, struct}
  """
  def create_workspace(config) when is_map(config) do
    Logger.info("[PrismaticPerimeterCore] Creating workspace with config: #{inspect(config)}")

    with {:ok, workspace_id} <- WorkspaceManager.create(config),
         {:ok, _audit_id} <- AuditTrail.log_workspace_creation(workspace_id, config) do
      Logger.info("[PrismaticPerimeterCore] Workspace created: #{workspace_id}")
      {:ok, workspace_id}
    else
      {:error, reason} ->
        Logger.error("[PrismaticPerimeterCore] Workspace creation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Destroy a workspace and clean up all associated resources.
  """
  @spec destroy_workspace(workspace_id()) :: :ok | {:error, term()}
  @doc """
  Executes destroy workspace.

iex> PrismaticPerimeterCore.destroy_workspace("id_1")
    result

iex> PrismaticPerimeterCore.destroy_workspace("id_2")
    result

iex> PrismaticPerimeterCore.destroy_workspace("id_3")
    result
  """
  def destroy_workspace(workspace_id) when is_binary(workspace_id) do
    Logger.info("[PrismaticPerimeterCore] Destroying workspace: #{workspace_id}")

    with {:ok, _} <- AuditTrail.log_workspace_destruction(workspace_id),
         :ok <- WorkspaceManager.destroy(workspace_id) do
      Logger.info("[PrismaticPerimeterCore] Workspace destroyed: #{workspace_id}")
      :ok
    else
      {:error, reason} ->
        Logger.error("[PrismaticPerimeterCore] Workspace destruction failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Get workspace status and resource utilization.
  """
  @spec get_workspace_status(workspace_id()) ::
          {:ok, map()} | {:error, :not_found | term()}
  def get_workspace_status(workspace_id) when is_binary(workspace_id) do
    WorkspaceManager.get_status(workspace_id)
  end

  @doc """
  List all active workspaces with their configurations.
  """
  @spec list_workspaces() :: {:ok, [map()]}
  def list_workspaces do
    WorkspaceManager.list_active()
  end

  ## Evidence Management API

  @doc """
  Initialize a new evidence chain for the workspace.

  ## Examples

      {:ok, evidence_id} = init_evidence_chain(workspace_id, %{
        source: "manual_investigation",
        metadata: %{investigator: "analyst_001", case_id: "CASE-2023-001"}
      })

  """
  @spec init_evidence_chain(workspace_id(), map()) ::
          {:ok, evidence_id()} | {:error, term()}
  def init_evidence_chain(workspace_id, metadata) when is_binary(workspace_id) and is_map(metadata) do
    Logger.info("[PrismaticPerimeterCore] Initializing evidence chain for workspace: #{workspace_id}")

    with {:ok, evidence_id} <- EvidenceManager.init_chain(workspace_id, metadata),
         {:ok, _} <- AuditTrail.log_evidence_init(workspace_id, evidence_id, metadata) do
      Logger.info("[PrismaticPerimeterCore] Evidence chain initialized: #{evidence_id}")
      {:ok, evidence_id}
    else
      {:error, reason} ->
        Logger.error("[PrismaticPerimeterCore] Evidence chain init failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Add evidence to an existing chain with cryptographic validation.
  """
  @spec add_evidence(evidence_id(), any(), map()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Adds evidence given evidence id and given data.

iex> PrismaticPerimeterCore.add_evidence("id_1", arg_1, arg_1)
    result

iex> PrismaticPerimeterCore.add_evidence("id_2", arg_2, arg_2)
    result

iex> PrismaticPerimeterCore.add_evidence("id_3", arg_3, arg_3)
    result
  """
  def add_evidence(evidence_id, data, metadata \\ %{})
      when is_binary(evidence_id) and is_map(metadata) do
    EvidenceManager.add_evidence(evidence_id, data, metadata)
  end

  @doc """
  Validate the integrity of an evidence chain.
  """
  @spec validate_evidence_chain(evidence_id()) ::
          {:ok, :valid} | {:error, :invalid | :corrupted | term()}
  def validate_evidence_chain(evidence_id) when is_binary(evidence_id) do
    EvidenceManager.validate_chain(evidence_id)
  end

  @doc """
  Get the complete evidence chain with validation proofs.
  """
  @spec get_evidence_chain(evidence_id()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets evidence chain given evidence id.

iex> PrismaticPerimeterCore.get_evidence_chain("id_1")
    {:ok, result}

iex> PrismaticPerimeterCore.get_evidence_chain("id_2")
    {:ok, result}

iex> PrismaticPerimeterCore.get_evidence_chain("id_3")
    {:ok, result}
  """
  def get_evidence_chain(evidence_id) when is_binary(evidence_id) do
    EvidenceManager.get_chain(evidence_id)
  end

  ## Trust Boundary API

  @doc """
  Execute code within a trust boundary with full isolation.

  The execution context is completely isolated with resource limits
  and security sandboxing. All operations are logged for audit purposes.

  ## Examples

      {:ok, result} = execute_in_trust_boundary(workspace_id, fn ->
        # This code runs in isolated environment
        perform_sensitive_operation()
      end, %{timeout: 30_000})

  """
  @spec execute_in_trust_boundary(workspace_id(), function(), map()) ::
          {:ok, any()} | {:error, term()}
  def execute_in_trust_boundary(workspace_id, fun, opts \\ %{})
      when is_binary(workspace_id) and is_function(fun) do
    Logger.debug("[PrismaticPerimeterCore] Executing in trust boundary: #{workspace_id}")

    start_time = System.monotonic_time(:millisecond)

    result = TrustBoundary.execute(workspace_id, fun, opts)

    execution_time = System.monotonic_time(:millisecond) - start_time

    # Log execution for audit trail
    AuditTrail.log_trust_boundary_execution(workspace_id, %{
      execution_time: execution_time,
      result: result,
      opts: opts
    })

    result
  end

  ## System Information API

  @doc """
  Get comprehensive system status including all workspaces and evidence chains.
  """
  @spec get_system_status() :: {:ok, map()}
  def get_system_status do
    with {:ok, workspaces} <- WorkspaceManager.get_system_status(),
         {:ok, evidence_stats} <- EvidenceManager.get_system_status(),
         {:ok, trust_boundary_stats} <- TrustBoundary.get_system_status(),
         {:ok, audit_stats} <- AuditTrail.get_system_status() do
      {:ok,
       %{
         timestamp: DateTime.utc_now(),
         workspaces: workspaces,
         evidence: evidence_stats,
         trust_boundaries: trust_boundary_stats,
         audit_trail: audit_stats
       }}
    end
  end

  @doc """
  Perform system health check across all components.
  """
  @spec health_check() :: {:ok, :healthy} | {:error, [term()]}
  def health_check do
    errors = []

    # Check workspace manager
    errors =
      case WorkspaceManager.health_check() do
        :ok -> errors
        {:error, reason} -> [{:workspace_manager, reason} | errors]
      end

    # Check evidence manager
    errors =
      case EvidenceManager.health_check() do
        :ok -> errors
        {:error, reason} -> [{:evidence_manager, reason} | errors]
      end

    # Check trust boundary
    errors =
      case TrustBoundary.health_check() do
        :ok -> errors
        {:error, reason} -> [{:trust_boundary, reason} | errors]
      end

    # Check audit trail
    errors =
      case AuditTrail.health_check() do
        :ok -> errors
        {:error, reason} -> [{:audit_trail, reason} | errors]
      end

    case errors do
      [] -> {:ok, :healthy}
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  ## Deterministic Replay API

  @doc """
  Start recording operations for deterministic replay.
  """
  @spec start_replay_recording(workspace_id()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Starts replay recording given workspace id.

iex> PrismaticPerimeterCore.start_replay_recording("id_1")
    result

iex> PrismaticPerimeterCore.start_replay_recording("id_2")
    result

iex> PrismaticPerimeterCore.start_replay_recording("id_3")
    result
  """
  def start_replay_recording(workspace_id) when is_binary(workspace_id) do
    # Implementation will be in WorkspaceManager.ReplayRecorder
    WorkspaceManager.start_replay_recording(workspace_id)
  end

  @doc """
  Stop recording and finalize replay log.
  """
  @spec stop_replay_recording(workspace_id()) :: {:ok, map()} | {:error, term()}
  @doc """
  Stops replay recording given workspace id.

iex> PrismaticPerimeterCore.stop_replay_recording("id_1")
    result

iex> PrismaticPerimeterCore.stop_replay_recording("id_2")
    result

iex> PrismaticPerimeterCore.stop_replay_recording("id_3")
    result
  """
  def stop_replay_recording(workspace_id) when is_binary(workspace_id) do
    WorkspaceManager.stop_replay_recording(workspace_id)
  end

  @doc """
  Replay a previously recorded session deterministically.
  """
  @spec replay_session(String.t(), map()) :: {:ok, any()} | {:error, term()}
  @doc """
  Executes replay session.

iex> PrismaticPerimeterCore.replay_session("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.replay_session("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.replay_session("id_3", arg_3)
    result
  """
  def replay_session(replay_id, opts \\ %{}) when is_binary(replay_id) do
    WorkspaceManager.replay_session(replay_id, opts)
  end
end
