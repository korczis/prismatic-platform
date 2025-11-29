defmodule Prismatic.Orchestrator.SessionInvariants do
  @moduledoc """
  Session-specific invariant validations for orchestration pipeline.

  Validates session state, context integrity, and lifecycle consistency
  to ensure sessions maintain valid states throughout their execution.

  ## Invariants Enforced

  1. **State Consistency** - Session state transitions follow valid lifecycle
  2. **Context Integrity** - Session context contains required fields and valid data
  3. **Lifecycle Validity** - Created/updated timestamps are consistent
  4. **ID Format** - Session ID follows deterministic UUID format
  5. **Metadata Completeness** - Required metadata fields are present

  ## Examples

      # Valid session
      {:ok, _} = SessionInvariants.validate(%{
        id: "sess-12345",
        status: :running,
        context: %{analyst: "john.doe"},
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

      # Invalid session (missing context)
      {:error, violations} = SessionInvariants.validate(%{
        id: "invalid-id",
        status: :unknown
      })

  """

  # Valid session states
  @valid_states [
    :pending,
    :initializing,
    :running,
    :suspended,
    :completed,
    :failed,
    :cancelled,
    :archived
  ]

  # State transition rules (from_state => [allowed_next_states])
  @valid_transitions %{
    :pending => [:initializing, :cancelled],
    :initializing => [:running, :failed, :cancelled],
    :running => [:suspended, :completed, :failed, :cancelled],
    :suspended => [:running, :cancelled],
    :completed => [:archived],
    :failed => [:archived],
    :cancelled => [:archived],
    # Terminal state
    :archived => []
  }

  # Required context fields for different session types
  @required_context_fields %{
    investigation: [:identifier, :identifier_type, :analyst],
    orchestration: [:orchestrator_id, :priority],
    general: [:created_by]
  }

  @doc """
  Validate session data against all session invariants.

  Returns `:ok` if all validations pass, or `{:error, violations}` with detailed
  violation information for debugging and audit purposes.
  """
  @spec validate(map(), keyword()) :: :ok | {:error, [map()]}
  def validate(session_data, opts \\ []) do
    validations = [
      &validate_session_structure/2,
      &validate_session_id/2,
      &validate_session_state/2,
      &validate_context_integrity/2,
      &validate_lifecycle_consistency/2,
      &validate_metadata_completeness/2
    ]

    violations =
      Enum.reduce(validations, [], fn validator, acc ->
        case validator.(session_data, opts) do
          :ok -> acc
          {:error, new_violations} -> acc ++ new_violations
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  @doc """
  Validate session state transition from current state to target state.

  Ensures state transitions follow the valid session lifecycle and prevents
  invalid state changes that could corrupt the session.
  """
  @spec validate_state_transition(atom(), atom()) :: :ok | {:error, map()}
  def validate_state_transition(from_state, to_state) do
    allowed_states = Map.get(@valid_transitions, from_state, [])

    if to_state in allowed_states do
      :ok
    else
      {:error,
       %{
         type: :invalid_state_transition,
         severity: :critical,
         description: "Invalid state transition from #{from_state} to #{to_state}",
         context: %{
           from_state: from_state,
           to_state: to_state,
           allowed_states: allowed_states
         },
         suggested_fix: "Use one of the allowed next states: #{inspect(allowed_states)}"
       }}
    end
  end

  @doc """
  Check if session context contains all required fields for the session type.
  """
  @spec validate_context_fields(map(), atom()) :: :ok | {:error, map()}
  def validate_context_fields(context, session_type)
      when session_type in [:investigation, :orchestration, :general] do
    required_fields = Map.get(@required_context_fields, session_type, [])
    missing_fields = Enum.reject(required_fields, &Map.has_key?(context, &1))

    case missing_fields do
      [] ->
        :ok

      missing ->
        {:error,
         %{
           type: :missing_context_fields,
           severity: :high,
           description: "Missing required context fields for #{session_type} session",
           context: %{
             session_type: session_type,
             missing_fields: missing,
             required_fields: required_fields,
             provided_fields: Map.keys(context)
           },
           suggested_fix: "Add missing fields: #{inspect(missing)}"
         }}
    end
  end

  def validate_context_fields(_context, invalid_type) do
    {:error,
     %{
       type: :invalid_session_type,
       severity: :high,
       description: "Invalid session type: #{inspect(invalid_type)}",
       context: %{
         provided_type: invalid_type,
         valid_types: Map.keys(@required_context_fields)
       },
       suggested_fix: "Use one of: #{inspect(Map.keys(@required_context_fields))}"
     }}
  end

  # ============================================================================
  # Private Validation Functions
  # ============================================================================

  defp validate_session_structure(session_data, _opts) do
    required_fields = [:id, :status]
    missing_fields = Enum.reject(required_fields, &Map.has_key?(session_data, &1))

    case missing_fields do
      [] ->
        :ok

      missing ->
        {:error,
         [
           %{
             type: :missing_required_fields,
             severity: :critical,
             description: "Session missing required fields",
             context: %{
               missing_fields: missing,
               required_fields: required_fields,
               provided_fields: Map.keys(session_data)
             },
             suggested_fix: "Add required fields: #{inspect(missing)}"
           }
         ]}
    end
  end

  defp validate_session_id(%{id: id}, _opts) when is_binary(id) do
    # Session IDs should follow deterministic UUID format: "sess-{uuid}"
    case Regex.match?(~r/^sess-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/, id) do
      true ->
        :ok

      false ->
        {:error,
         [
           %{
             type: :invalid_session_id_format,
             severity: :high,
             description: "Session ID does not follow required format",
             context: %{
               provided_id: id,
               required_format: "sess-{uuid}",
               example: "sess-01234567-89ab-cdef-0123-456789abcdef"
             },
             suggested_fix: "Use DeterministicUUID.generate/1 with 'session:' prefix"
           }
         ]}
    end
  end

  defp validate_session_id(session_data, _opts) do
    {:error,
     [
       %{
         type: :missing_session_id,
         severity: :critical,
         description: "Session ID is missing or not a string",
         context: %{
           provided_data: session_data,
           id_field: Map.get(session_data, :id, :missing)
         },
         suggested_fix: "Provide a valid session ID as a string"
       }
     ]}
  end

  defp validate_session_state(%{status: status}, _opts) do
    if status in @valid_states do
      :ok
    else
      {:error,
       [
         %{
           type: :invalid_session_state,
           severity: :high,
           description: "Session has invalid status",
           context: %{
             provided_status: status,
             valid_states: @valid_states
           },
           suggested_fix: "Use one of the valid states: #{inspect(@valid_states)}"
         }
       ]}
    end
  end

  defp validate_session_state(session_data, _opts) do
    {:error,
     [
       %{
         type: :missing_session_status,
         severity: :critical,
         description: "Session status is missing",
         context: %{
           provided_data: session_data
         },
         suggested_fix: "Add a 'status' field with one of: #{inspect(@valid_states)}"
       }
     ]}
  end

  defp validate_context_integrity(%{context: context}, opts) when is_map(context) do
    # Determine session type from context or options
    session_type =
      Keyword.get(
        opts,
        :session_type,
        cond do
          Map.has_key?(context, :identifier) -> :investigation
          Map.has_key?(context, :orchestrator_id) -> :orchestration
          true -> :general
        end
      )

    validate_context_fields(context, session_type)
  end

  defp validate_context_integrity(session_data, _opts) do
    context_value = Map.get(session_data, :context, :missing)

    {:error,
     [
       %{
         type: :invalid_context,
         severity: :high,
         description: "Session context is missing or not a map",
         context: %{
           provided_context: context_value
         },
         suggested_fix: "Provide a valid context map with required fields"
       }
     ]}
  end

  defp validate_lifecycle_consistency(session_data, _opts) do
    created_at = Map.get(session_data, :created_at)
    updated_at = Map.get(session_data, :updated_at)

    violations = []

    # Check if timestamps are present
    violations =
      if is_nil(created_at) do
        [
          %{
            type: :missing_created_timestamp,
            severity: :medium,
            description: "Session missing created_at timestamp",
            context: %{provided_data: session_data},
            suggested_fix: "Add created_at timestamp"
          }
          | violations
        ]
      else
        violations
      end

    violations =
      if is_nil(updated_at) do
        [
          %{
            type: :missing_updated_timestamp,
            severity: :medium,
            description: "Session missing updated_at timestamp",
            context: %{provided_data: session_data},
            suggested_fix: "Add updated_at timestamp"
          }
          | violations
        ]
      else
        violations
      end

    # Check timestamp consistency (updated_at >= created_at)
    violations =
      if not is_nil(created_at) and not is_nil(updated_at) do
        case DateTime.compare(updated_at, created_at) do
          # updated_at > created_at (good)
          :gt ->
            violations

          # updated_at == created_at (acceptable)
          :eq ->
            violations

          :lt ->
            [
              %{
                type: :invalid_timestamp_order,
                severity: :high,
                description: "updated_at is before created_at",
                context: %{
                  created_at: created_at,
                  updated_at: updated_at
                },
                suggested_fix: "Ensure updated_at >= created_at"
              }
              | violations
            ]
        end
      else
        violations
      end

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp validate_metadata_completeness(session_data, opts) do
    # Check for optional but recommended metadata fields
    recommended_fields = [:priority, :tags, :analyst, :description]
    missing_recommended = Enum.reject(recommended_fields, &Map.has_key?(session_data, &1))

    # Only warn about missing recommended fields in strict mode
    if Keyword.get(opts, :strict, true) and length(missing_recommended) > 0 do
      {:error,
       [
         %{
           type: :missing_recommended_metadata,
           severity: :low,
           description: "Session missing recommended metadata fields",
           context: %{
             missing_recommended: missing_recommended,
             recommended_fields: recommended_fields
           },
           suggested_fix: "Consider adding: #{inspect(missing_recommended)}"
         }
       ]}
    else
      :ok
    end
  end
end
