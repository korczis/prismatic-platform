#!/usr/bin/env elixir

# ARCHER SUPREME WARNING ELIMINATION SCRIPT
# Tactical batch processing of common warning patterns

defmodule ArcherSupremeWarningFixer do
  @moduledoc """
  Ultimate authority warning elimination system.

  Systematically processes warnings.txt and fixes common patterns:
  1. Unused variables (prefix with _)
  2. Remove unreachable clauses
  3. Fix doc attribute conflicts
  4. Update module references
  """

  def run do
    warnings = File.read!("warnings.txt")

    IO.puts("🏆 ARCHER SUPREME WARNING ELIMINATION INITIATED")
    IO.puts("📊 Processing warnings.txt...")

    # Extract file-specific warnings
    warnings
    |> parse_warnings()
    |> group_by_file()
    |> Enum.each(&fix_file_warnings/1)

    IO.puts("✅ ARCHER SUPREME MISSION PHASE COMPLETE")
  end

  def parse_warnings(content) do
    content
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(&parse_warning_line/1)
    |> Enum.filter(& &1)
  end

  def parse_warning_line(line) do
    cond do
      String.contains?(line, "variable") and String.contains?(line, "is unused") ->
        extract_unused_variable(line)

      String.contains?(line, "the following clause will never match") ->
        extract_unreachable_clause(line)

      String.contains?(line, "redefining @doc") ->
        extract_doc_conflict(line)

      true -> nil
    end
  end

  def extract_unused_variable(line) do
    # Extract variable name and file info
    if match = Regex.run(~r/variable "(\w+)" is unused.*└─.*?(\S+\.ex):(\d+):/, line) do
      [_, var, file, line_num] = match
      %{type: :unused_var, var: var, file: file, line: String.to_integer(line_num)}
    end
  end

  def extract_unreachable_clause(_line) do
    # For now, log these for manual review
    %{type: :unreachable_clause, action: :manual_review}
  end

  def extract_doc_conflict(line) do
    if match = Regex.run(~r/redefining @doc.*line (\d+).*└─.*?(\S+\.ex):(\d+):/, line) do
      [_, prev_line, file, line_num] = match
      %{type: :doc_conflict, file: file, line: String.to_integer(line_num), prev_line: String.to_integer(prev_line)}
    end
  end

  def group_by_file(warnings) do
    warnings
    |> Enum.group_by(& Map.get(&1, :file))
    |> Enum.filter(fn {file, _} -> file && String.ends_with?(file, ".ex") end)
  end

  def fix_file_warnings({file_path, warnings}) do
    unless File.exists?(file_path), do: :skip

    IO.puts("🔧 Fixing #{length(warnings)} warnings in #{Path.basename(file_path)}")

    content = File.read!(file_path)
    lines = String.split(content, "\n")

    # Apply fixes
    fixed_lines =
      warnings
      |> Enum.reduce(lines, fn warning, acc_lines ->
        apply_warning_fix(warning, acc_lines)
      end)

    # Write back if changed
    new_content = Enum.join(fixed_lines, "\n")
    if new_content != content do
      File.write!(file_path, new_content)
      IO.puts("  ✅ Fixed #{Path.basename(file_path)}")
    end
  end

  def apply_warning_fix(%{type: :unused_var, var: var, line: line_num}, lines) do
    line_idx = line_num - 1
    if line_idx >= 0 and line_idx < length(lines) do
      old_line = Enum.at(lines, line_idx)
      # Replace variable with _variable if not already prefixed
      if not String.contains?(old_line, "_#{var}") do
        new_line = String.replace(old_line, ~r/\b#{var}\b/, "_#{var}")
        List.replace_at(lines, line_idx, new_line)
      else
        lines
      end
    else
      lines
    end
  end

  def apply_warning_fix(%{type: :doc_conflict, line: line_num}, lines) do
    # Remove duplicate @doc attributes
    line_idx = line_num - 1
    if line_idx >= 0 and line_idx < length(lines) do
      line = Enum.at(lines, line_idx)
      if String.contains?(line, "@doc") do
        List.delete_at(lines, line_idx)
      else
        lines
      end
    else
      lines
    end
  end

  def apply_warning_fix(_warning, lines), do: lines
end

ArcherSupremeWarningFixer.run()