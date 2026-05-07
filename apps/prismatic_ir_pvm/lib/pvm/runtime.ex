defmodule PVM.Runtime do
  @moduledoc """
  PVM Runtime state management.

  The Runtime manages execution state during PVM program execution:
  - Register values (artifact storage)
  - Execution context (current instruction, parallel groups)
  - Audit trail (execution history)
  - Error tracking (failures, retries)

  ## Runtime State

  ```elixir
  %PVM.Runtime{
    registers: %{"r1" => data1, "r2" => data2},
    instruction_pointer: 5,
    audit_trail: [event1, event2, ...],
    errors: [],
    metadata: %{started_at: ~U[...], ...}
  }
  ```

  ## Execution Flow

  1. Initialize runtime with empty registers
  2. Execute instructions sequentially
  3. Update registers as instructions complete
  4. Log each instruction execution to audit trail
  5. Handle errors and retries
  6. Return final state with results
  """

  alias PVM.{Instruction, Program}

  @enforce_keys [:program, :registers, :instruction_pointer, :audit_trail]
  defstruct [
    :program,
    :registers,
    :instruction_pointer,
    :audit_trail,
    :errors,
    :metadata,
    :started_at,
    :completed_at,
    :status
  ]

  @type status :: :initialized | :running | :completed | :failed | :paused

  @type audit_event :: %{
          instruction_id: String.t(),
          timestamp: DateTime.t(),
          status: :started | :completed | :failed,
          duration_ms: non_neg_integer() | nil,
          error: String.t() | nil,
          metadata: map()
        }

  @type t :: %__MODULE__{
          program: Program.t(),
          registers: %{String.t() => term()},
          instruction_pointer: non_neg_integer(),
          audit_trail: [audit_event()],
          errors: [String.t()],
          metadata: map(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          status: status()
        }

  @doc """
  Initializes a new runtime for the given PVM program.
  """
  @spec new(Program.t()) :: t()
  def new(%Program{} = program) do
    %__MODULE__{
      program: program,
      registers: initialize_registers(program),
      instruction_pointer: 0,
      audit_trail: [],
      errors: [],
      metadata: %{},
      started_at: nil,
      completed_at: nil,
      status: :initialized
    }
  end

  @doc """
  Marks runtime as started.
  """
  @spec start(t()) :: t()
  def start(%__MODULE__{} = runtime) do
    %{runtime | status: :running, started_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  @doc """
  Marks runtime as completed.
  """
  @spec complete(t()) :: t()
  def complete(%__MODULE__{} = runtime) do
    %{runtime | status: :completed, completed_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  @doc """
  Marks runtime as failed with error.
  """
  @spec fail(t(), String.t()) :: t()
  def fail(%__MODULE__{} = runtime, error) do
    %{
      runtime
      | status: :failed,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        errors: [error | runtime.errors]
    }
  end

  @doc """
  Executes a PVM program (convenience wrapper for PVM.Executor.execute/1).
  """
  @spec execute(Program.t() | t()) :: {:ok, t()} | {:error, String.t()}
  def execute(%Program{} = program) do
    PVM.Executor.execute(program)
  end

  def execute(%__MODULE__{} = runtime) do
    PVM.Executor.execute(runtime.program)
  end

  @doc """
  Gets value from register.
  """
  @spec get_register(t(), String.t()) :: {:ok, term()} | {:error, String.t()}
  def get_register(%__MODULE__{registers: registers}, register_name) do
    case Map.fetch(registers, register_name) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, "Register #{register_name} not found"}
    end
  end

  @doc """
  Gets all registers as a map.
  """
  @spec get_registers(t()) :: map()
  def get_registers(%__MODULE__{registers: registers}), do: registers

  @doc """
  Sets value in register.
  """
  @spec set_register(t(), String.t(), term()) :: t()
  def set_register(%__MODULE__{} = runtime, register_name, value) do
    %{runtime | registers: Map.put(runtime.registers, register_name, value)}
  end

  @doc """
  Optimized register retrieval for high-performance scenarios.
  """
  @spec get_register_optimized(t(), String.t()) :: {:ok, term()} | {:error, :not_found}
  def get_register_optimized(%__MODULE__{registers: registers}, register_name) do
    case Map.fetch(registers, register_name) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, :not_found}
    end
  end

  @doc """
  Optimized register update for high-performance scenarios.
  """
  @spec set_register_optimized(t(), String.t(), term()) :: t()
  def set_register_optimized(%__MODULE__{} = runtime, register_name, value) do
    %{runtime | registers: Map.put(runtime.registers, register_name, value)}
  end

  @doc """
  Increments instruction pointer.
  """
  @spec advance_pointer(t()) :: t()
  def advance_pointer(%__MODULE__{} = runtime) do
    %{runtime | instruction_pointer: runtime.instruction_pointer + 1}
  end

  @doc """
  Gets current instruction.
  """
  @spec current_instruction(t()) :: {:ok, Instruction.t()} | {:error, :end_of_program}
  def current_instruction(%__MODULE__{program: program, instruction_pointer: ip}) do
    if ip < length(program.instructions) do
      {:ok, Enum.at(program.instructions, ip)}
    else
      {:error, :end_of_program}
    end
  end

  @doc """
  Adds audit event to trail.
  """
  @spec log_event(t(), audit_event()) :: t()
  def log_event(%__MODULE__{} = runtime, event) do
    %{runtime | audit_trail: [event | runtime.audit_trail]}
  end

  @doc """
  Creates audit event for instruction start.
  """
  @spec start_event(Instruction.t()) :: audit_event()
  def start_event(%Instruction{} = instruction) do
    %{
      instruction_id: instruction.id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :started,
      duration_ms: nil,
      error: nil,
      metadata: %{op: instruction.op}
    }
  end

  @doc """
  Creates audit event for instruction completion.
  """
  @spec complete_event(Instruction.t(), non_neg_integer()) :: audit_event()
  def complete_event(%Instruction{} = instruction, duration_ms) do
    %{
      instruction_id: instruction.id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :completed,
      duration_ms: duration_ms,
      error: nil,
      metadata: %{op: instruction.op}
    }
  end

  @doc """
  Creates audit event for instruction failure.
  """
  @spec fail_event(Instruction.t(), String.t(), non_neg_integer()) :: audit_event()
  def fail_event(%Instruction{} = instruction, error, duration_ms) do
    %{
      instruction_id: instruction.id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :failed,
      duration_ms: duration_ms,
      error: error,
      metadata: %{op: instruction.op}
    }
  end

  @doc """
  Returns execution statistics.
  """
  @spec stats(t()) :: map()
  def stats(%__MODULE__{} = runtime) do
    completed_events =
      Enum.filter(runtime.audit_trail, fn event -> event.status == :completed end)

    failed_events = Enum.filter(runtime.audit_trail, fn event -> event.status == :failed end)

    total_duration =
      completed_events
      |> Enum.map(& &1.duration_ms)
      |> Enum.reject(&is_nil/1)
      |> Enum.sum()

    %{
      total_instructions: length(runtime.program.instructions),
      completed_instructions: length(completed_events),
      failed_instructions: length(failed_events),
      total_duration_ms: total_duration,
      status: runtime.status,
      started_at: runtime.started_at,
      completed_at: runtime.completed_at
    }
  end

  # Private helpers

  defp initialize_registers(%Program{registers: registers}) do
    # Initialize all registers to nil
    # Handle case where registers might be nil (e.g., in test programs)
    case registers do
      nil -> %{}
      map when is_map(map) -> Map.new(map, fn {_artifact, register_name} -> {register_name, nil} end)
    end
  end
end
