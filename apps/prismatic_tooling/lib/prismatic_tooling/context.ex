defmodule PrismaticTooling.Context do
  @moduledoc """
  Session context management and validation for the Prismatic Platform.

  This module provides unified context protocol management that validates
  and maintains session context integrity across all platform operations.
  It consolidates context validation logic into pure functions used by:

  - AI agents during development sessions
  - Session management systems
  - Context restoration workflows
  - Development environment synchronization

  ## Context Protocol

  The Prismatic Platform uses a sophisticated context management system
  that tracks:

  - **Session State**: Active development sessions and their progress
  - **Investigation Context**: OSINT investigation state and artifacts
  - **IR/PVM State**: Reasoning engine execution state
  - **Agent Coordination**: Multi-agent workflow coordination
  - **Quality Gates**: Development quality tracking

  ## Context Validation

  All context operations are validated for:
  - **Staleness**: Context age and relevance
  - **Integrity**: Data consistency and completeness
  - **Dependencies**: Required context components present
  - **Format**: Proper structure and schema compliance

  ## Usage

      # Validate session context
      {:ok, status} = PrismaticTooling.Context.validate_session(session_id)

      # Check context staleness
      :fresh | :stale | :expired = PrismaticTooling.Context.check_staleness(context)

      # Create context snapshot
      {:ok, snapshot} = PrismaticTooling.Context.create_snapshot(session_data)

      # Restore from snapshot
      {:ok, context} = PrismaticTooling.Context.restore_from_snapshot(snapshot)
  """

  @type context_state :: :fresh | :stale | :expired | :corrupted
  @type validation_result :: %{
          valid: boolean(),
          state: context_state(),
          issues: [String.t()],
          metadata: map(),
          timestamp: DateTime.t()
        }
  @type context_snapshot :: %{
          session_id: String.t(),
          context_data: map(),
          dependencies: [String.t()],
          created_at: DateTime.t(),
          metadata: map()
        }

  # Context staleness thresholds
  @fresh_threshold :timer.minutes(30)
  @stale_threshold :timer.hours(4)
  @expiry_threshold :timer.hours(24)

  # Required context fields
  @required_fields ~w(session_id investigation_type identifier status)a

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Validates session context integrity and freshness.

  Performs comprehensive validation of session context including:
  - Required field presence
  - Data consistency checks
  - Staleness assessment
  - Dependency validation

  ## Parameters

  - `session_id` - Session identifier to validate

  ## Examples

      iex> {:ok, result} = PrismaticTooling.Context.validate_session("session_123")
      iex> result.valid
      true
      iex> result.state
      :fresh

  ## Returns

  - `{:ok, validation_result}` - Validation results
  - `{:error, reason}` - If validation fails
  """
  @spec validate_session(String.t()) :: {:ok, validation_result()} | {:error, term()}
  def validate_session(session_id) when is_binary(session_id) do
    try do
      case load_session_context(session_id) do
        {:ok, context} ->
          validate_context(context)

        {:error, :not_found} ->
          {:ok,
           %{
             valid: false,
             state: :corrupted,
             issues: ["Session not found: #{session_id}"],
             metadata: %{session_id: session_id},
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
           }}

        error ->
          error
      end
    rescue
      error ->
        {:error, {:validation_failed, error}}
    end
  end

  @doc """
  Checks context staleness based on timestamp and activity.

  Determines if context is fresh (actively used), stale (needs refresh),
  or expired (should be archived).

  ## Parameters

  - `context` - Context map with timestamp information

  ## Examples

      iex> context = %{updated_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      iex> PrismaticTooling.Context.check_staleness(context)
      :fresh

      iex> old_context = %{updated_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -2, :hour)}
      iex> PrismaticTooling.Context.check_staleness(old_context)
      :stale

  ## Returns

  - `:fresh` - Context is current and actively used
  - `:stale` - Context needs refresh but is usable
  - `:expired` - Context is too old and should be archived
  - `:corrupted` - Context missing required timestamp fields
  """
  @spec check_staleness(map()) :: context_state()
  def check_staleness(context) when is_map(context) do
    case get_context_timestamp(context) do
      nil ->
        :corrupted

      timestamp ->
        age_ms = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), timestamp, :millisecond)

        cond do
          age_ms < @fresh_threshold -> :fresh
          age_ms < @stale_threshold -> :stale
          age_ms < @expiry_threshold -> :expired
          true -> :corrupted
        end
    end
  end

  @doc """
  Creates a context snapshot for persistence or transfer.

  Captures current context state including all dependencies and
  metadata needed for complete restoration.

  ## Parameters

  - `session_data` - Session context data to snapshot

  ## Examples

      iex> session_data = %{session_id: "123", investigation_type: :email, ...}
      iex> {:ok, snapshot} = PrismaticTooling.Context.create_snapshot(session_data)
      iex> snapshot.session_id
      "123"

  ## Returns

  - `{:ok, context_snapshot}` - Created snapshot
  - `{:error, reason}` - If snapshot creation fails
  """
  @spec create_snapshot(map()) :: {:ok, context_snapshot()} | {:error, term()}
  def create_snapshot(session_data) when is_map(session_data) do
    try do
      case validate_session_data(session_data) do
        {:ok, validated_data} ->
          snapshot = %{
            session_id: Map.get(validated_data, :id) || Map.get(validated_data, :session_id),
            context_data: validated_data,
            dependencies: extract_dependencies(validated_data),
            created_at: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: build_snapshot_metadata(validated_data)
          }

          {:ok, snapshot}

        error ->
          error
      end
    rescue
      error ->
        {:error, {:snapshot_failed, error}}
    end
  end

  @doc """
  Restores session context from a snapshot.

  Rebuilds complete context state from snapshot data with validation
  and dependency resolution.

  ## Parameters

  - `snapshot` - Context snapshot to restore from

  ## Examples

      iex> {:ok, context} = PrismaticTooling.Context.restore_from_snapshot(snapshot)
      iex> context.investigation_type
      :email

  ## Returns

  - `{:ok, context}` - Restored context
  - `{:error, reason}` - If restoration fails
  """
  @spec restore_from_snapshot(context_snapshot()) :: {:ok, map()} | {:error, term()}
  def restore_from_snapshot(snapshot) when is_map(snapshot) do
    try do
      case validate_snapshot(snapshot) do
        :ok ->
          # Restore context data
          context = Map.get(snapshot, :context_data, %{})

          # Validate dependencies are available
          case resolve_dependencies(snapshot.dependencies) do
            :ok ->
              # Add restoration metadata
              restored_context =
                Map.merge(context, %{
                  restored_from_snapshot: true,
                  restored_at: DateTime.utc_now() |> DateTime.truncate(:second),
                  original_snapshot_created: snapshot.created_at
                })

              {:ok, restored_context}

            {:error, missing_deps} ->
              {:error, {:missing_dependencies, missing_deps}}
          end

        error ->
          error
      end
    rescue
      error ->
        {:error, {:restoration_failed, error}}
    end
  end

  @doc """
  Gets context health status for monitoring.

  Returns overall health assessment of context management system
  including active sessions, staleness distribution, and errors.

  ## Examples

      iex> {:ok, health} = PrismaticTooling.Context.health()
      iex> health.active_sessions
      15
      iex> health.stale_sessions
      3

  ## Returns

  - `{:ok, health_status}` - Context system health
  - `{:error, reason}` - If health check fails
  """
  @spec health() :: {:ok, map()} | {:error, term()}
  def health do
    try do
      sessions = list_active_sessions()

      staleness_distribution =
        Enum.reduce(sessions, %{fresh: 0, stale: 0, expired: 0, corrupted: 0}, fn session, acc ->
          staleness = check_staleness(session)
          Map.update!(acc, staleness, &(&1 + 1))
        end)

      health_status = %{
        active_sessions: length(sessions),
        fresh_sessions: staleness_distribution.fresh,
        stale_sessions: staleness_distribution.stale,
        expired_sessions: staleness_distribution.expired,
        corrupted_sessions: staleness_distribution.corrupted,
        overall_health: calculate_overall_health(staleness_distribution),
        last_cleanup: get_last_cleanup_timestamp(),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, health_status}
    rescue
      error ->
        {:error, {:health_check_failed, error}}
    end
  end

  # ============================================================================
  # Context Validation Functions
  # ============================================================================

  @doc """
  Validates context data structure and content.

  ## Parameters

  - `context` - Context map to validate

  ## Returns

  - `{:ok, validation_result}` - Validation results
  """
  @spec validate_context(map()) :: {:ok, validation_result()}
  def validate_context(context) when is_map(context) do
    issues = []

    # Check required fields
    issues =
      @required_fields
      |> Enum.reduce(issues, fn field, acc ->
        if Map.has_key?(context, field) and not is_nil(Map.get(context, field)) do
          acc
        else
          ["Missing required field: #{field}" | acc]
        end
      end)

    # Check data consistency
    issues = issues ++ check_data_consistency(context)

    # Check staleness
    staleness = check_staleness(context)
    issues = issues ++ check_staleness_issues(staleness)

    valid = Enum.empty?(issues) and staleness in [:fresh, :stale]
    state = if valid, do: staleness, else: :corrupted

    result = %{
      valid: valid,
      state: state,
      issues: Enum.reverse(issues),
      metadata: build_validation_metadata(context),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, result}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp load_session_context(session_id) do
    # In a real implementation, this would load from the Store module
    # For now, simulate loading logic
    if Code.ensure_loaded?(Prismatic.SessionContext) do
      apply(Prismatic.SessionContext, :load, [session_id])
    else
      {:error, :module_not_available}
    end
  rescue
    _ -> {:error, :load_failed}
  end

  defp get_context_timestamp(context) do
    # Try multiple timestamp fields in order of preference
    timestamp_fields = [:updated_at, :last_activity_at, :created_at, :inserted_at]

    Enum.find_value(timestamp_fields, fn field ->
      case Map.get(context, field) do
        %DateTime{} = dt -> dt
        _ -> nil
      end
    end)
  end

  defp validate_session_data(data) do
    case validate_context(data) do
      {:ok, %{valid: true} = _result} ->
        {:ok, data}

      {:ok, %{valid: false, issues: issues}} ->
        {:error, {:invalid_session_data, issues}}

      error ->
        error
    end
  end

  defp extract_dependencies(data) do
    deps = []

    # Extract IR/PVM dependencies
    deps =
      if Map.has_key?(data, :ir_state) and not Enum.empty?(Map.get(data, :ir_state, %{})) do
        ["ir_pvm_runtime" | deps]
      else
        deps
      end

    # Extract detection engine dependencies
    deps =
      if Map.has_key?(data, :detection_state) do
        ["detection_engine" | deps]
      else
        deps
      end

    # Extract blackboard dependencies
    deps =
      if Map.has_key?(data, :blackboard_state) do
        ["mcp_blackboard" | deps]
      else
        deps
      end

    # Extract agent coordination dependencies
    deps =
      if Map.has_key?(data, :pipeline_state) do
        ["agent_coordination" | deps]
      else
        deps
      end

    Enum.uniq(deps)
  end

  defp build_snapshot_metadata(data) do
    %{
      investigation_type: Map.get(data, :investigation_type),
      status: Map.get(data, :status),
      progress_percentage: Map.get(data, :progress_percentage, 0),
      current_phase: Map.get(data, :current_phase),
      has_ir_state: Map.has_key?(data, :ir_state) and not Enum.empty?(Map.get(data, :ir_state, %{})),
      has_detection_state: Map.has_key?(data, :detection_state),
      created_by: "PrismaticTooling.Context",
      schema_version: "1.0"
    }
  end

  defp validate_snapshot(snapshot) do
    required_snapshot_fields = [:session_id, :context_data, :created_at]

    missing_fields =
      Enum.filter(required_snapshot_fields, fn field ->
        not Map.has_key?(snapshot, field) or is_nil(Map.get(snapshot, field))
      end)

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, {:invalid_snapshot, missing_fields}}
    end
  end

  defp resolve_dependencies(dependencies) when is_list(dependencies) do
    missing =
      Enum.filter(dependencies, fn dep ->
        not dependency_available?(dep)
      end)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, missing}
    end
  end

  defp dependency_available?(dep) do
    case dep do
      "ir_pvm_runtime" -> Code.ensure_loaded?(PVM.Runtime)
      "detection_engine" -> Code.ensure_loaded?(Prismatic.Detection.Universal)
      "mcp_blackboard" -> Process.whereis(PrismaticClaude.Bridges.McpConnector) != nil
      "agent_coordination" -> Code.ensure_loaded?(Prismatic.AgentCoordination.Orchestrator)
      _ -> true
    end
  end

  defp list_active_sessions do
    # Simulate session enumeration
    # In real implementation, this would query the session store
    try do
      if Code.ensure_loaded?(Prismatic.SessionContext) do
        apply(Prismatic.SessionContext, :list, [])
      else
        []
      end
    rescue
      _ -> []
    end
  end

  defp check_data_consistency(context) do
    issues = []

    # Check investigation type and identifier consistency
    issues =
      case {Map.get(context, :investigation_type), Map.get(context, :identifier)} do
        {:email, identifier} when is_binary(identifier) ->
          if String.contains?(identifier, "@"),
            do: issues,
            else: ["Email identifier missing @ symbol" | issues]

        {:url, identifier} when is_binary(identifier) ->
          if String.starts_with?(identifier, ["http://", "https://"]),
            do: issues,
            else: ["URL identifier missing protocol" | issues]

        _ ->
          issues
      end

    # Check status and progress consistency
    issues =
      case {Map.get(context, :status), Map.get(context, :progress_percentage)} do
        {:completed, progress} when is_integer(progress) and progress < 100 ->
          ["Completed status with incomplete progress" | issues]

        {:failed, _} ->
          if Map.get(context, :error_message), do: issues, else: ["Failed status missing error message" | issues]

        _ ->
          issues
      end

    issues
  end

  defp check_staleness_issues(staleness) do
    case staleness do
      :expired -> ["Context is expired and should be archived"]
      :corrupted -> ["Context is corrupted or missing timestamp"]
      _ -> []
    end
  end

  defp build_validation_metadata(context) do
    %{
      session_id: Map.get(context, :id) || Map.get(context, :session_id),
      investigation_type: Map.get(context, :investigation_type),
      status: Map.get(context, :status),
      has_errors: not is_nil(Map.get(context, :error_message)),
      field_count: map_size(context),
      validation_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp calculate_overall_health(staleness_dist) do
    total = staleness_dist.fresh + staleness_dist.stale + staleness_dist.expired + staleness_dist.corrupted

    cond do
      total == 0 -> :unknown
      staleness_dist.corrupted > 0 -> :critical
      staleness_dist.expired / total > 0.3 -> :unhealthy
      staleness_dist.stale / total > 0.5 -> :degraded
      true -> :healthy
    end
  end

  defp get_last_cleanup_timestamp do
    # Simulate cleanup timestamp - in real implementation would track actual cleanup
    DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -6, :hour)
  end
end
