defmodule Prismatic.Intelligence.Fusion.WorkflowState do
  @moduledoc """
  Workflow state management for Intelligence Fusion sessions.

  Represents the current state of an intelligence fusion workflow, tracking
  progress through phases, collecting findings, and maintaining state history.

  ## State Phases

  - `:initialized` - Session created, ready to begin
  - `:osint_collection` - OSINT tools executing against target
  - `:dd_processing` - DD entity creation and enrichment
  - `:academy_generation` - Academy case generation from DD entity
  - `:completed` - Workflow successfully completed
  - `:failed` - Workflow failed due to unrecoverable error
  - `:error_recovery` - Attempting to recover from recoverable error

  ## State Transitions

  The workflow follows a strict state machine with validated transitions:

  ```
  initialized
      ↓
  osint_collection ←─┐
      ↓              │
  dd_processing ←─┐  │
      ↓           │  │
  academy_generation │  │
      ↓           │  │
  completed       │  │
                  │  │
  error_recovery ─┴──┘
      ↓
  failed (terminal)
  ```

  ## State History

  Maintains complete history of state transitions for audit and debugging.
  Each transition includes timestamp and metadata.

  ## Evidence Collection

  Accumulates evidence and findings from each phase:
  - OSINT findings from tool execution
  - DD entity data and enrichments
  - Academy case information
  - Error details and recovery attempts
  """

  @enforce_keys [:current_phase, :progress, :state_history]
  defstruct [
    :current_phase,
    :progress,
    :state_history,
    :osint_findings,
    :dd_entity,
    :academy_case,
    :errors,
    :retry_count,
    :pending_events,
    :metadata
  ]

  @type phase ::
          :initialized
          | :osint_collection
          | :dd_processing
          | :academy_generation
          | :completed
          | :failed
          | :error_recovery

  @type state_history_entry :: %{
          phase: phase(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @type osint_finding :: %{
          tool_name: String.t(),
          data: map(),
          confidence: float(),
          execution_time_ms: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @type dd_entity :: %{
          id: String.t(),
          identifier: String.t(),
          identifier_type: atom(),
          status: atom(),
          metadata: map(),
          tags: [String.t()],
          created_at: DateTime.t()
        }

  @type academy_case :: %{
          case_id: String.t(),
          title: String.t(),
          identifier: String.t(),
          identifier_type: atom(),
          difficulty: atom(),
          estimated_duration: pos_integer(),
          case_type: atom(),
          investigation_template: map(),
          success_criteria: map()
        }

  @type error_details :: %{
          type: atom(),
          message: String.t(),
          timestamp: DateTime.t(),
          phase: phase(),
          metadata: map()
        }

  @type t :: %__MODULE__{
          current_phase: phase(),
          progress: float(),
          state_history: [state_history_entry()],
          osint_findings: [osint_finding()],
          dd_entity: dd_entity() | nil,
          academy_case: academy_case() | nil,
          errors: [error_details()],
          retry_count: non_neg_integer(),
          pending_events: [map()],
          metadata: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Create a new workflow state in initialized phase.

  ## Examples

      iex> WorkflowState.new()
      %WorkflowState{
        current_phase: :initialized,
        progress: 0.0,
        state_history: [%{phase: :initialized, timestamp: ~U[...], metadata: %{}}],
        osint_findings: [],
        dd_entity: nil,
        academy_case: nil,
        errors: [],
        retry_count: 0,
        pending_events: [],
        metadata: %{}
      }
  """
  @spec new() :: t()
  def new do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    %__MODULE__{
      current_phase: :initialized,
      progress: 0.0,
      state_history: [
        %{
          phase: :initialized,
          timestamp: timestamp,
          metadata: %{}
        }
      ],
      osint_findings: [],
      dd_entity: nil,
      academy_case: nil,
      errors: [],
      retry_count: 0,
      pending_events: [],
      metadata: %{}
    }
  end

  @doc """
  Create a new workflow state with initial metadata.

  ## Parameters

  - `initial_metadata` - Metadata to include with the initialized state

  ## Examples

      iex> WorkflowState.new(%{target: "test@example.com", user_id: "user123"})
      %WorkflowState{
        current_phase: :initialized,
        metadata: %{target: "test@example.com", user_id: "user123"},
        # ... other fields
      }
  """
  @spec new(map()) :: t()
  def new(initial_metadata) when is_map(initial_metadata) do
    new()
    |> Map.put(:metadata, initial_metadata)
  end

  @doc """
  Transition workflow state to a new phase.

  ## Parameters

  - `workflow_state` - Current workflow state
  - `new_phase` - Target phase to transition to
  - `transition_metadata` - Optional metadata for the transition

  ## Returns

  - Updated workflow state with new phase and history entry

  ## Examples

      iex> state = WorkflowState.new()
      iex> WorkflowState.transition_to(state, :osint_collection, %{tools: ["email-intel"]})
      %WorkflowState{
        current_phase: :osint_collection,
        progress: 0.25,
        state_history: [
          %{phase: :osint_collection, timestamp: ~U[...], metadata: %{tools: ["email-intel"]}},
          %{phase: :initialized, timestamp: ~U[...], metadata: %{}}
        ],
        # ... other fields updated
      }
  """
  @spec transition_to(t(), phase(), map()) :: t()
  def transition_to(workflow_state, new_phase, transition_metadata \\ %{}) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    # Create new state history entry
    new_history_entry = %{
      phase: new_phase,
      timestamp: timestamp,
      metadata: transition_metadata
    }

    # Calculate new progress
    new_progress = calculate_progress_for_phase(new_phase)

    # Update workflow state.
    #
    # transition_metadata is merged into metadata as well as recorded in history: callers
    # pass it to describe the transition (active_tools, osint_params, error_reason ...) and
    # then read it back off the session. Recording it only in state_history made
    # update_session_state/3's metadata argument silently inert.
    %{
      workflow_state
      | current_phase: new_phase,
        progress: new_progress,
        state_history: [new_history_entry | workflow_state.state_history],
        metadata: Map.merge(workflow_state.metadata, transition_metadata)
    }
  end

  @doc """
  Update workflow state metadata without changing phase.

  ## Parameters

  - `workflow_state` - Current workflow state
  - `new_metadata` - Metadata to merge with existing metadata

  ## Returns

  - Updated workflow state with merged metadata

  ## Examples

      iex> state = WorkflowState.new(%{initial: "data"})
      iex> WorkflowState.update_metadata(state, %{additional: "info", count: 42})
      %WorkflowState{
        metadata: %{initial: "data", additional: "info", count: 42},
        # ... other fields unchanged
      }
  """
  @spec update_metadata(t(), map()) :: t()
  def update_metadata(workflow_state, new_metadata) when is_map(new_metadata) do
    updated_metadata = Map.merge(workflow_state.metadata, new_metadata)
    %{workflow_state | metadata: updated_metadata}
  end

  @doc """
  Add OSINT finding to workflow state.

  ## Parameters

  - `workflow_state` - Current workflow state
  - `finding` - OSINT finding to add

  ## Returns

  - Updated workflow state with finding added
  """
  @spec add_osint_finding(t(), osint_finding()) :: t()
  def add_osint_finding(workflow_state, finding) do
    updated_findings = [finding | workflow_state.osint_findings]
    %{workflow_state | osint_findings: updated_findings}
  end

  @doc """
  Set DD entity in workflow state.

  ## Parameters

  - `workflow_state` - Current workflow state
  - `entity` - DD entity to set

  ## Returns

  - Updated workflow state with DD entity
  """
  @spec set_dd_entity(t(), dd_entity()) :: t()
  def set_dd_entity(workflow_state, entity) do
    %{workflow_state | dd_entity: entity}
  end

  @doc """
  Set Academy case in workflow state.

  ## Parameters

  - `workflow_state` - Current workflow state
  - `academy_case` - Academy case to set

  ## Returns

  - Updated workflow state with Academy case
  """
  @spec set_academy_case(t(), academy_case()) :: t()
  def set_academy_case(workflow_state, academy_case) do
    %{workflow_state | academy_case: academy_case}
  end

  @doc """
  Add error to workflow state.

  ## Parameters

  - `workflow_state` - Current workflow state
  - `error_type` - Type of error that occurred
  - `error_message` - Error message description
  - `error_metadata` - Additional error metadata

  ## Returns

  - Updated workflow state with error recorded
  """
  @spec add_error(t(), atom(), String.t(), map()) :: t()
  def add_error(workflow_state, error_type, error_message, error_metadata \\ %{}) do
    error_details = %{
      type: error_type,
      message: error_message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      phase: workflow_state.current_phase,
      metadata: error_metadata
    }

    updated_errors = [error_details | workflow_state.errors]
    %{workflow_state | errors: updated_errors}
  end

  @doc """
  Increment retry count for workflow state.

  ## Parameters

  - `workflow_state` - Current workflow state

  ## Returns

  - Updated workflow state with incremented retry count
  """
  @spec increment_retry_count(t()) :: t()
  def increment_retry_count(workflow_state) do
    %{workflow_state | retry_count: workflow_state.retry_count + 1}
  end

  @doc """
  Reset retry count to zero.

  ## Parameters

  - `workflow_state` - Current workflow state

  ## Returns

  - Updated workflow state with reset retry count
  """
  @spec reset_retry_count(t()) :: t()
  def reset_retry_count(workflow_state) do
    %{workflow_state | retry_count: 0}
  end

  @doc """
  Add pending event to workflow state.

  Pending events are used to handle out-of-order event processing.

  ## Parameters

  - `workflow_state` - Current workflow state
  - `event` - Event to queue as pending

  ## Returns

  - Updated workflow state with pending event added
  """
  @spec add_pending_event(t(), map()) :: t()
  def add_pending_event(workflow_state, event) do
    updated_pending = [event | workflow_state.pending_events]
    %{workflow_state | pending_events: updated_pending}
  end

  @doc """
  Clear all pending events from workflow state.

  ## Parameters

  - `workflow_state` - Current workflow state

  ## Returns

  - Updated workflow state with no pending events
  """
  @spec clear_pending_events(t()) :: t()
  def clear_pending_events(workflow_state) do
    %{workflow_state | pending_events: []}
  end

  @doc """
  Get the duration of the workflow so far.

  ## Parameters

  - `workflow_state` - Current workflow state

  ## Returns

  - Duration in seconds since workflow started
  """
  @spec get_workflow_duration_seconds(t()) :: non_neg_integer()
  def get_workflow_duration_seconds(workflow_state) do
    case List.last(workflow_state.state_history) do
      nil ->
        0

      oldest_entry ->
        current_time = DateTime.utc_now()
        DateTime.diff(current_time, oldest_entry.timestamp, :second)
    end
  end

  @doc """
  Get the current phase duration in seconds.

  ## Parameters

  - `workflow_state` - Current workflow state

  ## Returns

  - Duration of current phase in seconds
  """
  @spec get_current_phase_duration_seconds(t()) :: non_neg_integer()
  def get_current_phase_duration_seconds(workflow_state) do
    case List.first(workflow_state.state_history) do
      nil ->
        0

      current_entry ->
        current_time = DateTime.utc_now()
        DateTime.diff(current_time, current_entry.timestamp, :second)
    end
  end

  @doc """
  Check if workflow state is in a terminal phase.

  ## Parameters

  - `workflow_state` - Current workflow state

  ## Returns

  - `true` if in terminal phase, `false` otherwise
  """
  @spec is_terminal_phase?(t()) :: boolean()
  def is_terminal_phase?(workflow_state) do
    workflow_state.current_phase in [:completed, :failed]
  end

  @doc """
  Check if workflow state is in an error state.

  ## Parameters

  - `workflow_state` - Current workflow state

  ## Returns

  - `true` if in error state, `false` otherwise
  """
  @spec is_error_phase?(t()) :: boolean()
  def is_error_phase?(workflow_state) do
    workflow_state.current_phase in [:failed, :error_recovery]
  end

  @doc """
  Get summary statistics for workflow state.

  ## Parameters

  - `workflow_state` - Current workflow state

  ## Returns

  - Map containing summary statistics
  """
  @spec get_summary_stats(t()) :: map()
  def get_summary_stats(workflow_state) do
    %{
      current_phase: workflow_state.current_phase,
      progress: workflow_state.progress,
      total_duration_seconds: get_workflow_duration_seconds(workflow_state),
      current_phase_duration_seconds: get_current_phase_duration_seconds(workflow_state),
      osint_findings_count: length(workflow_state.osint_findings),
      has_dd_entity: !is_nil(workflow_state.dd_entity),
      has_academy_case: !is_nil(workflow_state.academy_case),
      error_count: length(workflow_state.errors),
      retry_count: workflow_state.retry_count,
      pending_events_count: length(workflow_state.pending_events),
      state_transitions_count: length(workflow_state.state_history),
      is_terminal: is_terminal_phase?(workflow_state),
      is_error_state: is_error_phase?(workflow_state)
    }
  end

  @doc """
  Convert workflow state to a map for serialization.

  ## Parameters

  - `workflow_state` - Current workflow state

  ## Returns

  - Map representation of workflow state
  """
  @spec to_map(t()) :: map()
  def to_map(workflow_state) do
    Map.from_struct(workflow_state)
  end

  @doc """
  Create workflow state from a map (deserialization).

  ## Parameters

  - `state_map` - Map containing workflow state data

  ## Returns

  - `{:ok, workflow_state}` if valid
  - `{:error, reason}` if invalid
  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  def from_map(state_map) when is_map(state_map) do
    workflow_state = struct(__MODULE__, state_map)

    case validate_workflow_state(workflow_state) do
      :ok -> {:ok, workflow_state}
      {:error, reason} -> {:error, reason}
    end
  rescue
    error -> {:error, {:deserialization_error, error}}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp calculate_progress_for_phase(phase) do
    case phase do
      :initialized -> 0.0
      :osint_collection -> 0.25
      :dd_processing -> 0.5
      :academy_generation -> 0.75
      :completed -> 1.0
      :failed -> 0.0
      :error_recovery -> 0.1
    end
  end

  defp validate_workflow_state(workflow_state) do
    validations = [
      {:current_phase, &valid_phase?/1},
      {:progress, &valid_progress?/1},
      {:state_history, &valid_state_history?/1},
      {:osint_findings, &valid_osint_findings?/1},
      {:errors, &valid_errors?/1},
      {:retry_count, &valid_retry_count?/1},
      {:pending_events, &valid_pending_events?/1},
      {:metadata, &is_map/1}
    ]

    case Enum.find(validations, fn {field, validator} ->
           field_value = Map.get(workflow_state, field)
           !validator.(field_value)
         end) do
      nil -> :ok
      {field, _validator} -> {:error, {:invalid_field, field}}
    end
  end

  defp valid_phase?(phase) do
    phase in [
      :initialized,
      :osint_collection,
      :dd_processing,
      :academy_generation,
      :completed,
      :failed,
      :error_recovery
    ]
  end

  defp valid_progress?(progress) do
    is_number(progress) and progress >= 0.0 and progress <= 1.0
  end

  defp valid_state_history?(history) do
    is_list(history) and history != [] and
      Enum.all?(history, &valid_history_entry?/1)
  end

  defp valid_history_entry?(entry) do
    is_map(entry) and
      Map.has_key?(entry, :phase) and
      Map.has_key?(entry, :timestamp) and
      Map.has_key?(entry, :metadata) and
      valid_phase?(entry.phase) and
      is_map(entry.metadata)
  end

  defp valid_osint_findings?(findings) do
    is_list(findings) and Enum.all?(findings, &valid_osint_finding?/1)
  end

  defp valid_osint_finding?(finding) do
    is_map(finding) and
      Map.has_key?(finding, :tool_name) and
      Map.has_key?(finding, :data) and
      Map.has_key?(finding, :confidence) and
      is_binary(finding.tool_name) and
      is_map(finding.data) and
      is_number(finding.confidence) and
      finding.confidence >= 0.0 and finding.confidence <= 1.0
  end

  defp valid_errors?(errors) do
    is_list(errors) and Enum.all?(errors, &valid_error?/1)
  end

  defp valid_error?(error) do
    is_map(error) and
      Map.has_key?(error, :type) and
      Map.has_key?(error, :message) and
      Map.has_key?(error, :timestamp) and
      Map.has_key?(error, :phase) and
      is_atom(error.type) and
      is_binary(error.message) and
      valid_phase?(error.phase)
  end

  defp valid_retry_count?(count) do
    is_integer(count) and count >= 0
  end

  defp valid_pending_events?(events) do
    is_list(events) and Enum.all?(events, &is_map/1)
  end
end
