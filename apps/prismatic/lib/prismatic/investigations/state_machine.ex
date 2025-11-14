defmodule Prismatic.Investigations.StateMachine do
  @moduledoc """
  State machine for epistemic run lifecycle transitions.

  Enforces valid phase transitions and status changes for investigation runs,
  ensuring data integrity and preventing invalid state progressions.

  ## State Diagram

  ```
  pending → initializing → collecting → analyzing → validating → synthesizing → completed
                ↓             ↓            ↓            ↓             ↓              ↓
              failed        failed       failed       failed        failed       failed
                ↓             ↓            ↓            ↓             ↓              ↓
            cancelled     cancelled    cancelled    cancelled     cancelled    cancelled
  ```

  ## Phase Progression

  1. **pending** - Run created, waiting to start
  2. **initializing** - Setting up agents and MCP context
  3. **collecting** - Agents gathering OSINT data
  4. **analyzing** - Processing and cross-referencing data
  5. **validating** - Confidence scoring and verification
  6. **synthesizing** - Generating final report
  7. **completed** - Run finished successfully
  8. **failed** - Run encountered unrecoverable error
  9. **cancelled** - Run manually cancelled by user

  ## Usage

      iex> StateMachine.validate_transition(:pending, :initializing)
      :ok

      iex> StateMachine.validate_transition(:collecting, :completed)
      {:error, :invalid_transition}

      iex> StateMachine.next_phase(:collecting)
      {:ok, :analyzing}
  """

  @type status ::
          :pending
          | :initializing
          | :collecting
          | :analyzing
          | :validating
          | :synthesizing
          | :completed
          | :failed
          | :cancelled

  @type phase :: :init | :collecting | :analyzing | :validating | :synthesizing | :done

  ## Valid Transitions

  @valid_transitions %{
    # From pending
    pending: [:initializing, :cancelled],

    # From initializing
    initializing: [:collecting, :failed, :cancelled],

    # From collecting
    collecting: [:analyzing, :failed, :cancelled],

    # From analyzing
    analyzing: [:validating, :failed, :cancelled],

    # From validating
    validating: [:synthesizing, :failed, :cancelled],

    # From synthesizing
    synthesizing: [:completed, :failed, :cancelled],

    # Terminal states (no transitions)
    completed: [],
    failed: [],
    cancelled: []
  }

  ## Phase Progression Order

  @phase_order [:init, :collecting, :analyzing, :validating, :synthesizing, :done]

  @doc """
  Validate if transition from current status to target status is allowed.

  ## Examples

      iex> StateMachine.validate_transition(:pending, :initializing)
      :ok

      iex> StateMachine.validate_transition(:collecting, :completed)
      {:error, :invalid_transition}

      iex> StateMachine.validate_transition(:completed, :analyzing)
      {:error, :terminal_state}
  """
  @spec validate_transition(status(), status()) :: :ok | {:error, atom()}
  def validate_transition(current_status, target_status) do
    case Map.get(@valid_transitions, current_status) do
      nil ->
        {:error, :unknown_status}

      [] ->
        {:error, :terminal_state}

      allowed_transitions ->
        if target_status in allowed_transitions do
          :ok
        else
          {:error, :invalid_transition}
        end
    end
  end

  @doc """
  Get next phase in progression sequence.

  ## Examples

      iex> StateMachine.next_phase(:collecting)
      {:ok, :analyzing}

      iex> StateMachine.next_phase(:done)
      {:error, :final_phase}

      iex> StateMachine.next_phase(:unknown)
      {:error, :invalid_phase}
  """
  @spec next_phase(phase()) :: {:ok, phase()} | {:error, atom()}
  def next_phase(current_phase) do
    case Enum.find_index(@phase_order, &(&1 == current_phase)) do
      nil ->
        {:error, :invalid_phase}

      index when index == length(@phase_order) - 1 ->
        {:error, :final_phase}

      index ->
        {:ok, Enum.at(@phase_order, index + 1)}
    end
  end

  @doc """
  Get previous phase in progression sequence.

  ## Examples

      iex> StateMachine.previous_phase(:analyzing)
      {:ok, :collecting}

      iex> StateMachine.previous_phase(:init)
      {:error, :initial_phase}
  """
  @spec previous_phase(phase()) :: {:ok, phase()} | {:error, atom()}
  def previous_phase(current_phase) do
    case Enum.find_index(@phase_order, &(&1 == current_phase)) do
      nil ->
        {:error, :invalid_phase}

      0 ->
        {:error, :initial_phase}

      index ->
        {:ok, Enum.at(@phase_order, index - 1)}
    end
  end

  @doc """
  Calculate completion percentage for given phase.

  ## Examples

      iex> StateMachine.phase_completion(:init)
      0

      iex> StateMachine.phase_completion(:collecting)
      20

      iex> StateMachine.phase_completion(:synthesizing)
      80

      iex> StateMachine.phase_completion(:done)
      100
  """
  @spec phase_completion(phase()) :: integer()
  def phase_completion(phase) do
    case Enum.find_index(@phase_order, &(&1 == phase)) do
      nil -> 0
      index -> div(index * 100, length(@phase_order) - 1)
    end
  end

  @doc """
  Check if status is terminal (no further transitions allowed).

  ## Examples

      iex> StateMachine.terminal?(:completed)
      true

      iex> StateMachine.terminal?(:failed)
      true

      iex> StateMachine.terminal?(:collecting)
      false
  """
  @spec terminal?(status()) :: boolean()
  def terminal?(status) do
    case Map.get(@valid_transitions, status) do
      [] -> true
      _ -> false
    end
  end

  @doc """
  Get all allowed transitions from current status.

  ## Examples

      iex> StateMachine.allowed_transitions(:pending)
      [:initializing, :cancelled]

      iex> StateMachine.allowed_transitions(:completed)
      []
  """
  @spec allowed_transitions(status()) :: [status()]
  def allowed_transitions(status) do
    Map.get(@valid_transitions, status, [])
  end

  @doc """
  Map phase to corresponding status.

  Handles both StateMachine phases and EpistemicRun phases.

  ## Examples

      iex> StateMachine.phase_to_status(:collecting)
      :collecting

      iex> StateMachine.phase_to_status(:init)
      :initializing

      iex> StateMachine.phase_to_status(:osint_collection)
      :collecting

      iex> StateMachine.phase_to_status(:complete)
      :completed
  """
  @spec phase_to_status(atom()) :: status()
  # StateMachine phases
  def phase_to_status(:init), do: :initializing
  def phase_to_status(:done), do: :completed
  def phase_to_status(:collecting), do: :collecting
  def phase_to_status(:analyzing), do: :analyzing
  def phase_to_status(:validating), do: :validating
  def phase_to_status(:synthesizing), do: :synthesizing
  # EpistemicRun phases
  def phase_to_status(:osint_collection), do: :collecting
  def phase_to_status(:ir_analysis), do: :analyzing
  def phase_to_status(:quality_validation), do: :validating
  def phase_to_status(:report_synthesis), do: :synthesizing
  def phase_to_status(:complete), do: :completed

  @doc """
  Check if run can be cancelled from current status.

  ## Examples

      iex> StateMachine.cancellable?(:collecting)
      true

      iex> StateMachine.cancellable?(:completed)
      false
  """
  @spec cancellable?(status()) :: boolean()
  def cancellable?(status) do
    :cancelled in allowed_transitions(status)
  end
end
