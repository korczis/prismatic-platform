defmodule Mix.Tasks.Archer.Scan do
  @moduledoc """
  Scans the codebase for compilation warnings and categorizes them.

  This task parses `mix compile` output, extracts warning details, and generates
  structured JSON output for further processing by the ARCHER SUPREME automation framework.

  ## Usage

      mix archer.scan
      mix archer.scan --output .archer/custom-warnings.json
      mix archer.scan --env test

  ## Options

    * `--output` - Output file path (default: .archer/warnings.json)
    * `--env` - Mix environment to compile (default: dev)

  ## Output Format

  Generates a JSON file with the following structure:

      {
        "timestamp": "2025-11-22T10:30:00Z",
        "total_warnings": 541,
        "warnings": [
          {
            "file": "lib/some_module.ex",
            "line": 42,
            "type": "unused_variable",
            "message": "variable \"result\" is unused",
            "full_text": "warning: variable \"result\" is unused...",
            "category": "unused"
          }
        ]
      }

  ## Warning Types Detected

    * `unused_variable` - Unused variable declarations
    * `unused_alias` - Unused alias declarations
    * `undefined_function` - Calls to undefined functions
    * `pattern_match_never_match` - Pattern clauses that never match
    * `unreachable_code` - Dead code branches
    * `type_mismatch` - Type specification mismatches
    * `guard_violation` - Invalid function calls in guards
    * `other` - Uncategorized warnings
  """

  use Mix.Task

  @shortdoc "Scans codebase for compilation warnings"

  @output_file ".archer/warnings.json"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [output: :string, env: :string],
        aliases: [o: :output, e: :env]
      )

    output_file = Keyword.get(opts, :output) || @output_file
    env = Keyword.get(opts, :env) || "dev"

    Mix.shell().info("🎯 ARCHER SUPREME - Warning Scanner")
    Mix.shell().info("Environment: #{env}")
    Mix.shell().info("")

    # Ensure output directory exists
    output_dir = Path.dirname(output_file)
    File.mkdir_p!(output_dir)

    # Run compilation and capture warnings
    Mix.shell().info("Compiling codebase...")
    warnings = capture_warnings(env)

    # Parse and structure warnings
    Mix.shell().info("Parsing #{length(warnings)} warning lines...")
    structured_warnings = parse_warnings(warnings)

    # Generate JSON output
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      environment: env,
      total_warnings: length(structured_warnings),
      warnings: structured_warnings,
      metadata: %{
        scanner_version: "1.0.0",
        platform: "Prismatic Platform"
      }
    }

    # Write to file
    json = Jason.encode!(output, pretty: true)
    File.write!(output_file, json)

    Mix.shell().info("")
    Mix.shell().info("✅ Scan complete!")
    Mix.shell().info("Total warnings: #{length(structured_warnings)}")
    Mix.shell().info("Output: #{output_file}")
    Mix.shell().info("")

    # Print summary by type
    print_summary(structured_warnings)

    :ok
  end

  defp capture_warnings(env) do
    # Set environment and run compilation
    Mix.env(String.to_existing_atom(env))

    # Capture compilation output
    {output, _exit_code} =
      System.cmd("mix", ["compile", "--force"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", env}]
      )

    # Extract warning lines
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
  end

  defp parse_warnings(warning_lines) do
    warning_lines
    |> Enum.map(&parse_warning_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_warning_line(line) do
    # Match pattern: "warning: <message>"
    # File/line info is usually on previous lines or within message
    cond do
      # Pattern 1: "warning: variable \"name\" is unused..."
      String.match?(line, ~r/warning: variable ".*" is unused/) ->
        extract_unused_variable(line)

      # Pattern 2: "warning: unused alias SomeModule"
      String.match?(line, ~r/warning: unused alias/) ->
        extract_unused_alias(line)

      # Pattern 3: "warning: Module.function/arity is undefined"
      String.match?(line, ~r/warning: .*\/.* is undefined/) ->
        extract_undefined_function(line)

      # Pattern 4: "warning: this clause for ... cannot match"
      String.match?(line, ~r/warning: this clause.*cannot match/) ->
        extract_never_match(line)

      # Pattern 5: "warning: this check/guard will always yield"
      String.match?(line, ~r/warning: this (check|guard) will always/) ->
        extract_unreachable_code(line)

      # Pattern 6: Type mismatches
      String.match?(line, ~r/warning:.*@spec/) ->
        extract_type_mismatch(line)

      # Pattern 7: Function calls in guards
      String.match?(line, ~r/warning:.*cannot invoke.*inside guard/) ->
        extract_guard_violation(line)

      # Generic warning
      String.contains?(line, "warning:") ->
        extract_generic_warning(line)

      true ->
        nil
    end
  end

  defp extract_unused_variable(line) do
    # Extract variable name
    variable =
      case Regex.run(~r/variable "([^"]+)" is unused/, line) do
        [_, var] -> var
        _ -> "unknown"
      end

    %{
      type: "unused_variable",
      message: "variable \"#{variable}\" is unused",
      full_text: String.trim(line),
      category: "unused",
      severity: "low",
      variable_name: variable,
      suggestion: "Prefix with underscore: _#{variable}"
    }
  end

  defp extract_unused_alias(line) do
    # Extract alias name
    alias_name =
      case Regex.run(~r/unused alias (.+)$/, line) do
        [_, name] -> String.trim(name)
        _ -> "unknown"
      end

    %{
      type: "unused_alias",
      message: "unused alias #{alias_name}",
      full_text: String.trim(line),
      category: "unused",
      severity: "low",
      alias_name: alias_name,
      suggestion: "Remove alias declaration"
    }
  end

  defp extract_undefined_function(line) do
    # Extract module and function
    function_call =
      case Regex.run(~r/warning: ([A-Za-z0-9._]+\.[a-z_]+\/\d+) is undefined/, line) do
        [_, call] -> call
        _ -> "unknown"
      end

    %{
      type: "undefined_function",
      message: "#{function_call} is undefined",
      full_text: String.trim(line),
      category: "missing_dependency",
      severity: "medium",
      function_call: function_call,
      suggestion: "Check module availability or add dependency"
    }
  end

  defp extract_never_match(line) do
    %{
      type: "pattern_match_never_match",
      message: "clause cannot match",
      full_text: String.trim(line),
      category: "dead_code",
      severity: "medium",
      suggestion: "Remove unreachable pattern clause"
    }
  end

  defp extract_unreachable_code(line) do
    %{
      type: "unreachable_code",
      message: "unreachable check or guard",
      full_text: String.trim(line),
      category: "dead_code",
      severity: "medium",
      suggestion: "Simplify logic or remove unreachable code"
    }
  end

  defp extract_type_mismatch(line) do
    %{
      type: "type_mismatch",
      message: "type specification mismatch",
      full_text: String.trim(line),
      category: "type_issue",
      severity: "high",
      suggestion: "Fix @spec to match actual implementation"
    }
  end

  defp extract_guard_violation(line) do
    %{
      type: "guard_violation",
      message: "invalid function call in guard",
      full_text: String.trim(line),
      category: "guard_issue",
      severity: "medium",
      suggestion: "Extract logic to function body or use allowed BIFs"
    }
  end

  defp extract_generic_warning(line) do
    # Extract message after "warning: "
    message =
      line
      |> String.split("warning:", parts: 2)
      |> List.last()
      |> String.trim()

    %{
      type: "other",
      message: message,
      full_text: String.trim(line),
      category: "uncategorized",
      severity: "medium",
      suggestion: "Manual review required"
    }
  end

  defp print_summary(warnings) do
    # Group by type
    by_type =
      warnings
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, items} -> {type, length(items)} end)
      |> Enum.sort_by(fn {_, count} -> -count end)

    Mix.shell().info("📊 Warning Breakdown:")
    Mix.shell().info("")

    for {type, count} <- by_type do
      percentage = Float.round(count / length(warnings) * 100, 1)
      Mix.shell().info("  #{type}: #{count} (#{percentage}%)")
    end

    Mix.shell().info("")

    # Group by category
    by_category =
      warnings
      |> Enum.group_by(& &1.category)
      |> Enum.map(fn {cat, items} -> {cat, length(items)} end)
      |> Enum.sort_by(fn {_, count} -> -count end)

    Mix.shell().info("📦 Category Summary:")
    Mix.shell().info("")

    for {category, count} <- by_category do
      percentage = Float.round(count / length(warnings) * 100, 1)
      Mix.shell().info("  #{category}: #{count} (#{percentage}%)")
    end

    Mix.shell().info("")
  end
end
