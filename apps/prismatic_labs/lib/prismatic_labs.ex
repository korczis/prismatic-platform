# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# credo:disable-for-this-file Credo.Check.Refactor.CyclomaticComplexity
# Why: Labs API entry point — sandboxed experimental dev environment.
defmodule PrismaticLabs do
  @moduledoc """
  Prismatic Labs - Sandboxed Development Environment.

  This module provides the main API for creating and managing sandboxed
  lab sessions with resource isolation, monitoring, and execution tracking.

  ## Features

  - Process isolation with resource limits
  - Session lifecycle management
  - Real-time resource monitoring
  - Multiple lab types (playbook, blackboard, lean4, smalltalk, ollama)
  - Comprehensive audit trail

  ## Usage

      # Create a new lab session
      {:ok, session} = PrismaticLabs.create_session(%{
        user_id: user_id,
        lab_type: "lean4",
        classification_level: "public",
        config: %{}
      })

      # Execute code in the session
      {:ok, execution} = PrismaticLabs.execute_in_session(session.id, %{
        execution_type: "prove_theorem",
        input_data: %{
          "operation" => "prove_theorem",
          "theorem" => "2 + 2 = 4",
          "proof" => "by norm_num"
        }
      })

      # Terminate session
      :ok = PrismaticLabs.terminate_session(session.id)
  """

  alias PrismaticLabs.Schemas.{LabExecution, LabSession}
  alias PrismaticLabs.SessionManager

  @doc """
  Creates a new lab session with sandbox isolation.

  ## Parameters
  - `attrs` - Session attributes including user_id, lab_type, config

  ## Returns
  - `{:ok, session}` - Created session
  - `{:error, reason}` - Error during creation
  """
  @spec create_session(map()) :: {:ok, LabSession.t()} | {:error, term()}
  def create_session(attrs) do
    SessionManager.create_session(attrs)
  end

  @doc """
  Gets an active session by ID.

  ## Parameters
  - `session_id` - UUID of the session

  ## Returns
  - `{:ok, session_info}` - Session with sandbox details
  - `{:error, :not_found}` - Session not found
  """
  @spec get_session(binary()) :: {:ok, map()} | {:error, :not_found}
  def get_session(session_id) do
    SessionManager.get_session(session_id)
  end

  @doc """
  Executes code in a sandboxed session.

  ## Parameters
  - `session_id` - UUID of the session
  - `execution_data` - Execution parameters

  ## Returns
  - `{:ok, execution}` - Completed execution with results
  - `{:error, reason}` - Execution failed
  """
  @spec execute_in_session(binary(), map()) :: {:ok, LabExecution.t()} | {:error, term()}
  def execute_in_session(session_id, execution_data) do
    SessionManager.execute_in_session(session_id, execution_data)
  end

  @doc """
  Terminates a lab session and cleans up resources.

  ## Parameters
  - `session_id` - UUID of the session
  - `reason` - Optional termination reason (default: "manual")

  ## Returns
  - `:ok` - Session terminated successfully
  - `{:error, reason}` - Termination failed
  """
  @spec terminate_session(binary(), binary()) :: :ok | {:error, term()}
  def terminate_session(session_id, reason \\ "manual") do
    SessionManager.terminate_session(session_id, reason)
  end

  @doc """
  Lists all active lab sessions on this node.

  ## Returns
  List of session information maps with resource usage.
  """
  @spec list_active_sessions() :: [map()]
  def list_active_sessions do
    SessionManager.list_active_sessions()
  end

  @doc """
  Updates session state and persists changes.

  ## Parameters
  - `session_id` - UUID of the session
  - `state_updates` - Map of state changes

  ## Returns
  - `{:ok, updated_session}` - Updated session
  - `{:error, reason}` - Update failed
  """
  @spec update_session_state(binary(), map()) :: {:ok, LabSession.t()} | {:error, term()}
  def update_session_state(session_id, state_updates) do
    SessionManager.update_session_state(session_id, state_updates)
  end

  @doc """
  Gets current system metrics for all labs.

  ## Returns
  Map with session counts, resource usage, and performance metrics.
  """
  @spec get_system_metrics() :: map()
  def get_system_metrics do
    PrismaticLabs.Telemetry.get_metrics()
  end

  @doc """
  Gets resource usage for a specific sandbox process.

  ## Parameters
  - `sandbox_pid` - Process ID of the sandbox

  ## Returns
  Map with current resource usage (memory, CPU, etc.)
  """
  @spec get_resource_usage(pid()) :: map()
  def get_resource_usage(sandbox_pid) do
    PrismaticLabs.ResourceMonitor.get_process_usage(sandbox_pid)
  end

  @doc """
  Lists all supported lab types.

  ## Returns
  List of supported lab type atoms.
  """
  @spec supported_lab_types() :: [atom()]
  def supported_lab_types do
    [:playbook, :blackboard, :lean4, :smalltalk, :ollama]
  end

  @doc """
  Gets available classification levels.

  ## Returns
  List of classification level atoms.
  """
  @spec classification_levels() :: [atom()]
  def classification_levels do
    [:public, :internal, :confidential, :secret, :top_secret]
  end
end
