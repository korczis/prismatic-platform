#!/usr/bin/env elixir

# AGENT ALPHA: Supreme Unused Variable Elimination
# NO MERCY, NO DOUBTS doctrine enforcement
# Mission: Eliminate ALL unused variable warnings systematically

defmodule UnusedVariableFixer do
  @moduledoc """
  Supreme coordination agent for unused variable elimination.

  Implements NO MERCY, NO DOUBTS doctrine for complete warning elimination.
  """

  def run do
    IO.puts("🎯 AGENT ALPHA: Supreme Unused Variable Elimination")
    IO.puts("🔥 NO MERCY, NO DOUBTS - Complete elimination protocol")
    IO.puts("")

    # Step 1: Baseline assessment
    {baseline_warnings, _} = count_warnings()
    IO.puts("📊 Baseline: #{baseline_warnings} compilation warnings")

    # Step 2: Extract unused variable warnings with precise targeting
    warnings = extract_unused_variable_warnings()
    unused_var_count = length(warnings)
    IO.puts("🎯 Unused variables identified: #{unused_var_count}")
    IO.puts("")

    if unused_var_count == 0 do
      IO.puts("✅ NO unused variable warnings detected")
    else

    # Step 3: Group by file for surgical precision
    warnings_by_file = Enum.group_by(warnings, & &1.file)
    IO.puts("📁 Files requiring fixes: #{map_size(warnings_by_file)}")
    IO.puts("")

    # Step 4: Execute fixes with supreme precision
    results = Enum.map(warnings_by_file, fn {file, file_warnings} ->
      execute_file_fixes(file, file_warnings)
    end)

    # Step 5: Post-mission assessment
    {final_warnings, _} = count_warnings()
    eliminated_count = baseline_warnings - final_warnings

    IO.puts("")
    IO.puts("🎯 AGENT ALPHA MISSION REPORT")
    IO.puts(String.duplicate("=", 50))
    IO.puts("Baseline warnings: #{baseline_warnings}")
    IO.puts("Final warnings: #{final_warnings}")
    IO.puts("Warnings eliminated: #{eliminated_count}")
    IO.puts("Files processed: #{length(results)}")
    IO.puts("Variable fixes applied: #{unused_var_count}")
    IO.puts("")

    if eliminated_count > 0 do
      IO.puts("✅ MISSION ACCOMPLISHED")
      IO.puts("🔥 NO MERCY, NO DOUBTS doctrine enforced")
    else
      IO.puts("⚠️ MISSION STATUS: No warnings eliminated")
      IO.puts("🔍 Requires AGENT BRAVO intervention for undefined modules")
    end
    end
  end

  defp count_warnings do
    {output, exit_code} = System.cmd("mix", ["compile", "--force"],
      stderr_to_stdout: true, cd: ".")

    warning_count = output
      |> String.split("\n")
      |> Enum.count(&String.contains?(&1, "warning:"))

    {warning_count, exit_code}
  end

  defp extract_unused_variable_warnings do
    {output, _} = System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)

    IO.puts("🔍 Analyzing compiler output...")

    lines = String.split(output, "\n")

    # Debug: Show sample warnings
    warning_lines = Enum.filter(lines, &String.contains?(&1, "variable \""))
    IO.puts("   Found #{length(warning_lines)} variable warning lines")

    # Parse using state machine approach
    {warnings, _state} = Enum.reduce(lines, {[], :seeking}, fn line, {acc, state} ->
      cond do
        # Look for unused variable warnings
        String.contains?(line, "variable \"") and String.contains?(line, "is unused") ->
          # Extract variable name from: warning: variable "opts" is unused...
          var_name = line
            |> String.split("variable \"")
            |> Enum.at(1)
            |> String.split("\"")
            |> Enum.at(0)

          {acc, {:found_var, var_name}}

        # Look for location line after variable warning
        match?({:found_var, _}, state) and String.match?(line, ~r/^\s+.*\.ex:\d+:/) ->
          {:found_var, var_name} = state
          # Parse location: "  lib/path/file.ex:123: ModuleName.function/arity"
          trimmed = String.trim(line)
          case String.split(trimmed, ":") do
            [file, line_num_str | _] ->
              case Integer.parse(line_num_str) do
                {line_num, _} ->
                  warning = %{variable: var_name, file: file, line: line_num}
                  {[warning | acc], :seeking}
                _ ->
                  {acc, :seeking}
              end
            _ ->
              {acc, :seeking}
          end

        true ->
          # Continue in current state, but reset if we were looking for location
          new_state = case state do
            {:found_var, _} -> :seeking
            other -> other
          end
          {acc, new_state}
      end
    end)

    IO.puts("   Extracted #{length(warnings)} variable warnings")
    Enum.reverse(warnings)
  end

  defp execute_file_fixes(file, warnings) do
    IO.puts("🎯 Processing: #{file}")
    IO.puts("   Variables: #{length(warnings)}")

    # Read file content
    {:ok, content} = File.read(file)
    lines = String.split(content, "\n")

    # Apply fixes with surgical precision
    fixed_lines = warnings
    |> Enum.sort_by(& &1.line, :desc)  # Process bottom-up to preserve line numbers
    |> Enum.reduce(lines, fn warning, acc_lines ->
      apply_variable_fix(acc_lines, warning.line, warning.variable)
    end)

    # Write fixed content
    fixed_content = Enum.join(fixed_lines, "\n")
    File.write!(file, fixed_content)

    IO.puts("   ✅ Applied #{length(warnings)} fixes")
    {file, length(warnings)}
  end

  defp apply_variable_fix(lines, line_num, var_name) do
    line_idx = line_num - 1
    current_line = Enum.at(lines, line_idx)

    # Supreme precision variable replacement patterns
    fixed_line = current_line
      # Function parameters: def func(arg, opts) -> def func(arg, _opts)
      |> String.replace(~r/\b#{Regex.escape(var_name)}\b(?=\s*[\),])/, "_#{var_name}")
      # Pattern matching: {status, result} -> {_status, result}
      |> String.replace(~r/\{([^}]*)\b#{Regex.escape(var_name)}\b([^}]*)\}/, "{\\1_#{var_name}\\2}")
      # Assignment patterns: var = value -> _var = value
      |> String.replace(~r/^\s*#{Regex.escape(var_name)}\s*=/, "  _#{var_name} =")
      # With clauses: with {:ok, var} <- -> with {:ok, _var} <-
      |> String.replace(~r/\{:ok,\s*#{Regex.escape(var_name)}\}/, "{:ok, _#{var_name}}")

    List.replace_at(lines, line_idx, fixed_line)
  end
end

# Execute AGENT ALPHA mission
UnusedVariableFixer.run()
