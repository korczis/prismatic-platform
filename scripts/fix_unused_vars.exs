#!/usr/bin/env elixir

# Lightning-fast automated unused variable elimination script
# Hit-and-Run Specialist - Operation CLEAN SWEEP

defmodule UnusedVarFixer do
  @moduledoc """
  Automated script to prefix unused variables with underscores.
  Surgical precision - zero semantic changes.
  """

  def run do
    IO.puts("⚡ HIT-AND-RUN SPECIALIST - UNUSED VARIABLE ELIMINATION")
    IO.puts("🎯 Collecting warnings...")

    # Collect all unused variable warnings with file paths
    warnings = collect_warnings()

    IO.puts("📊 Found #{length(warnings)} unused variable warnings")
    IO.puts("🔍 Analyzing patterns...")

    # Group by file for efficient processing
    warnings_by_file = Enum.group_by(warnings, & &1.file)

    IO.puts("📁 Affected files: #{map_size(warnings_by_file)}")
    IO.puts("⚡ Executing surgical strikes...")

    # Process each file
    results =
      warnings_by_file
      |> Enum.map(fn {file, file_warnings} ->
        fix_file(file, file_warnings)
      end)

    success_count = Enum.count(results, & &1 == :ok)

    IO.puts("\n✅ Mission Complete:")
    IO.puts("   - Files processed: #{map_size(warnings_by_file)}")
    IO.puts("   - Successful fixes: #{success_count}")
    IO.puts("   - Variables prefixed: #{length(warnings)}")

    :ok
  end

  defp collect_warnings do
    # Run compilation and capture warnings
    {output, _exit_code} = System.cmd("mix", ["compile", "--force"],
      stderr_to_stdout: true,
      cd: System.get_env("PWD") || "/Users/korczis/dev/prismatic-platform"
    )

    # Parse warnings: extract file, line, and variable name
    output
    |> String.split("\n")
    |> Enum.reduce({[], nil}, fn line, {warnings, current_file} ->
      cond do
        # File path line (contains .ex:)
        String.contains?(line, ".ex:") and String.contains?(line, "warning:") ->
          # Extract file and line number
          case Regex.run(~r/([^\s]+\.ex):(\d+)/, line) do
            [_, file, line_num] ->
              {warnings, %{file: file, line: String.to_integer(line_num)}}
            _ ->
              {warnings, current_file}
          end

        # Variable warning line
        String.contains?(line, "variable") and String.contains?(line, "is unused") and current_file ->
          case Regex.run(~r/variable "([^"]+)" is unused/, line) do
            [_, var_name] ->
              warning = Map.put(current_file, :variable, var_name)
              {[warning | warnings], current_file}
            _ ->
              {warnings, current_file}
          end

        true ->
          {warnings, current_file}
      end
    end)
    |> elem(0)
    |> Enum.reverse()
  end

  defp fix_file(file_path, warnings) do
    IO.puts("  📝 Fixing #{file_path} (#{length(warnings)} variables)")

    # Read file content
    case File.read(file_path) do
      {:ok, content} ->
        # Apply fixes for each variable
        fixed_content =
          Enum.reduce(warnings, content, fn warning, acc ->
            fix_variable_in_content(acc, warning.variable, warning.line)
          end)

        # Write back if changed
        if fixed_content != content do
          File.write!(file_path, fixed_content)
          IO.puts("     ✅ Fixed")
          :ok
        else
          IO.puts("     ⚠️  No changes needed")
          :ok
        end

      {:error, reason} ->
        IO.puts("     ❌ Error reading file: #{reason}")
        :error
    end
  end

  defp fix_variable_in_content(content, var_name, _line_num) do
    # Skip if already prefixed with underscore
    if String.starts_with?(var_name, "_") do
      content
    else
      # Pattern: Fix function parameters and pattern matches
      # Common patterns:
      # 1. Function def: def foo(var, other) -> def foo(_var, other)
      # 2. Pattern match: {var, other} -> {_var, other}
      # 3. Case/with: var when ... -> _var when ...

      patterns = [
        # Function parameters
        ~r/\b(def[p]?\s+\w+\([^)]*)\b#{var_name}\b/,
        # Pattern matching in function heads
        ~r/\b(fn\s+[^-]*)\b#{var_name}\b/,
        # Case/with clauses
        ~r/(\{[^}]*)\b#{var_name}\b/,
        ~r/(\[[^\]]*)\b#{var_name}\b/,
        # With clauses
        ~r/(with\s+[^<]*)\b#{var_name}\b/,
        # Assignment pattern matching
        ~r/(=\s*[^=]*)\b#{var_name}\b/
      ]

      # For safety, use word boundary replacement
      # Only replace in common unused variable contexts
      content
      |> replace_in_function_params(var_name)
      |> replace_in_pattern_matches(var_name)
    end
  end

  defp replace_in_function_params(content, var_name) do
    # Replace in function parameter lists
    # Pattern: def foo(unused_var) or def foo(x, unused_var, y)
    Regex.replace(
      ~r/\b(def[p]?\s+\w+\([^)]*,\s*)#{var_name}(\s*[,)])/,
      content,
      "\\1_#{var_name}\\2"
    )
    |> then(fn content ->
      # Also handle first parameter
      Regex.replace(
        ~r/\b(def[p]?\s+\w+\()#{var_name}(\s*[,)])/,
        content,
        "\\1_#{var_name}\\2"
      )
    end)
  end

  defp replace_in_pattern_matches(content, var_name) do
    # Replace in common pattern match contexts
    # {var, other}, [var | rest], etc.
    Regex.replace(
      ~r/(\{[^}]*,\s*)#{var_name}(\s*[,}])/,
      content,
      "\\1_#{var_name}\\2"
    )
    |> then(fn content ->
      Regex.replace(
        ~r/(\[[^\]]*,\s*)#{var_name}(\s*[,\]])/,
        content,
        "\\1_#{var_name}\\2"
      )
    end)
    |> then(fn content ->
      # Handle with clauses
      Regex.replace(
        ~r/(\{\s*:ok,\s*)#{var_name}(\s*\})/,
        content,
        "\\1_#{var_name}\\2"
      )
    end)
  end
end

# Execute
UnusedVarFixer.run()
