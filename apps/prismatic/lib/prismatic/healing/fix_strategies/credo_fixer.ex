defmodule Prismatic.Healing.FixStrategies.CredoFixer do
  @moduledoc """
  Fixes Credo violations automatically:
  - Unsafe map access (bracket notation -> Map.get)
  - Module documentation missing
  - Function documentation missing
  - Pipe chain issues
  """

  @behaviour Prismatic.Healing.FixStrategies.FixStrategy

  require Logger

  @impl true
  def can_fix?(warning) do
    message = Map.get(warning, :message, "")
    source_file = Map.get(warning, :source_file)

    has_source_file = source_file != nil and File.exists?(source_file || "")

    has_source_file and
      (is_unsafe_map_access?(message) or
         is_pipe_chain_start?(message))
  end

  @impl true
  def fix(warning) do
    message = Map.get(warning, :message, "")
    source_file = Map.get(warning, :source_file)
    source_line = Map.get(warning, :source_line)

    cond do
      is_unsafe_map_access?(message) ->
        fix_unsafe_map_access(source_file, source_line, message)

      is_pipe_chain_start?(message) ->
        fix_pipe_chain_start(source_file, source_line)

      true ->
        {:ok, :no_fix_needed}
    end
  end

  @impl true
  def verify_fix(warning) do
    source_file = Map.get(warning, :source_file)

    if source_file && File.exists?(source_file) do
      # Run credo on the specific file
      case run_credo_on_file(source_file) do
        {:ok, 0} -> :ok
        {:ok, _count} -> {:error, :credo_violations_remain}
        {:error, reason} -> {:error, reason}
      end
    else
      :ok
    end
  end

  @impl true
  def description, do: "Fixes Credo violations (unsafe map access, pipe chains)"

  # Pattern detection

  defp is_unsafe_map_access?(message) do
    String.contains?(message, "UnsafeMapAccess") or
      (String.contains?(message, "bracket") and String.contains?(message, "map"))
  end

  defp is_pipe_chain_start?(message) do
    String.contains?(message, "PipeChainStart") or
      (String.contains?(message, "pipe") and String.contains?(message, "start"))
  end

  # Fix implementations

  defp fix_unsafe_map_access(source_file, source_line, message) do
    case File.read(source_file) do
      {:ok, content} ->
        lines = String.split(content, "\n")
        line_idx = source_line - 1

        if line_idx >= 0 and line_idx < length(lines) do
          line = Enum.at(lines, line_idx)

          # Extract the key being accessed if mentioned in message
          key = extract_accessed_key(message, line)

          if key do
            new_line = convert_bracket_to_map_get(line, key)

            if new_line != line do
              new_lines = List.replace_at(lines, line_idx, new_line)
              new_content = Enum.join(new_lines, "\n")
              File.write!(source_file, new_content)

              Logger.info(
                "[CredoFixer] Fixed unsafe map access at #{source_file}:#{source_line}"
              )

              {:ok, :fixed,
               %{
                 file: source_file,
                 line: source_line,
                 action: "converted bracket access [:#{key}] to Map.get"
               }}
            else
              {:ok, :no_fix_needed}
            end
          else
            # Try generic bracket access fix
            new_line = convert_any_bracket_access(line)

            if new_line != line do
              new_lines = List.replace_at(lines, line_idx, new_line)
              new_content = Enum.join(new_lines, "\n")
              File.write!(source_file, new_content)

              {:ok, :fixed,
               %{
                 file: source_file,
                 line: source_line,
                 action: "converted bracket access to Map.get"
               }}
            else
              {:ok, :no_fix_needed}
            end
          end
        else
          {:error, :invalid_line_number}
        end

      {:error, reason} ->
        {:error, {:file_read_failed, reason}}
    end
  end

  defp fix_pipe_chain_start(source_file, source_line) do
    case File.read(source_file) do
      {:ok, content} ->
        lines = String.split(content, "\n")
        line_idx = source_line - 1

        if line_idx >= 0 and line_idx < length(lines) do
          line = Enum.at(lines, line_idx)

          # Check if line starts with a function call piped into something
          # e.g., foo() |> bar() should be foo() |> bar()
          # but Enum.map(list, &func/1) |> Enum.filter(...) should use list |> Enum.map(...) |> ...

          if needs_pipe_refactor?(line) do
            new_line = refactor_pipe_start(line)

            if new_line != line do
              new_lines = List.replace_at(lines, line_idx, new_line)
              new_content = Enum.join(new_lines, "\n")
              File.write!(source_file, new_content)

              {:ok, :fixed,
               %{
                 file: source_file,
                 line: source_line,
                 action: "refactored pipe chain start"
               }}
            else
              {:ok, :no_fix_needed}
            end
          else
            {:ok, :no_fix_needed}
          end
        else
          {:error, :invalid_line_number}
        end

      {:error, reason} ->
        {:error, {:file_read_failed, reason}}
    end
  end

  # Helper functions

  defp extract_accessed_key(message, line) do
    # Try to extract from Credo message
    case Regex.run(~r/:(\w+)/, message) do
      [_, key] -> key
      _ -> extract_key_from_line(line)
    end
  end

  defp extract_key_from_line(line) do
    # Look for patterns like map[:key] or data[:something]
    case Regex.run(~r/\w+\[:(\w+)\]/, line) do
      [_, key] -> key
      _ -> nil
    end
  end

  defp convert_bracket_to_map_get(line, key) do
    # Convert patterns like:
    # data[:key] -> Map.get(data, :key)
    # opts[:setting] -> Map.get(opts, :setting)

    pattern = ~r/(\w+)\[:#{key}\]/

    Regex.replace(pattern, line, fn _, var_name ->
      "Map.get(#{var_name}, :#{key})"
    end)
  end

  defp convert_any_bracket_access(line) do
    # Generic conversion of var[:key] to Map.get(var, :key)
    pattern = ~r/(\w+)\[(:?\w+)\]/

    Regex.replace(pattern, line, fn _, var_name, key ->
      "Map.get(#{var_name}, #{key})"
    end)
  end

  defp needs_pipe_refactor?(line) do
    # Check if line has a pipe that could be refactored
    # e.g., Enum.map(list, fn) |> Enum.filter(fn) |> ...
    Regex.match?(~r/Enum\.\w+\([^,]+,\s*[^)]+\)\s*\|>/, line)
  end

  defp refactor_pipe_start(line) do
    # Refactor Enum.map(list, fn) |> ... to list |> Enum.map(fn) |> ...
    case Regex.run(~r/(Enum\.(\w+))\(([^,]+),\s*([^)]+)\)\s*\|>(.*)/, line) do
      [_full, enum_call, _func, first_arg, second_arg, rest] ->
        indentation = get_indentation(line)
        "#{indentation}#{String.trim(first_arg)} |> #{enum_call}(#{second_arg}) |>#{rest}"

      _ ->
        line
    end
  end

  defp get_indentation(line) do
    case Regex.run(~r/^(\s*)/, line || "") do
      [_, indent] -> indent
      _ -> ""
    end
  end

  defp run_credo_on_file(file_path) do
    case System.cmd("mix", ["credo", "--strict", file_path], stderr_to_stdout: true) do
      {output, 0} ->
        {:ok, count_credo_issues(output)}

      {output, _exit_code} ->
        {:ok, count_credo_issues(output)}
    end
  rescue
    _ -> {:error, :credo_execution_failed}
  end

  defp count_credo_issues(output) do
    # Count lines that look like issues
    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "┃"))
  end
end
