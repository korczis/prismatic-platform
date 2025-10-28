defmodule Prismatic.LlmPvm.Compiler do
  @moduledoc """
  LLM-PVM compiler service for Phoenix LiveView REPL interface.

  Provides compilation of PVM bytecode to IR JSON with token savings calculation,
  macro expansion, and validation. Integrates with the Elixir compiler script.
  """

  alias Prismatic.LlmPvm.Tokenizer

  require Logger

  # Compilation timeout (30 seconds)
  @compilation_timeout 30_000

  # Compiler script path
  @compiler_script_path Path.join([
                          Application.app_dir(:prismatic, "priv"),
                          "..",
                          "..",
                          "..",
                          ".claude",
                          "llm-pvm",
                          "mycelial-core",
                          ".claude",
                          "llm-pvm",
                          "mycelial-core",
                          "compiler-ir-v0.1.exs"
                        ])

  @type compilation_result :: %{
          success: boolean(),
          ir_json: map() | nil,
          token_savings: %{original: integer(), compressed: integer(), percentage: float()} | nil,
          errors: [String.t()],
          warnings: [String.t()],
          compilation_time_ms: integer(),
          macro_expansions: [%{macro: String.t(), expanded: String.t()}]
        }

  @doc """
  Compile PVM bytecode to IR JSON with comprehensive results.

  ## Examples

      iex> pvm_code = "HYGIENE_CHECK → COMPILE → VALIDATE"
      iex> Prismatic.LlmPvm.Compiler.compile(pvm_code)
      %{
        success: true,
        ir_json: %{"operations" => [...]},
        token_savings: %{original: 156, compressed: 45, percentage: 71.2},
        errors: [],
        warnings: [],
        compilation_time_ms: 234,
        macro_expansions: [%{macro: "HYGIENE_CHECK", expanded: "..."}]
      }
  """
  @spec compile(String.t()) :: compilation_result()
  def compile(pvm_code) when is_binary(pvm_code) do
    start_time = System.monotonic_time(:millisecond)

    # Validate input
    with {:ok, validated_code} <- validate_input(pvm_code),
         {:ok, temp_file} <- create_temp_file(validated_code),
         {:ok, result} <- execute_compiler(temp_file) do
      end_time = System.monotonic_time(:millisecond)
      compilation_time = end_time - start_time

      # Clean up temp file
      File.rm(temp_file)

      # Parse and enhance result
      result
      |> Map.put(:compilation_time_ms, compilation_time)
      |> calculate_token_savings(pvm_code)
      |> extract_macro_expansions()
    else
      {:error, reason} ->
        end_time = System.monotonic_time(:millisecond)

        %{
          success: false,
          ir_json: nil,
          token_savings: nil,
          errors: [to_string(reason)],
          warnings: [],
          compilation_time_ms: end_time - start_time,
          macro_expansions: []
        }
    end
  end

  @doc """
  Get available example PVM code snippets for the REPL.
  """
  @spec get_examples() :: [%{name: String.t(), description: String.t(), code: String.t()}]
  def get_examples do
    [
      %{
        name: "Basic Hygiene Check",
        description: "Simple code quality verification workflow",
        code: """
        HYGIENE_CHECK → COMPILE → VALIDATE → REPORT
        """
      },
      %{
        name: "Emergency Response",
        description: "Critical incident response workflow with monitoring",
        code: """
        EMERGENCY_DETECTED → ALERT_TEAM → ASSESS_SCOPE →
        COORDINATE_RESPONSE → MONITOR_PROGRESS → CLOSE_INCIDENT
        """
      },
      %{
        name: "Full Feature Workflow",
        description: "Complete feature implementation with testing",
        code: """
        FEATURE_REQUEST → ANALYZE_REQUIREMENTS → DESIGN_SOLUTION →
        IMPLEMENT → TEST → REVIEW → DEPLOY → MONITOR
        """
      }
    ]
  end

  @doc """
  Validate macro usage in PVM code.
  """
  @spec validate_macros(String.t()) :: {:ok, [String.t()]} | {:error, String.t()}
  def validate_macros(pvm_code) do
    macros = extract_macros(pvm_code)
    known_macros = Prismatic.LlmPvm.MacroRegistry.get_all_macros()

    unknown_macros =
      Enum.reject(macros, fn macro ->
        Enum.any?(known_macros, &(&1.name == macro))
      end)

    if Enum.empty?(unknown_macros) do
      {:ok, macros}
    else
      {:error, "Unknown macros: #{Enum.join(unknown_macros, ", ")}"}
    end
  end

  # Private Functions

  defp validate_input(pvm_code) do
    cond do
      String.trim(pvm_code) == "" ->
        {:error, "PVM code cannot be empty"}

      String.length(pvm_code) > 10_000 ->
        {:error, "PVM code too long (max 10,000 characters)"}

      not String.valid?(pvm_code) ->
        {:error, "Invalid UTF-8 encoding"}

      true ->
        {:ok, String.trim(pvm_code)}
    end
  end

  defp create_temp_file(pvm_code) do
    temp_dir = System.tmp_dir!()
    temp_file = Path.join(temp_dir, "pvm_input_#{:rand.uniform(999_999)}.pvm")

    case File.write(temp_file, pvm_code) do
      :ok -> {:ok, temp_file}
      {:error, reason} -> {:error, "Failed to create temp file: #{reason}"}
    end
  end

  defp execute_compiler(input_file) do
    output_file = String.replace(input_file, ".pvm", "_output.json")

    # Build command
    cmd_args = [
      @compiler_script_path,
      input_file,
      "--output",
      output_file
    ]

    Logger.debug("Executing compiler: elixir #{Enum.join(cmd_args, " ")}")

    # Execute with timeout using Task.async/await pattern
    task =
      Task.async(fn ->
        System.cmd("elixir", cmd_args, stderr_to_stdout: true)
      end)

    try do
      case Task.await(task, @compilation_timeout) do
        {output, 0} ->
          # Success - read output file
          case File.read(output_file) do
            {:ok, json_content} ->
              File.rm(output_file)
              parse_compilation_output(json_content, output)

            {:error, reason} ->
              {:error, "Failed to read output file: #{reason}"}
          end

        {error_output, exit_code} ->
          {:error, "Compilation failed (exit #{exit_code}): #{error_output}"}
      end
    catch
      :exit, {:timeout, _} ->
        Task.shutdown(task, :brutal_kill)
        {:error, "Compilation timeout after #{@compilation_timeout}ms"}
    end
  end

  defp parse_compilation_output(json_content, compiler_output) do
    case Jason.decode(json_content) do
      {:ok, ir_json} ->
        {:ok,
         %{
           success: true,
           ir_json: ir_json,
           errors: [],
           warnings: extract_warnings(compiler_output),
           compiler_output: compiler_output
         }}

      {:error, reason} ->
        {:error, "Invalid JSON output: #{reason}"}
    end
  end

  defp extract_warnings(compiler_output) do
    compiler_output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(&String.trim/1)
  end

  defp calculate_token_savings(result, original_pvm_code) do
    if result.success and result.ir_json do
      # IR JSON is the compressed representation
      ir_json_string = Jason.encode!(result.ir_json)
      compressed_tokens = Tokenizer.estimate_tokens(ir_json_string)

      # Calculate realistic savings based on macro expansion
      # Each macro expands to full workflow instructions
      expanded_tokens = calculate_expanded_tokens(result.ir_json, original_pvm_code)

      # Savings = expanded prompt vs IR JSON representation
      savings_percentage =
        Tokenizer.calculate_savings(
          original: expanded_tokens,
          compressed: compressed_tokens
        )

      token_savings = %{
        original: expanded_tokens,
        compressed: compressed_tokens,
        percentage: savings_percentage
      }

      Map.put(result, :token_savings, token_savings)
    else
      Map.put(result, :token_savings, nil)
    end
  end

  # Calculate tokens for fully expanded macros based on IR output
  defp calculate_expanded_tokens(ir_json, original_pvm_code) do
    # Extract actual workflow steps from IR (IR v0.1 uses "plan" > "steps")
    steps = get_in(ir_json, ["plan", "steps"]) || get_in(ir_json, ["workflow", "steps"]) || []

    # If we have step data, use it for accurate expansion calculation
    if length(steps) > 0 do
      # Each step in IR represents an expanded macro
      # Estimate tokens for each step's full expansion
      step_tokens =
        Enum.reduce(steps, 0, fn step, acc ->
          # Get expanded form from IR, or estimate based on step complexity
          expanded = get_in(step, ["expanded_form"]) || estimate_step_expansion(step)
          acc + Tokenizer.estimate_tokens(expanded)
        end)

      # Add context and metadata tokens
      step_tokens + estimate_context_tokens(ir_json)
    else
      # Fallback: estimate based on macro count
      macros = extract_macros(original_pvm_code)
      base_tokens = Tokenizer.estimate_tokens(original_pvm_code)

      # Each macro typically expands to 50-150 tokens of instructions
      macro_expansion_tokens = length(macros) * 85
      base_tokens + macro_expansion_tokens
    end
  end

  # Estimate expansion for a single step when IR doesn't provide expanded_form
  defp estimate_step_expansion(step) do
    # Build estimated expansion from step components
    macro_name = get_in(step, ["macro_name"]) || "UNKNOWN"
    description = get_in(step, ["description"]) || ""

    """
    Execute #{macro_name}:
    #{description}

    Preconditions: #{inspect(get_in(step, ["contracts", "preconditions"]))}
    Actions: #{inspect(get_in(step, ["actions"]))}
    Postconditions: #{inspect(get_in(step, ["contracts", "postconditions"]))}
    """
  end

  # Estimate context and metadata tokens from IR
  defp estimate_context_tokens(ir_json) do
    metadata = get_in(ir_json, ["metadata"]) || %{}
    goals = get_in(ir_json, ["goals"]) || []

    metadata_str = Jason.encode!(metadata)
    goals_str = Jason.encode!(goals)

    Tokenizer.estimate_tokens(metadata_str) + Tokenizer.estimate_tokens(goals_str)
  end

  defp extract_macro_expansions(result) do
    if result.success and result.ir_json do
      # Extract macro information from IR (IR v0.1 uses "plan" > "steps")
      macros =
        result.ir_json
        |> then(fn ir -> get_in(ir, ["plan", "steps"]) || get_in(ir, ["workflow", "steps"]) end)
        |> case do
          nil ->
            []

          steps when is_list(steps) ->
            Enum.map(steps, fn step ->
              # IR v0.1 format
              macro_name = get_in(step, ["macro"]) || get_in(step, ["macro_name"]) || "unknown"

              # Build expanded form from step data
              expanded_form = build_expanded_form(step)

              %{
                macro: macro_name,
                expanded: expanded_form
              }
            end)

          _ ->
            []
        end

      Map.put(result, :macro_expansions, macros)
    else
      Map.put(result, :macro_expansions, [])
    end
  end

  # Build human-readable expanded form from IR step data
  defp build_expanded_form(step) do
    macro = get_in(step, ["macro"]) || "UNKNOWN"
    description = get_in(step, ["description"]) || ""
    preconditions = get_in(step, ["contracts", "preconditions"]) || []
    postconditions = get_in(step, ["contracts", "postconditions"]) || []

    # Format as human-readable expansion
    """
    #{macro}: #{description}
    Preconditions: #{format_conditions(preconditions)}
    Postconditions: #{format_conditions(postconditions)}
    """
    |> String.trim()
  end

  # Format conditions for display
  defp format_conditions([]), do: "none"

  defp format_conditions(conditions) when is_list(conditions) do
    conditions
    |> Enum.map(&to_string/1)
    |> Enum.join(", ")
  end

  defp format_conditions(conditions), do: inspect(conditions)

  defp extract_macros(pvm_code) do
    # Simple regex to extract macro names (uppercase words)
    Regex.scan(~r/\b[A-Z_][A-Z0-9_]*\b/, pvm_code)
    |> Enum.map(&hd/1)
    |> Enum.uniq()
    |> Enum.reject(fn word ->
      word in ["→", "IF", "THEN", "ELSE", "AND", "OR", "NOT"]
    end)
  end
end
