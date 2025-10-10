#!/usr/bin/env elixir

# Automated Unused Variable Fixer for Operation CLEAN SWEEP
# BRAVO SQUAD - Hit and Run Specialist
# Extracts warnings and fixes them systematically

defmodule UnusedVarFixer do
  def run do
    IO.puts("🎯 BRAVO SQUAD: Automated Unused Variable Elimination")
    IO.puts("=" |> String.duplicate(60))

    # Get all warnings
    {output, _} = System.cmd("mix", ["compile"],
      env: [{"MIX_ENV", "dev"}],
      stderr_to_stdout: true
    )

    warnings = parse_warnings(output)
    IO.puts("\n📊 Found #{length(warnings)} unused variable warnings")

    # Group by file for efficient processing
    by_file = Enum.group_by(warnings, & &1.file)
    IO.puts("📁 Affecting #{map_size(by_file)} files")

    # Fix each file
    fixed_count = Enum.reduce(by_file, 0, fn {file, file_warnings}, acc ->
      count = fix_file(file, file_warnings)
      acc + count
    end)

    IO.puts("\n✅ Fixed #{fixed_count} unused variables")
    IO.puts("🔍 Recompiling to verify...")

    # Verify
    {verify_output, _} = System.cmd("mix", ["compile"],
      env: [{"MIX_ENV", "dev"}],
      stderr_to_stdout: true
    )

    new_warnings = parse_warnings(verify_output)
    IO.puts("\n📊 Result: #{length(new_warnings)} unused variable warnings remaining")
    IO.puts("🎯 Eliminated: #{length(warnings) - length(new_warnings)} warnings")
  end

  defp parse_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.chunk_every(10, 1, :discard)
    |> Enum.flat_map(&extract_warning/1)
  end

  defp extract_warning(lines) do
    # Look for pattern: warning: variable "xyz" is unused
    # Followed by line number and variable location
    case Enum.find_index(lines, &String.contains?(&1, "variable")) do
      nil -> []
      idx ->
        var_line = Enum.at(lines, idx)

        case Regex.run(~r/variable "([^"]+)" is unused/, var_line) do
          [_, var_name] ->
            # Next few lines contain file and line number
            file_line = Enum.find(Enum.drop(lines, idx), &String.contains?(&1, "└─"))

            case file_line && parse_file_location(file_line) do
              {file, line_num} ->
                [%{file: file, line: line_num, variable: var_name}]
              _ ->
                []
            end
          _ -> []
        end
    end
  end

  defp parse_file_location(line) do
    # Parse: └─ lib/file.ex:123:45: Module.function/2
    case Regex.run(~r/└─.*?([\w\/]+\.exs?):(\d+)/, line) do
      [_, file, line_num] -> {file, String.to_integer(line_num)}
      _ -> nil
    end
  end

  defp fix_file(file, warnings) do
    # Try different path resolutions for umbrella app
    possible_paths = [
      Path.join("/Users/korczis/dev/prismatic-platform", file),
      Path.join("/Users/korczis/dev/prismatic-platform/apps/prismatic", file),
      Path.join("/Users/korczis/dev/prismatic-platform/apps/prismatic_web", file)
    ]

    full_path = Enum.find(possible_paths, &File.exists?/1)

    if is_nil(full_path) do
      # IO.puts("⚠️  File not found: #{file}")
      0
    else

    content = File.read!(full_path)
    lines = String.split(content, "\n")

    # Sort warnings by line number (descending) to avoid offset issues
    sorted_warnings = Enum.sort_by(warnings, & &1.line, :desc)

    fixed_lines = Enum.reduce(sorted_warnings, lines, fn warning, acc_lines ->
      fix_line(acc_lines, warning)
    end)

    new_content = Enum.join(fixed_lines, "\n")

    if new_content != content do
      File.write!(full_path, new_content)
      IO.puts("✅ #{file}: Fixed #{length(warnings)} variables")
      length(warnings)
    else
      0
    end
    end
  end

  defp fix_line(lines, %{line: line_num, variable: var_name}) do
    line_idx = line_num - 1

    if line_idx >= 0 and line_idx < length(lines) do
      line = Enum.at(lines, line_idx)

      # Replace variable with underscore-prefixed version
      # Handle various patterns:
      # - Function params: foo(bar, baz)
      # - Pattern matching: {:ok, result}
      # - Assignment: var = value
      new_line =
        line
        |> String.replace(~r/\b#{Regex.escape(var_name)}\b/, "_#{var_name}")

      List.replace_at(lines, line_idx, new_line)
    else
      lines
    end
  end
end

UnusedVarFixer.run()
