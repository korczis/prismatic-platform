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

  alias PVM.{Program, Instruction}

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
  @doc """
  Executes new.

    iex> PVM.Runtime.new(match_1)
    result

    iex> PVM.Runtime.new(match_2)
    result

    iex> PVM.Runtime.new(match_3)
    result
  """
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
  @doc """
  Executes start.

    iex> PVM.Runtime.start(match_1)
    result

    iex> PVM.Runtime.start(match_2)
    result

    iex> PVM.Runtime.start(match_3)
    result
  """
  def start(%__MODULE__{} = runtime) do
    %{runtime | status: :running, started_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  @doc """
  Marks runtime as completed.
  """
  @spec complete(t()) :: t()
  @doc """
  Executes complete.

    iex> PVM.Runtime.complete(match_1)
    result

    iex> PVM.Runtime.complete(match_2)
    result

    iex> PVM.Runtime.complete(match_3)
    result
  """
  def complete(%__MODULE__{} = runtime) do
    %{runtime | status: :completed, completed_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  @doc """
  Marks runtime as failed with error.
  """
  @spec fail(t(), String.t()) :: t()
  @doc """
  Executes fail.

    iex> PVM.Runtime.fail(match_1, arg_1)
    result

    iex> PVM.Runtime.fail(match_2, arg_2)
    result

    iex> PVM.Runtime.fail(match_3, arg_3)
    result
  """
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
  @doc """
  Executes execute.

    iex> PVM.Runtime.execute(match_1)
    result

    iex> PVM.Runtime.execute(match_2)
    result

    iex> PVM.Runtime.execute(match_3)
    result
  """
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
  @doc """
  Gets register from nil struct and given register name.

    iex> PVM.Runtime.get_register(%nil{}, "name_1")
    {:ok, result}

    iex> PVM.Runtime.get_register(%nil{}, "name_2")
    {:ok, result}

    iex> PVM.Runtime.get_register(%nil{}, "name_3")
    {:ok, result}
  """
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
  @doc """
  Gets registers from nil struct.

    iex> PVM.Runtime.get_registers(%nil{})
    {:ok, result}

    iex> PVM.Runtime.get_registers(%nil{})
    {:ok, result}

    iex> PVM.Runtime.get_registers(%nil{})
    {:ok, result}
  """
  def get_registers(%__MODULE__{registers: registers}), do: registers

  @doc """
  Sets value in register.
  """
  @spec set_register(t(), String.t(), term()) :: t()
  @doc """
  Sets register given register name and given value.

    iex> PVM.Runtime.set_register(match_1, "name_1", arg_1)
    result

    iex> PVM.Runtime.set_register(match_2, "name_2", arg_2)
    result

    iex> PVM.Runtime.set_register(match_3, "name_3", arg_3)
    result
  """
  def set_register(%__MODULE__{} = runtime, register_name, value) do
    %{runtime | registers: Map.put(runtime.registers, register_name, value)}
  end

  @doc """
  Optimized register retrieval for high-performance scenarios.
  """
  @spec get_register_optimized(t(), String.t()) :: {:ok, term()} | {:error, :not_found}
  @doc """
  Gets register optimized from nil struct and given register name.

    iex> PVM.Runtime.get_register_optimized(%nil{}, "name_1")
    {:ok, result}

    iex> PVM.Runtime.get_register_optimized(%nil{}, "name_2")
    {:ok, result}

    iex> PVM.Runtime.get_register_optimized(%nil{}, "name_3")
    {:ok, result}
  """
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
  @doc """
  Sets register optimized given register name and given value.

    iex> PVM.Runtime.set_register_optimized(match_1, "name_1", arg_1)
    result

    iex> PVM.Runtime.set_register_optimized(match_2, "name_2", arg_2)
    result

    iex> PVM.Runtime.set_register_optimized(match_3, "name_3", arg_3)
    result
  """
  def set_register_optimized(%__MODULE__{} = runtime, register_name, value) do
    %{runtime | registers: Map.put(runtime.registers, register_name, value)}
  end

  @doc """
  Increments instruction pointer.
  """
  @spec advance_pointer(t()) :: t()
  @doc """
  Executes advance pointer.

    iex> PVM.Runtime.advance_pointer(match_1)
    result

    iex> PVM.Runtime.advance_pointer(match_2)
    result

    iex> PVM.Runtime.advance_pointer(match_3)
    result
  """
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
  @doc """
  Executes log event.

    iex> PVM.Runtime.log_event(match_1, arg_1)
    result

    iex> PVM.Runtime.log_event(match_2, arg_2)
    result

    iex> PVM.Runtime.log_event(match_3, arg_3)
    result
  """
  def log_event(%__MODULE__{} = runtime, event) do
    %{runtime | audit_trail: [event | runtime.audit_trail]}
  end

  @doc """
  Creates audit event for instruction start.
  """
  @spec start_event(Instruction.t()) :: audit_event()
  @doc """
  Starts event.

    iex> PVM.Runtime.start_event(match_1)
    result

    iex> PVM.Runtime.start_event(match_2)
    result

    iex> PVM.Runtime.start_event(match_3)
    result
  """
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
  @doc """
  Executes complete event.

    iex> PVM.Runtime.complete_event(match_1, arg_1)
    result

    iex> PVM.Runtime.complete_event(match_2, arg_2)
    result

    iex> PVM.Runtime.complete_event(match_3, arg_3)
    result
  """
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
  @doc """
  Executes fail event.

    iex> PVM.Runtime.fail_event(match_1, arg_1, arg_1)
    result

    iex> PVM.Runtime.fail_event(match_2, arg_2, arg_2)
    result

    iex> PVM.Runtime.fail_event(match_3, arg_3, arg_3)
    result
  """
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
  @doc """
  Executes stats.

    iex> PVM.Runtime.stats(match_1)
    result

    iex> PVM.Runtime.stats(match_2)
    result

    iex> PVM.Runtime.stats(match_3)
    result
  """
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
