# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.PVM.Engine do
  @moduledoc """
  PVM (Process Virtual Machine) execution engine with step-by-step control.

  Provides deterministic, pausable execution of PVM programs with complete
  artifact generation and replay capability. Integrates with the orchestrator
  for workflow execution.

  ## Architecture

  ```
  PVM Program → Engine.new/2 → Engine.step/1 → Engine.next/1 → Engine.run/1
                                     ↓              ↓              ↓
                               Single Instruction  Until Breakpoint  Full Execution
                                     ↓              ↓              ↓
                               Artifact Generated for Each Step
  ```

  ## State Machine

  ```
  :ready → :running → :halted → :running → :completed
            ↓                                  ↓
          :error                         Final Artifact
  ```

  ## Execution Model

  The engine executes PVM instructions sequentially, maintaining state in registers
  and generating artifacts for each step. Execution can be paused, resumed, or
  run to completion.

  **Program Counter (PC)**: Points to the next instruction to execute (0-indexed)
  **Registers**: Named storage locations (r0-r15, special registers)
  **Artifacts**: Immutable execution records for each step
  **Execution Log**: Complete audit trail with timing and results

  ## Supported Instructions

  - `LOAD_CONSTANT` - Load constant value into register
  - `CALL_OSINT` - Execute OSINT operation
  - `CALL_ANALYSIS` - Execute analysis operation
  - `CALL_VALIDATION` - Execute validation operation
  - `CALL_AGGREGATION` - Aggregate multiple inputs
  - `CALL_GENERIC` - Execute generic operation
  - `MOVE` - Copy value between registers
  - `BRANCH` - Conditional jump (future)
  - `RETURN` - Complete execution with result

  ## Usage Examples

      # Create and run engine
      {:ok, engine} = Engine.new(pvm_program, "session-123")
      {:ok, engine} = Engine.run(engine)

      # Step-by-step execution
      {:ok, engine} = Engine.new(pvm_program, "session-123")
      {:ok, engine} = Engine.step(engine)  # Execute one instruction
      {:ok, engine} = Engine.step(engine)  # Execute next instruction

      # Pause and resume
      {:ok, engine} = Engine.halt(engine)
      {:ok, engine} = Engine.resume(engine)

      # Access results
      artifacts = engine.artifacts
      final_result = engine.registers["r0"]

  ## Artifact Generation

  Each instruction execution produces an artifact:

      %{
        id: "artifact-session-123-1",
        step: 1,
        instruction: %{opcode: "CALL_OSINT", ...},
        input_registers: %{"r1" => value},
        output_register: "r2",
        result: execution_result,
        duration_ms: 150,
        timestamp: ~U[2025-11-26 10:00:00Z]
      }

  ## Telemetry Events

  - `[:prismatic, :pvm, :step, :start]` - Instruction execution start
  - `[:prismatic, :pvm, :step, :stop]` - Instruction execution complete
  - `[:prismatic, :pvm, :error]` - Execution error
  - `[:prismatic, :pvm, :halt]` - Execution halted
  - `[:prismatic, :pvm, :resume]` - Execution resumed
  - `[:prismatic, :pvm, :complete]` - Execution completed

  ## Deterministic Execution

  - Same program + same session_id = same artifact IDs
  - Execution order is strictly sequential
  - All artifacts are timestamped and ordered
  - Replay produces identical results

  """

  require Logger

  @enforce_keys [:program, :session_id, :pc, :registers, :status]
  defstruct [
    :program,
    :session_id,
    :pc,
    :registers,
    :status,
    :error,
    :started_at,
    :halted_at,
    artifacts: [],
    execution_log: [],
    step_count: 0
  ]

  @type pvm_program :: %{
          required(String.t()) => [instruction()],
          required(String.t()) => map(),
          optional(String.t()) => map()
        }

  @type instruction :: %{
          required(String.t()) => String.t(),
          optional(String.t()) => any()
        }

  @type engine_status :: :ready | :running | :halted | :completed | :error

  @type t :: %__MODULE__{
          program: pvm_program(),
          session_id: String.t(),
          pc: non_neg_integer(),
          registers: map(),
          status: engine_status(),
          artifacts: [map()],
          execution_log: [map()],
          error: term() | nil,
          started_at: DateTime.t() | nil,
          halted_at: DateTime.t() | nil,
          step_count: non_neg_integer()
        }

  @doc """
  Initialize new PVM engine with program and session ID.

  ## Parameters

  - `pvm_program` - Compiled PVM program from ProgramGenerator
  - `session_id` - Session identifier for artifact generation

  ## Returns

  - `{:ok, engine}` - Initialized engine in :ready status
  - `{:error, reason}` - Validation error

  ## Examples

      iex> program = %{
      ...>   "instructions" => [
      ...>     %{"opcode" => "LOAD_CONSTANT", "target_register" => "r1", "value" => 42},
      ...>     %{"opcode" => "RETURN", "source_register" => "r1"}
      ...>   ],
      ...>   "registers" => %{"r0" => nil, "r1" => nil}
      ...> }
      iex> {:ok, engine} = Engine.new(program, "test-session")
      iex> engine.status
      :ready
      iex> engine.pc
      0
      iex> engine.step_count
      0

  """
  @spec new(pvm_program(), String.t()) :: {:ok, t()} | {:error, term()}
  def new(pvm_program, session_id) when is_map(pvm_program) and is_binary(session_id) do
    with :ok <- validate_program(pvm_program),
         registers <- initialize_registers(pvm_program) do
      engine = %__MODULE__{
        program: pvm_program,
        session_id: session_id,
        pc: 0,
        registers: registers,
        status: :ready,
        artifacts: [],
        execution_log: [],
        step_count: 0,
        started_at: nil,
        halted_at: nil,
        error: nil
      }

      {:ok, engine}
    end
  end

  @doc """
  Execute single instruction at current PC.

  Executes one instruction, updates registers, generates artifact, and advances PC.

  ## Parameters

  - `engine` - Engine state

  ## Returns

  - `{:ok, engine}` - Updated engine after step
  - `{:error, reason, engine}` - Error with engine state

  ## Examples

      iex> {:ok, engine} = Engine.new(simple_program, "test")
      iex> {:ok, engine} = Engine.step(engine)
      iex> engine.step_count
      1
      iex> length(engine.artifacts)
      1

  """
  @spec step(t()) :: {:ok, t()} | {:error, term(), t()}
  def step(%__MODULE__{status: :error} = engine) do
    {:error, :engine_in_error_state, engine}
  end

  def step(%__MODULE__{status: :completed} = engine) do
    {:error, :engine_already_completed, engine}
  end

  def step(%__MODULE__{status: :halted} = engine) do
    {:error, :engine_halted, engine}
  end

  def step(%__MODULE__{} = engine) do
    instructions = get_instructions(engine.program)

    if engine.pc >= length(instructions) do
      # No more instructions, complete execution
      complete_engine(engine)
    else
      instruction = Enum.at(instructions, engine.pc)
      execute_instruction(engine, instruction)
    end
  end

  @doc """
  Execute until next breakpoint or completion.

  For MVP, executes all remaining instructions. Future versions will support
  breakpoints at specific instructions.

  ## Parameters

  - `engine` - Engine state

  ## Returns

  - `{:ok, engine}` - Updated engine (completed or at breakpoint)
  - `{:error, reason, engine}` - Error with engine state

  """
  @spec next(t()) :: {:ok, t()} | {:error, term(), t()}
  def next(%__MODULE__{} = engine) do
    # For MVP, execute until completion
    run(engine)
  end

  @doc """
  Halt execution and preserve state for resume.

  Sets status to :halted and records halt time. All state is preserved.

  ## Parameters

  - `engine` - Engine state

  ## Returns

  - `{:ok, engine}` - Halted engine

  ## Examples

      iex> {:ok, engine} = Engine.new(program, "test")
      iex> {:ok, engine} = Engine.step(engine)
      iex> {:ok, engine} = Engine.halt(engine)
      iex> engine.status
      :halted
      iex> engine.halted_at != nil
      true

  """
  @spec halt(t()) :: {:ok, t()}
  def halt(%__MODULE__{} = engine) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_engine = %{engine | status: :halted, halted_at: now}

    emit_telemetry(:halt, %{step: engine.step_count}, %{session_id: engine.session_id})

    {:ok, updated_engine}
  end

  @doc """
  Resume halted execution.

  Resumes execution from halted state. Engine must be in :halted status.

  ## Parameters

  - `engine` - Engine state (must be halted)

  ## Returns

  - `{:ok, engine}` - Resumed engine in :running status
  - `{:error, :not_halted, engine}` - Engine not in halted state

  ## Examples

      iex> {:ok, engine} = Engine.halt(running_engine)
      iex> {:ok, engine} = Engine.resume(engine)
      iex> engine.status
      :running

  """
  @spec resume(t()) :: {:ok, t()} | {:error, :not_halted, t()}
  def resume(%__MODULE__{status: :halted} = engine) do
    updated_engine = %{engine | status: :running, halted_at: nil}

    emit_telemetry(:resume, %{step: engine.step_count}, %{session_id: engine.session_id})

    {:ok, updated_engine}
  end

  def resume(%__MODULE__{} = engine) do
    {:error, :not_halted, engine}
  end

  @doc """
  Execute program to completion.

  Runs all instructions until RETURN or error. Updates status to :completed
  on successful execution.

  ## Parameters

  - `engine` - Engine state

  ## Returns

  - `{:ok, engine}` - Completed engine with all artifacts
  - `{:error, reason, engine}` - Error with partial state

  ## Examples

      iex> {:ok, engine} = Engine.new(program, "test")
      iex> {:ok, engine} = Engine.run(engine)
      iex> engine.status
      :completed
      iex> engine.artifacts != []
      true

  """
  @spec run(t()) :: {:ok, t()} | {:error, term(), t()}
  def run(%__MODULE__{status: :ready} = engine) do
    # Start execution
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    updated_engine = %{engine | status: :running, started_at: now}
    run_loop(updated_engine)
  end

  def run(%__MODULE__{status: :running} = engine) do
    run_loop(engine)
  end

  def run(%__MODULE__{status: :halted} = engine) do
    case resume(engine) do
      {:ok, resumed_engine} -> run_loop(resumed_engine)
      error -> error
    end
  end

  def run(%__MODULE__{status: :completed} = engine) do
    {:ok, engine}
  end

  def run(%__MODULE__{status: :error} = engine) do
    {:error, engine.error, engine}
  end

  # === Private Functions ===

  @spec run_loop(t()) :: {:ok, t()} | {:error, term(), t()}
  defp run_loop(%__MODULE__{} = engine) do
    case step(engine) do
      {:ok, %{status: :completed} = completed_engine} ->
        {:ok, completed_engine}

      {:ok, updated_engine} ->
        run_loop(updated_engine)

      {:error, reason, error_engine} ->
        {:error, reason, error_engine}
    end
  end

  @spec execute_instruction(t(), instruction()) :: {:ok, t()} | {:error, term(), t()}
  defp execute_instruction(engine, instruction) do
    opcode = instruction["opcode"]
    start_time = System.monotonic_time(:millisecond)

    emit_telemetry(
      [:step, :start],
      %{step: engine.step_count + 1},
      %{instruction: opcode, session_id: engine.session_id}
    )

    # Execute based on opcode
    result =
      case opcode do
        "LOAD_CONSTANT" -> execute_load_constant(engine, instruction)
        "CALL_OSINT" -> execute_call_osint(engine, instruction)
        "CALL_ANALYSIS" -> execute_call_analysis(engine, instruction)
        "CALL_VALIDATION" -> execute_call_validation(engine, instruction)
        "CALL_AGGREGATION" -> execute_call_aggregation(engine, instruction)
        "CALL_GENERIC" -> execute_call_generic(engine, instruction)
        "MOVE" -> execute_move(engine, instruction)
        "BRANCH" -> execute_branch(engine, instruction)
        "RETURN" -> execute_return(engine, instruction)
        _ -> {:error, {:unknown_opcode, opcode}}
      end

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    case result do
      {:ok, updated_registers, execution_result} ->
        # Generate artifact
        artifact =
          generate_artifact(engine, instruction, updated_registers, execution_result, duration_ms)

        # Create execution log entry
        log_entry = %{
          step: engine.step_count + 1,
          pc: engine.pc,
          instruction: instruction,
          status: :ok,
          duration_ms: duration_ms,
          artifact_id: artifact.id
        }

        # Update engine state
        updated_engine = %{
          engine
          | pc: engine.pc + 1,
            registers: updated_registers,
            artifacts: engine.artifacts ++ [artifact],
            execution_log: engine.execution_log ++ [log_entry],
            step_count: engine.step_count + 1,
            status: :running
        }

        emit_telemetry(
          [:step, :stop],
          %{step: updated_engine.step_count, duration_ms: duration_ms},
          %{instruction: opcode, session_id: engine.session_id}
        )

        {:ok, updated_engine}

      {:complete, updated_registers, execution_result} ->
        # RETURN instruction - complete execution
        artifact =
          generate_artifact(engine, instruction, updated_registers, execution_result, duration_ms)

        log_entry = %{
          step: engine.step_count + 1,
          pc: engine.pc,
          instruction: instruction,
          status: :ok,
          duration_ms: duration_ms,
          artifact_id: artifact.id
        }

        completed_engine = %{
          engine
          | pc: engine.pc + 1,
            registers: updated_registers,
            artifacts: engine.artifacts ++ [artifact],
            execution_log: engine.execution_log ++ [log_entry],
            step_count: engine.step_count + 1,
            status: :completed
        }

        emit_telemetry(
          :complete,
          %{total_steps: completed_engine.step_count, duration_ms: duration_ms},
          %{session_id: engine.session_id}
        )

        {:ok, completed_engine}

      {:error, reason} ->
        log_entry = %{
          step: engine.step_count + 1,
          pc: engine.pc,
          instruction: instruction,
          status: :error,
          duration_ms: duration_ms,
          error: reason
        }

        error_engine = %{
          engine
          | status: :error,
            error: reason,
            execution_log: engine.execution_log ++ [log_entry]
        }

        emit_telemetry(
          :error,
          %{step: engine.step_count + 1, duration_ms: duration_ms},
          %{reason: reason, session_id: engine.session_id}
        )

        {:error, reason, error_engine}
    end
  end

  @spec execute_load_constant(t(), instruction()) ::
          {:ok, map(), term()} | {:error, term()}
  defp execute_load_constant(engine, instruction) do
    target = instruction["target_register"]
    value = instruction["value"]

    updated_registers = Map.put(engine.registers, target, value)

    {:ok, updated_registers, value}
  end

  @spec execute_call_osint(t(), instruction()) :: {:ok, map(), term()} | {:error, term()}
  defp execute_call_osint(engine, instruction) do
    target = instruction["target_register"]
    operation = instruction["operation"]
    params = instruction["params"]

    # For MVP, simulate OSINT operation
    # Production: Call actual OSINT agents via MCP
    result = %{
      operation: operation,
      params: params,
      data: simulate_osint_data(operation),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  @spec execute_call_analysis(t(), instruction()) :: {:ok, map(), term()} | {:error, term()}
  defp execute_call_analysis(engine, instruction) do
    target = instruction["target_register"]
    operation = instruction["operation"]
    args = instruction["args"] || []
    params = instruction["params"] || %{}

    # Get input values from registers
    input_values = Enum.map(args, &Map.get(engine.registers, &1))

    # For MVP, simulate analysis
    # Production: Call actual analysis agents
    result = %{
      operation: operation,
      inputs: input_values,
      params: params,
      analysis: simulate_analysis(operation, input_values),
      confidence: 0.85,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  @spec execute_call_validation(t(), instruction()) :: {:ok, map(), term()} | {:error, term()}
  defp execute_call_validation(engine, instruction) do
    target = instruction["target_register"]
    operation = instruction["operation"]
    args = instruction["args"] || []

    input_values = Enum.map(args, &Map.get(engine.registers, &1))

    result = %{
      operation: operation,
      inputs: input_values,
      valid: true,
      validation_score: 0.92,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  @spec execute_call_aggregation(t(), instruction()) :: {:ok, map(), term()} | {:error, term()}
  defp execute_call_aggregation(engine, instruction) do
    target = instruction["target_register"]
    operation = instruction["operation"]
    args = instruction["args"] || []

    input_values = Enum.map(args, &Map.get(engine.registers, &1))

    result = %{
      operation: operation,
      inputs: input_values,
      aggregated_data: Enum.reduce(input_values, [], fn val, acc -> acc ++ [val] end),
      count: length(input_values),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  @spec execute_call_generic(t(), instruction()) :: {:ok, map(), term()} | {:error, term()}
  defp execute_call_generic(engine, instruction) do
    target = instruction["target_register"]
    operation = instruction["operation"]
    params = instruction["params"] || %{}

    result = %{
      operation: operation,
      params: params,
      result: "generic_operation_completed",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_registers = Map.put(engine.registers, target, result)

    {:ok, updated_registers, result}
  end

  @spec execute_move(t(), instruction()) :: {:ok, map(), term()} | {:error, term()}
  defp execute_move(engine, instruction) do
    source = instruction["source_register"]
    target = instruction["target_register"]

    value = Map.get(engine.registers, source)
    updated_registers = Map.put(engine.registers, target, value)

    {:ok, updated_registers, value}
  end

  @spec execute_branch(t(), instruction()) :: {:ok, map(), term()} | {:error, term()}
  defp execute_branch(_engine, _instruction) do
    # Future implementation
    {:error, :branch_not_implemented}
  end

  @spec execute_return(t(), instruction()) :: {:complete, map(), term()} | {:error, term()}
  defp execute_return(engine, instruction) do
    source = instruction["source_register"]
    result = Map.get(engine.registers, source)

    {:complete, engine.registers, result}
  end

  @spec generate_artifact(t(), instruction(), map(), term(), non_neg_integer()) :: map()
  defp generate_artifact(engine, instruction, _updated_registers, result, duration_ms) do
    step = engine.step_count + 1
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    # Deterministic artifact ID
    artifact_id = generate_deterministic_id(engine.session_id, step)

    # Get input register values
    input_registers =
      case instruction["args"] do
        nil -> %{}
        args -> Map.new(args, fn reg -> {reg, Map.get(engine.registers, reg)} end)
      end

    %{
      id: artifact_id,
      step: step,
      instruction: instruction,
      input_registers: input_registers,
      output_register: instruction["target_register"] || instruction["source_register"],
      result: result,
      duration_ms: duration_ms,
      timestamp: timestamp
    }
  end

  @spec generate_deterministic_id(String.t(), non_neg_integer()) :: String.t()
  defp generate_deterministic_id(session_id, step) do
    data = "#{session_id}-#{step}"

    hash =
      :crypto.hash(:sha256, data)
      |> Base.encode16(case: :lower)
      |> String.slice(0, 16)

    "artifact-#{session_id}-#{step}-#{hash}"
  end

  @spec simulate_osint_data(String.t()) :: map()
  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_osint_data(operation) do
    %{
      operation: operation,
      sources: ["haveibeenpwned", "shodan", "virustotal"],
      findings: ["Sample finding 1", "Sample finding 2"],
      confidence: 0.87
    }
  end

  @spec simulate_analysis(String.t(), [term()]) :: map()
  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_analysis(operation, _inputs) do
    %{
      operation: operation,
      risk_level: :medium,
      risk_score: 0.65,
      findings: ["Analysis result 1", "Analysis result 2"]
    }
  end

  @spec complete_engine(t()) :: {:ok, t()}
  defp complete_engine(engine) do
    completed_engine = %{engine | status: :completed}

    emit_telemetry(
      :complete,
      %{total_steps: engine.step_count},
      %{session_id: engine.session_id}
    )

    {:ok, completed_engine}
  end

  @spec get_instructions(pvm_program()) :: [instruction()]
  defp get_instructions(program), do: program["instructions"] || []

  @spec initialize_registers(pvm_program()) :: map()
  defp initialize_registers(program) do
    case program["registers"] do
      nil -> %{}
      registers when is_map(registers) -> registers
      _ -> %{}
    end
  end

  @spec validate_program(pvm_program()) :: :ok | {:error, term()}
  defp validate_program(program) do
    cond do
      not is_map(program) ->
        {:error, :invalid_program_format}

      not Map.has_key?(program, "instructions") ->
        {:error, :missing_instructions}

      not is_list(program["instructions"]) ->
        {:error, :invalid_instructions_format}

      Enum.empty?(program["instructions"]) ->
        {:error, :empty_program}

      true ->
        :ok
    end
  end

  @spec emit_telemetry(atom() | [atom()], map(), map()) :: :ok
  defp emit_telemetry(event_name, measurements, metadata) do
    event =
      case event_name do
        name when is_atom(name) -> [:prismatic, :pvm, name]
        list when is_list(list) -> [:prismatic, :pvm | list]
      end

    :telemetry.execute(event, measurements, metadata)
  end
end
