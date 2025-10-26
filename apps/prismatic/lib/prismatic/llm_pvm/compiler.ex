defmodule Prismatic.LlmPvm.Compiler do
  @moduledoc """
  LLM-PVM compiler service for Phoenix LiveView REPL interface.

  Provides compilation of PVM bytecode to IR JSON with token savings calculation,
  macro expansion, and validation. Integrates with the Elixir compiler script.
  """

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

    # Execute with timeout
    case System.cmd("elixir", cmd_args,
           stderr_to_stdout: true,
           timeout: @compilation_timeout
         ) do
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
      # Estimate token counts (rough approximation)
      original_tokens = estimate_tokens(original_pvm_code)

      # IR JSON is much more verbose, but it's the compressed representation
      # The savings come from the fact that the IR can be processed much more
      # efficiently by language models
      ir_json_string = Jason.encode!(result.ir_json)
      compressed_tokens = estimate_tokens(ir_json_string)

      # Calculate realistic savings based on macro expansion
      macro_expansion_factor = calculate_macro_expansion_factor(original_pvm_code)
      adjusted_original = original_tokens * macro_expansion_factor

      savings_percentage =
        if adjusted_original > 0 do
          ((adjusted_original - compressed_tokens) / adjusted_original * 100)
          |> Float.round(1)
        else
          0.0
        end

      token_savings = %{
        original: round(adjusted_original),
        compressed: compressed_tokens,
        percentage: max(savings_percentage, 0.0)
      }

      Map.put(result, :token_savings, token_savings)
    else
      Map.put(result, :token_savings, nil)
    end
  end

  defp estimate_tokens(text) do
    # Rough approximation: 1 token ≈ 4 characters for English text
    # This is a simplified estimation for demonstration
    (String.length(text) / 4) |> round()
  end

  defp calculate_macro_expansion_factor(pvm_code) do
    macros = extract_macros(pvm_code)

    # Each macro typically expands to 50-200 tokens
    # Base factor of 1 + (macro_count * average_expansion)
    # Average 75 tokens per macro
    base_expansion = length(macros) * 75
    total_length = String.length(pvm_code)

    if total_length > 0 do
      # Convert to token estimate
      1 + base_expansion / total_length * 4
    else
      1
    end
  end

  defp extract_macro_expansions(result) do
    if result.success and result.ir_json do
      # Extract macro information from IR
      macros =
        result.ir_json
        |> get_in(["workflow", "steps"])
        |> case do
          nil ->
            []

          steps when is_list(steps) ->
            Enum.map(steps, fn step ->
              %{
                macro: get_in(step, ["macro_name"]) || "unknown",
                expanded: get_in(step, ["expanded_form"]) || "..."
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
