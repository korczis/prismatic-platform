#!/usr/bin/env elixir

# SessionContext Canonical Validation Script
# Validates @spec, @doc, type safety, and integration contracts
#
# Usage: mix run scripts/validate_session_context.exs
# Or: elixir scripts/validate_session_context.exs

defmodule SessionContextValidator do
  @moduledoc """
  Comprehensive static analysis validator for Prismatic.SessionContext canonical implementation.

  Validates:
  - All public functions have @spec annotations
  - All public functions have @doc annotations
  - Type specifications are syntactically correct
  - Integration point contracts are properly defined
  - No deprecated patterns are used
  """

  @session_context_file "apps/prismatic/lib/prismatic/session_context.ex"
  @integration_files [
    "apps/prismatic_ir_pvm/lib/ir_pipeline/session_context_adapter.ex",
    "apps/prismatic/lib/prismatic/session_context/ir_bridge.ex",
    "apps/prismatic/lib/prismatic/session_context/detection_bridge.ex",
    "apps/prismatic/lib/prismatic/session_context/store.ex"
  ]

  defmodule ValidationResult do
    @moduledoc false
    defstruct [
      :check_name,
      :status,
      :passed,
      :failed,
      :warnings,
      :details
    ]

    def new(check_name) do
      %__MODULE__{
        check_name: check_name,
        status: :pending,
        passed: [],
        failed: [],
        warnings: [],
        details: %{}
      }
    end

    def pass(result, item) do
      %{result | passed: [item | result.passed]}
    end

    def fail(result, item, reason) do
      %{result | failed: [{item, reason} | result.failed]}
    end

    def warn(result, item, message) do
      %{result | warnings: [{item, message} | result.warnings]}
    end

    def complete(result) do
      status = if Enum.empty?(result.failed), do: :passed, else: :failed
      %{result | status: status}
    end

    def success?(result) do
      result.status == :passed
    end
  end

  def run do
    IO.puts("\n" <> IO.ANSI.cyan() <> "═══════════════════════════════════════════════════════════════" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.cyan() <> "  SessionContext Canonical Validation" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.cyan() <> "═══════════════════════════════════════════════════════════════" <> IO.ANSI.reset() <> "\n")

    results = [
      validate_file_exists(),
      validate_module_structure(),
      validate_public_functions_have_specs(),
      validate_public_functions_have_docs(),
      validate_type_definitions(),
      validate_integration_contracts(),
      validate_no_deprecated_patterns(),
      validate_error_handling_patterns()
    ]

    print_summary(results)

    if Enum.all?(results, &ValidationResult.success?/1) do
      IO.puts("\n" <> IO.ANSI.green() <> "✅ ALL VALIDATION CHECKS PASSED" <> IO.ANSI.reset() <> "\n")
      System.halt(0)
    else
      IO.puts("\n" <> IO.ANSI.red() <> "❌ VALIDATION FAILED" <> IO.ANSI.reset() <> "\n")
      System.halt(1)
    end
  end

  # ============================================================================
  # Validation Checks
  # ============================================================================

  defp validate_file_exists do
    result = ValidationResult.new("File Existence")

    if File.exists?(@session_context_file) do
      result
      |> ValidationResult.pass(@session_context_file)
      |> ValidationResult.complete()
    else
      result
      |> ValidationResult.fail(@session_context_file, "File not found")
      |> ValidationResult.complete()
    end
  end

  defp validate_module_structure do
    result = ValidationResult.new("Module Structure")

    content = read_file(@session_context_file)

    result =
      result
      |> check_pattern(content, ~r/defmodule Prismatic\.SessionContext/, "Module definition")
      |> check_pattern(content, ~r/use Ecto\.Schema/, "Ecto.Schema usage")
      |> check_pattern(content, ~r/import Ecto\.Changeset/, "Ecto.Changeset import")
      |> check_pattern(content, ~r/@type investigation_type/, "investigation_type type definition")
      |> check_pattern(content, ~r/@type status/, "status type definition")
      |> check_pattern(content, ~r/schema "session_contexts"/, "Schema declaration")

    ValidationResult.complete(result)
  end

  defp validate_public_functions_have_specs do
    result = ValidationResult.new("@spec Coverage")

    content = read_file(@session_context_file)
    public_functions = extract_public_functions(content)

    result = Enum.reduce(public_functions, result, fn func, acc ->
      if has_spec_before_function?(content, func) do
        ValidationResult.pass(acc, func)
      else
        ValidationResult.fail(acc, func, "Missing @spec annotation")
      end
    end)

    ValidationResult.complete(result)
  end

  defp validate_public_functions_have_docs do
    result = ValidationResult.new("@doc Coverage")

    content = read_file(@session_context_file)
    public_functions = extract_public_functions(content)

    result = Enum.reduce(public_functions, result, fn func, acc ->
      if has_doc_before_function?(content, func) do
        ValidationResult.pass(acc, func)
      else
        ValidationResult.fail(acc, func, "Missing @doc annotation")
      end
    end)

    ValidationResult.complete(result)
  end

  defp validate_type_definitions do
    result = ValidationResult.new("Type Definitions")

    content = read_file(@session_context_file)

    # Check required types are defined
    required_types = [
      "investigation_type",
      "status",
      "t"
    ]

    result = Enum.reduce(required_types, result, fn type, acc ->
      if Regex.match?(~r/@type #{type}/, content) do
        ValidationResult.pass(acc, "@type #{type}")
      else
        ValidationResult.fail(acc, "@type #{type}", "Type definition missing")
      end
    end)

    ValidationResult.complete(result)
  end

  defp validate_integration_contracts do
    result = ValidationResult.new("Integration Contracts")

    # Check that integration bridge modules exist
    integration_checks = [
      {"IRBridge", "apps/prismatic/lib/prismatic/session_context/ir_bridge.ex"},
      {"DetectionBridge", "apps/prismatic/lib/prismatic/session_context/detection_bridge.ex"},
      {"Store", "apps/prismatic/lib/prismatic/session_context/store.ex"}
    ]

    result = Enum.reduce(integration_checks, result, fn {name, path}, acc ->
      if File.exists?(path) do
        ValidationResult.pass(acc, "#{name} (#{path})")
      else
        ValidationResult.warn(acc, "#{name} (#{path})", "Integration file not found (may be inline)")
      end
    end)

    # Check for integration functions in main module
    content = read_file(@session_context_file)

    integration_functions = [
      "start_investigation",
      "complete_investigation",
      "run_detection",
      "add_osint_result",
      "start_reasoning",
      "update_reasoning_state",
      "add_signals"
    ]

    result = Enum.reduce(integration_functions, result, fn func, acc ->
      if Regex.match?(~r/def #{func}\(/, content) do
        ValidationResult.pass(acc, "#{func}/N")
      else
        ValidationResult.fail(acc, "#{func}/N", "Integration function missing")
      end
    end)

    ValidationResult.complete(result)
  end

  defp validate_no_deprecated_patterns do
    result = ValidationResult.new("No Deprecated Patterns")

    content = read_file(@session_context_file)

    # Check for anti-patterns
    deprecated_checks = [
      {~r/String\.to_atom\(/, "String.to_atom/1 (memory leak risk)"},
      {~r/Process\.sleep\(/, "Process.sleep/1 (blocking)"},
      {~r/TODO(?!TICKET)/, "TODO without ticket reference"},
      {~r/\bthrow\(/, "throw/1 (use {:error, reason} instead)"}
    ]

    result = Enum.reduce(deprecated_checks, result, fn {pattern, desc}, acc ->
      if Regex.match?(pattern, content) do
        ValidationResult.fail(acc, desc, "Deprecated pattern found")
      else
        ValidationResult.pass(acc, desc)
      end
    end)

    ValidationResult.complete(result)
  end

  defp validate_error_handling_patterns do
    result = ValidationResult.new("Error Handling Patterns")

    content = read_file(@session_context_file)

    # Check that error handling follows {:ok, _} | {:error, _} pattern
    result =
      result
      |> check_pattern(content, ~r/@spec.*::.*{:ok,/, "@spec with {:ok, _} return")
      |> check_pattern(content, ~r/@spec.*::.*{:error,/, "@spec with {:error, _} return")

    # Check for bang variants where appropriate
    bang_functions = ["load!", "save!", "patch!"]

    result = Enum.reduce(bang_functions, result, fn func, acc ->
      if Regex.match?(~r/def #{func}\(/, content) do
        ValidationResult.pass(acc, "#{func}/N (bang variant)")
      else
        ValidationResult.warn(acc, "#{func}/N", "Bang variant not found (may be optional)")
      end
    end)

    ValidationResult.complete(result)
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp read_file(path) do
    case File.read(path) do
      {:ok, content} -> content
      {:error, _} -> ""
    end
  end

  defp extract_public_functions(content) do
    # Extract all public function definitions (def, not defp)
    # Exclude functions inside @doc blocks (code examples)
    lines = String.split(content, "\n")

    {_, functions} = Enum.reduce(lines, {false, []}, fn line, {in_doc_block, acc} ->
      cond do
        # Start of @doc block
        String.contains?(line, "@doc") ->
          {true, acc}

        # End of @doc block (closing triple quotes at start of line or @spec/@type)
        in_doc_block and (Regex.match?(~r/^\s+"""/, line) or String.contains?(line, "@spec") or String.contains?(line, "@type")) ->
          {false, acc}

        # Function definition inside doc block - skip it
        in_doc_block and Regex.match?(~r/def\s+[a-z_]/, line) ->
          {in_doc_block, acc}

        # Real function definition (not in doc block)
        not in_doc_block and Regex.match?(~r/^\s+def\s+([a-z_][a-zA-Z0-9_!?]*)\(/, line) ->
          case Regex.run(~r/^\s+def\s+([a-z_][a-zA-Z0-9_!?]*)\(/, line, capture: :all_but_first) do
            [func_name] -> {in_doc_block, [func_name | acc]}
            _ -> {in_doc_block, acc}
          end

        true ->
          {in_doc_block, acc}
      end
    end)

    functions
    |> Enum.reverse()
    |> Enum.uniq()
    |> Enum.reject(&(&1 in ["__struct__", "__changeset__"]))
  end

  defp has_spec_before_function?(content, func_name) do
    # Check if @spec exists within 10 lines before function definition
    lines = String.split(content, "\n")

    Enum.reduce_while(Enum.with_index(lines), false, fn {line, idx}, _acc ->
      if Regex.match?(~r/^\s+def\s+#{Regex.escape(func_name)}\(/, line) do
        # Found function, check previous lines for @spec
        previous_lines = Enum.slice(lines, max(0, idx - 10)..(idx - 1))
        has_spec = Enum.any?(previous_lines, &Regex.match?(~r/@spec\s+#{Regex.escape(func_name)}\(/, &1))
        {:halt, has_spec}
      else
        {:cont, false}
      end
    end)
  end

  defp has_doc_before_function?(content, func_name) do
    # Check if @doc exists within 50 lines before function definition
    # (accounts for lengthy documentation blocks)
    lines = String.split(content, "\n")

    Enum.reduce_while(Enum.with_index(lines), false, fn {line, idx}, _acc ->
      if Regex.match?(~r/^\s+def\s+#{Regex.escape(func_name)}\(/, line) do
        # Found function, check previous lines for @doc
        previous_lines = Enum.slice(lines, max(0, idx - 50)..(idx - 1))
        has_doc = Enum.any?(previous_lines, fn prev_line ->
          String.contains?(prev_line, "@doc")
        end)
        {:halt, has_doc}
      else
        {:cont, false}
      end
    end)
  end

  defp check_pattern(result, content, pattern, description) do
    if Regex.match?(pattern, content) do
      ValidationResult.pass(result, description)
    else
      ValidationResult.fail(result, description, "Pattern not found")
    end
  end

  # ============================================================================
  # Output Formatting
  # ============================================================================

  defp print_summary(results) do
    IO.puts("\n" <> IO.ANSI.yellow() <> "📊 Validation Results Summary" <> IO.ANSI.reset() <> "\n")

    Enum.each(results, fn result ->
      print_result(result)
    end)

    # Overall statistics
    total_checks = length(results)
    passed_checks = Enum.count(results, &ValidationResult.success?/1)
    failed_checks = total_checks - passed_checks

    total_items = Enum.reduce(results, 0, fn r, acc -> acc + length(r.passed) + length(r.failed) end)
    passed_items = Enum.reduce(results, 0, fn r, acc -> acc + length(r.passed) end)
    failed_items = Enum.reduce(results, 0, fn r, acc -> acc + length(r.failed) end)
    warning_items = Enum.reduce(results, 0, fn r, acc -> acc + length(r.warnings) end)

    IO.puts("\n" <> IO.ANSI.cyan() <> "───────────────────────────────────────────────────────────────" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.cyan() <> "Overall Statistics" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.cyan() <> "───────────────────────────────────────────────────────────────" <> IO.ANSI.reset())
    IO.puts("  Checks:   #{format_stat(passed_checks, total_checks)}")
    IO.puts("  Items:    #{format_stat(passed_items, total_items)}")
    IO.puts("  Failed:   #{format_count(failed_items)}")
    IO.puts("  Warnings: #{format_count(warning_items)}")
    IO.puts(IO.ANSI.cyan() <> "───────────────────────────────────────────────────────────────" <> IO.ANSI.reset())
  end

  defp print_result(%ValidationResult{} = result) do
    status_icon = if result.status == :passed, do: "✅", else: "❌"
    status_color = if result.status == :passed, do: IO.ANSI.green(), else: IO.ANSI.red()

    IO.puts("#{status_icon} #{status_color}#{result.check_name}#{IO.ANSI.reset()}")
    IO.puts("   Passed: #{length(result.passed)}")
    IO.puts("   Failed: #{length(result.failed)}")
    IO.puts("   Warnings: #{length(result.warnings)}")

    # Print failures
    unless Enum.empty?(result.failed) do
      IO.puts("   " <> IO.ANSI.red() <> "Failures:" <> IO.ANSI.reset())
      Enum.each(result.failed, fn {item, reason} ->
        IO.puts("     • #{item}: #{reason}")
      end)
    end

    # Print warnings
    unless Enum.empty?(result.warnings) do
      IO.puts("   " <> IO.ANSI.yellow() <> "Warnings:" <> IO.ANSI.reset())
      Enum.each(result.warnings, fn {item, message} ->
        IO.puts("     • #{item}: #{message}")
      end)
    end

    IO.puts("")
  end

  defp format_stat(passed, total) do
    percentage = if total > 0, do: Float.round(passed / total * 100, 1), else: 0.0
    color = if percentage >= 100.0, do: IO.ANSI.green(), else: IO.ANSI.yellow()
    "#{color}#{passed}/#{total}#{IO.ANSI.reset()} (#{percentage}%)"
  end

  defp format_count(count) do
    color = if count == 0, do: IO.ANSI.green(), else: IO.ANSI.red()
    "#{color}#{count}#{IO.ANSI.reset()}"
  end
end

# Run validation
SessionContextValidator.run()
