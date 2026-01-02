defmodule PVM.Program do
  @moduledoc """
  PVM (Program Verifiable Model) program structure.

  A PVM Program is the compiled, executable representation of an IR Case.
  It contains:
  - Metadata (version, source IR, compilation time)
  - Linear sequence of instructions
  - Register map (artifact name → register allocation)
  - Parallel groups (groups of instructions that can run in parallel)
  - Resource limits (max execution time, memory, etc.)

  ## Program Structure

  ```elixir
  %PVM.Program{
    version: "1.0.0",
    source_ir_id: "ir-case-123",
    compiled_at: ~U[2025-11-14 10:00:00Z],
    instructions: [instruction1, instruction2, ...],
    registers: %{"email_data" => "r1", "risk_score" => "r2"},
    parallel_groups: [%{id: "pg1", instructions: [0, 1, 2]}],
    resource_limits: %{max_execution_time_ms: 300_000},
    metadata: %{...}
  }
  ```

  ## Execution Model

  The PVM program is executed sequentially, with parallel groups executed concurrently:
  1. Initialize all registers to nil
  2. For each instruction:
     - If parallel_begin, spawn parallel execution group
     - Execute instruction
     - Store results in output registers
     - If parallel_end, wait for parallel group completion
  3. Return final register values
  """

  @enforce_keys [:instructions]
  defstruct [
    :id,
    :version,
    :source_ir_id,
    :compiled_at,
    :instructions,
    :registers,
    :parallel_groups,
    :resource_limits,
    :metadata
  ]

  @type parallel_group :: %{
          id: String.t(),
          instruction_indices: [non_neg_integer()]
        }

  @type resource_limits :: %{
          optional(:max_execution_time_ms) => pos_integer(),
          optional(:max_memory_mb) => pos_integer(),
          optional(:max_retries) => non_neg_integer()
        }

  @type t :: %__MODULE__{
          version: String.t(),
          source_ir_id: String.t(),
          compiled_at: DateTime.t(),
          instructions: [PVM.Instruction.t()],
          registers: %{String.t() => String.t()},
          parallel_groups: [parallel_group()],
          resource_limits: resource_limits(),
          metadata: map()
        }

  @doc """
  Creates a new PVM program.
  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> PVM.Program.new(%{})
    result

    iex> PVM.Program.new(%{})
    result

    iex> PVM.Program.new(%{})
    result
  """
  def new(attrs) do
    defaults = [
      version: "1.0.0",
      compiled_at: PrismaticStorage.Core.DeterministicIds.compiled_at(attrs),
      parallel_groups: [],
      resource_limits: %{},
      metadata: %{}
    ]

    struct!(__MODULE__, defaults ++ attrs)
  end

  @doc """
  Validates PVM program structure.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  @doc """
  Executes validate.

    iex> PVM.Program.validate(match_1)
    result

    iex> PVM.Program.validate(match_2)
    result

    iex> PVM.Program.validate(match_3)
    result
  """
  def validate(%__MODULE__{} = program) do
    errors =
      []
      |> validate_version(program)
      |> validate_instructions(program)
      |> validate_registers(program)
      |> validate_parallel_groups(program)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  defp validate_version(errors, %__MODULE__{version: version}) do
    if is_binary(version) && version != "" do
      errors
    else
      ["Program version must be non-empty string" | errors]
    end
  end

  defp validate_instructions(errors, %__MODULE__{instructions: instructions}) do
    instruction_errors =
      instructions
      |> Enum.with_index()
      |> Enum.flat_map(fn {instruction, index} ->
        case PVM.Instruction.validate(instruction) do
          :ok ->
            []

          {:error, error} ->
            ["Instruction #{index}: #{error}"]
        end
      end)

    instruction_errors ++ errors
  end

  defp validate_registers(errors, %__MODULE__{registers: registers}) do
    if is_map(registers) do
      errors
    else
      ["Registers must be a map" | errors]
    end
  end

  defp validate_parallel_groups(errors, %__MODULE__{
         instructions: instructions,
         parallel_groups: parallel_groups
       }) do
    instruction_count = length(instructions)

    group_errors =
      Enum.flat_map(parallel_groups, fn group ->
        invalid_indices =
          Enum.filter(group.instruction_indices, fn idx ->
            idx < 0 || idx >= instruction_count
          end)

        if invalid_indices == [] do
          []
        else
          ["Parallel group #{group.id} has invalid instruction indices: #{inspect(invalid_indices)}"]
        end
      end)

    group_errors ++ errors
  end

  @doc """
  Returns total instruction count.
  """
  @spec instruction_count(t()) :: non_neg_integer()
  @doc """
  Executes instruction count.

    iex> PVM.Program.instruction_count(%nil{})
    result

    iex> PVM.Program.instruction_count(%nil{})
    result

    iex> PVM.Program.instruction_count(%nil{})
    result
  """
  def instruction_count(%__MODULE__{instructions: instructions}), do: length(instructions)

  @doc """
  Returns parallel group by ID.
  """
  @spec get_parallel_group(t(), String.t()) :: parallel_group() | nil
  @doc """
  Gets parallel group from nil struct and given group id.

    iex> PVM.Program.get_parallel_group(%nil{}, "id_1")
    {:ok, result}

    iex> PVM.Program.get_parallel_group(%nil{}, "id_2")
    {:ok, result}

    iex> PVM.Program.get_parallel_group(%nil{}, "id_3")
    {:ok, result}
  """
  def get_parallel_group(%__MODULE__{parallel_groups: groups}, group_id) do
    Enum.find(groups, fn group -> group.id == group_id end)
  end

  @doc """
  Returns all registers used by program.
  """
  @spec all_registers(t()) :: [String.t()]
  @doc """
  Executes all registers.

    iex> PVM.Program.all_registers(%nil{})
    result

    iex> PVM.Program.all_registers(%nil{})
    result

    iex> PVM.Program.all_registers(%nil{})
    result
  """
  def all_registers(%__MODULE__{registers: registers}) do
    Map.values(registers) |> Enum.uniq()
  end

  @doc """
  Returns register allocation for artifact.
  """
  @spec get_register(t(), String.t()) :: String.t() | nil
  @doc """
  Gets register from nil struct and given artifact name.

    iex> PVM.Program.get_register(%nil{}, "name_1")
    {:ok, result}

    iex> PVM.Program.get_register(%nil{}, "name_2")
    {:ok, result}

    iex> PVM.Program.get_register(%nil{}, "name_3")
    {:ok, result}
  """
  def get_register(%__MODULE__{registers: registers}, artifact_name) do
    Map.get(registers, artifact_name)
  end

  @doc """
  Returns program statistics.
  """
  @spec stats(t()) :: map()
  @doc """
  Executes stats.

    iex> PVM.Program.stats(match_1)
    result

    iex> PVM.Program.stats(match_2)
    result

    iex> PVM.Program.stats(match_3)
    result
  """
  def stats(%__MODULE__{} = program) do
    instruction_types =
      program.instructions
      |> Enum.group_by(& &1.op)
      |> Map.new(fn {op, instructions} -> {op, length(instructions)} end)

    %{
      total_instructions: instruction_count(program),
      instruction_types: instruction_types,
      total_registers: length(all_registers(program)),
      parallel_groups: length(program.parallel_groups),
      has_resource_limits: map_size(program.resource_limits) > 0
    }
  end

  @doc """
  Returns human-readable program summary.
  """
  @spec summary(t()) :: String.t()
  @doc """
  Executes summary.

    iex> PVM.Program.summary(match_1)
    result

    iex> PVM.Program.summary(match_2)
    result

    iex> PVM.Program.summary(match_3)
    result
  """
  def summary(%__MODULE__{} = program) do
    stats = stats(program)

    """
    PVM Program Summary
    ===================
    Version: #{program.version}
    Source IR: #{program.source_ir_id}
    Compiled: #{DateTime.to_string(program.compiled_at)}

    Instructions: #{stats.total_instructions}
    Registers: #{stats.total_registers}
    Parallel Groups: #{stats.parallel_groups}

    Instruction Breakdown:
    #{format_instruction_types(stats.instruction_types)}
    """
  end

  defp format_instruction_types(types) do
    types
    |> Enum.sort_by(fn {_op, count} -> count end, :desc)
    |> Enum.map(fn {op, count} ->
      "  #{op}: #{count}"
    end)
    |> Enum.join("\n")
  end
end
