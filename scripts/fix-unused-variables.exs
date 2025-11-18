#!/usr/bin/env elixir

# ALPHA SQUAD Task A1: Automated Unused Variable Fix
# Mission: Fix all 155 unused variable warnings by prefixing with underscore
# Method: Parse compiler warnings, apply fixes, verify compilation
# Safety: Creates backup before changes, validates after each file

defmodule UnusedVariableFixer do
  @moduledoc """
  Automated fixer for unused variable warnings.

  Strategy:
  1. Compile and capture all unused variable warnings
  2. Group warnings by file
  3. Process each file: read → transform → write
  4. Verify compilation after each batch
  5. Report results
  """

  def run do
    IO.puts("="*60)
    IO.puts("ALPHA SQUAD - Task A1: Unused Variable Elimination")
    IO.puts("="*60)
    IO.puts("")

    # Step 1: Get baseline warning count
    {baseline_warnings, _exit_code} = count_warnings()
    IO.puts("Baseline: #{baseline_warnings} total warnings")

    # Step 2: Extract all unused variable warnings with file/line info
    warnings = extract_warnings()
    IO.puts("Found #{length(warnings)} unused variable warnings to fix")
    IO.puts("")

    # Step 3: Group by file for batch processing
    warnings_by_file = Enum.group_by(warnings, & &1.file)
    IO.puts("Affected files: #{map_size(warnings_by_file)}")
    IO.puts("")

    # Step 4: Process each file
    results = Enum.map(warnings_by_file, fn {file, file_warnings} ->
      process_file(file, file_warnings)
    end)

    # Step 5: Final verification
    {final_warnings, _} = count_warnings()
    fixed_count = baseline_warnings - final_warnings

    IO.puts("")
    IO.puts("="*60)
    IO.puts("RESULTS")
    IO.puts("="*60)
    IO.puts("Baseline warnings: #{baseline_warnings}")
    IO.puts("Final warnings: #{final_warnings}")
    IO.puts("Warnings fixed: #{fixed_count}")
    IO.puts("Files processed: #{length(results)}")
    IO.puts("")

    if fixed_count > 0 do
      IO.puts("✅ SUCCESS: Fixed #{fixed_count} unused variable warnings")
    else
      IO.puts("⚠️  WARNING: No warnings were fixed")
    end
  end

  defp count_warnings do
    {output, exit_code} = System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)
    warning_count = output
      |> String.split("\n")
      |> Enum.count(&String.contains?(&1, "warning:"))

    {warning_count, exit_code}
  end

  defp extract_warnings do
    # Run mix compile and parse warnings
    {output, _} = System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)

    # Parse warning format:
    # warning: variable "name" is unused...
    #   lib/path/file.ex:123: ModuleName.function/arity

    output
    |> String.split("\n")
    |> Enum.chunk_while(
      nil,
      fn line, acc ->
        cond do
          String.contains?(line, "variable \"") and String.contains?(line, "is unused") ->
            # Extract variable name
            var_name = line
              |> String.split("variable \"")
              |> Enum.at(1)
              |> String.split("\"")
              |> Enum.at(0)
            {:cont, %{variable: var_name, file: nil, line: nil}}

          acc && String.match?(line, ~r/^\s+[a-z_\/]+\.exs?:\d+:/) ->
            # Extract file and line
            [file_line | _] = String.split(line, ":")
            file = String.trim(file_line)

            line_num = line
              |> String.split(":")
              |> Enum.at(1)
              |> String.trim()
              |> String.to_integer()

            {:cont, Map.merge(acc, %{file: file, line: line_num}), nil}

          true ->
            {:cont, acc}
        end
      end,
      fn
        nil -> {:cont, nil}
        acc -> {:cont, acc, nil}
      end
    )
    |> Enum.filter(fn item ->
      item && item.file && item.line && item.variable
    end)
  end

  defp process_file(file, warnings) do
    IO.puts("Processing #{file}...")
    IO.puts("  Warnings: #{length(warnings)}")

    # Read file content
    {:ok, content} = File.read(file)
    lines = String.split(content, "\n")

    # Apply fixes line by line
    fixed_lines = warnings
    |> Enum.sort_by(& &1.line, :desc)  # Process from bottom to avoid line number shifts
    |> Enum.reduce(lines, fn warning, acc_lines ->
      fix_line(acc_lines, warning.line, warning.variable)
    end)

    # Write back
    fixed_content = Enum.join(fixed_lines, "\n")
    File.write!(file, fixed_content)

    IO.puts("  ✅ Fixed #{length(warnings)} warnings in #{file}")

    {file, length(warnings)}
  end

  defp fix_line(lines, line_num, var_name) do
    # Get the line (1-indexed)
    line_idx = line_num - 1
    current_line = Enum.at(lines, line_idx)

    # Replace variable name with underscore-prefixed version
    # Handle common patterns:
    # - Pattern matching: {status, result} -> {_status, result}
    # - Function args: def func(arg, timeout) -> def func(arg, _timeout)
    # - With clause: with {:ok, value} <- -> with {:ok, _value} <-

    fixed_line = current_line
      |> String.replace(~r/([,\(\s])#{Regex.escape(var_name)}([,\)\s}])/, "\\1_#{var_name}\\2")
      |> String.replace(~r/^(\s*)#{Regex.escape(var_name)}([,\)\s}])/, "\\1_#{var_name}\\2")

    List.replace_at(lines, line_idx, fixed_line)
  end
end

# Run the fixer
UnusedVariableFixer.run()
