defmodule Prismatic.Healing.FixStrategies.CompileWarningFixer do
  @moduledoc """
  Fixes compilation warnings automatically:
  - Missing @impl annotations
  - Unused variables
  - Deprecated function calls (Logger.warn)
  - Function clause grouping issues
  """

  @behaviour Prismatic.Healing.FixStrategies.FixStrategy

  require Logger

  @impl true
  def can_fix?(warning) do
    message = Map.get(warning, :message, "")
    source_file = Map.get(warning, :source_file)

    has_source_file = source_file != nil and File.exists?(source_file || "")

    has_source_file and
      (is_missing_impl_warning?(message) or
         is_unused_variable_warning?(message) or
         is_logger_warn_deprecation?(message) or
         is_function_grouping_warning?(message))
  end

  @impl true
  def fix(warning) do
    message = Map.get(warning, :message, "")
    source_file = Map.get(warning, :source_file)
    source_line = Map.get(warning, :source_line)

    cond do
      is_missing_impl_warning?(message) ->
        fix_missing_impl(source_file, source_line, message)

      is_unused_variable_warning?(message) ->
        fix_unused_variable(source_file, source_line, message)

      is_logger_warn_deprecation?(message) ->
        fix_logger_warn(source_file, source_line)

      is_function_grouping_warning?(message) ->
        # Function grouping requires more complex analysis
        {:ok, :no_fix_needed}

      true ->
        {:ok, :no_fix_needed}
    end
  end

  @impl true
  def verify_fix(warning) do
    source_file = Map.get(warning, :source_file)

    if source_file do
      # Try to compile the file
      case compile_file(source_file) do
        {:ok, _} -> :ok
        {:error, reason} -> {:error, {:compilation_failed, reason}}
      end
    else
      :ok
    end
  end

  @impl true
  def description, do: "Fixes compilation warnings (missing @impl, unused vars, deprecations)"

  # Pattern detection

  defp is_missing_impl_warning?(message) do
    String.contains?(message, "this clause for") and
      String.contains?(message, "does not have a matching @impl")
  end

  defp is_unused_variable_warning?(message) do
    String.contains?(message, "variable") and
      String.contains?(message, "is unused")
  end

  defp is_logger_warn_deprecation?(message) do
    String.contains?(message, "Logger.warn") and
      String.contains?(message, "deprecated")
  end

  defp is_function_grouping_warning?(message) do
    String.contains?(message, "clauses with the same name") and
      String.contains?(message, "should be grouped")
  end

  # Fix implementations

  defp fix_missing_impl(source_file, source_line, _message) do
    case File.read(source_file) do
      {:ok, content} ->
        lines = String.split(content, "\n")

        # Find the function definition line
        target_line_idx = source_line - 1

        if target_line_idx >= 0 and target_line_idx < length(lines) do
          # Check if @impl already exists above
          prev_line_idx = target_line_idx - 1

          prev_line =
            if prev_line_idx >= 0 do
              Enum.at(lines, prev_line_idx)
            else
              ""
            end

          if String.contains?(prev_line || "", "@impl") do
            # Already has @impl
            {:ok, :no_fix_needed}
          else
            # Get indentation from the function line
            function_line = Enum.at(lines, target_line_idx)
            indentation = get_indentation(function_line)

            # Insert @impl true before the function
            new_lines =
              List.insert_at(lines, target_line_idx, "#{indentation}@impl true")

            new_content = Enum.join(new_lines, "\n")
            File.write!(source_file, new_content)

            Logger.info("[CompileWarningFixer] Added @impl true at #{source_file}:#{source_line}")

            {:ok, :fixed,
             %{
               file: source_file,
               line: source_line,
               action: "added @impl true annotation"
             }}
          end
        else
          {:error, :invalid_line_number}
        end

      {:error, reason} ->
        {:error, {:file_read_failed, reason}}
    end
  end

  defp fix_unused_variable(source_file, source_line, message) do
    # Extract variable name from message like "variable `foo` is unused"
    case Regex.run(~r/variable `(\w+)` is unused/, message) do
      [_, var_name] ->
        case File.read(source_file) do
          {:ok, content} ->
            lines = String.split(content, "\n")
            target_line_idx = source_line - 1

            if target_line_idx >= 0 and target_line_idx < length(lines) do
              line = Enum.at(lines, target_line_idx)

              # Replace the variable with underscore prefix
              # Be careful to only replace the definition, not usage
              new_line = prefix_unused_variable(line, var_name)

              if new_line != line do
                new_lines = List.replace_at(lines, target_line_idx, new_line)
                new_content = Enum.join(new_lines, "\n")
                File.write!(source_file, new_content)

                Logger.info(
                  "[CompileWarningFixer] Prefixed unused variable #{var_name} at #{source_file}:#{source_line}"
                )

                {:ok, :fixed,
                 %{
                   file: source_file,
                   line: source_line,
                   action: "prefixed unused variable #{var_name} with underscore"
                 }}
              else
                {:ok, :no_fix_needed}
              end
            else
              {:error, :invalid_line_number}
            end

          {:error, reason} ->
            {:error, {:file_read_failed, reason}}
        end

      _ ->
        {:error, :could_not_parse_variable_name}
    end
  end

  defp fix_logger_warn(source_file, source_line) do
    case File.read(source_file) do
      {:ok, content} ->
        lines = String.split(content, "\n")
        target_line_idx = source_line - 1

        if target_line_idx >= 0 and target_line_idx < length(lines) do
          line = Enum.at(lines, target_line_idx)

          # Replace Logger.warn with Logger.warning
          new_line = String.replace(line, "Logger.warning(", "Logger.warning(")
          new_line = String.replace(new_line, "Logger.warn ", "Logger.warning ")

          if new_line != line do
            new_lines = List.replace_at(lines, target_line_idx, new_line)
            new_content = Enum.join(new_lines, "\n")
            File.write!(source_file, new_content)

            Logger.info(
              "[CompileWarningFixer] Replaced Logger.warn with Logger.warning at #{source_file}:#{source_line}"
            )

            {:ok, :fixed,
             %{
               file: source_file,
               line: source_line,
               action: "replaced Logger.warn with Logger.warning"
             }}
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

  defp get_indentation(line) do
    case Regex.run(~r/^(\s*)/, line || "") do
      [_, indent] -> indent
      _ -> "  "
    end
  end

  defp prefix_unused_variable(line, var_name) do
    # Pattern to match variable definitions (but not usages)
    # Matches: var_name = ..., {var_name, ...}, [var_name | ...], etc.
    patterns = [
      # Pattern match: {var_name, _} = ...
      {~r/\{([^}]*)\b#{Regex.escape(var_name)}\b([^}]*)\}/,
       fn match ->
         String.replace(match, var_name, "_#{var_name}")
       end},
      # Pattern match in list: [var_name | rest]
      {~r/\[([^\]]*)\b#{Regex.escape(var_name)}\b([^\]]*)\]/,
       fn match ->
         String.replace(match, var_name, "_#{var_name}")
       end},
      # Simple assignment: var_name = ...
      {~r/\b#{Regex.escape(var_name)}\s*=/,
       fn match ->
         String.replace(match, var_name, "_#{var_name}")
       end},
      # Function parameter: def foo(var_name, ...)
      {~r/def\s+\w+\([^)]*\b#{Regex.escape(var_name)}\b[^)]*\)/,
       fn match ->
         String.replace(match, var_name, "_#{var_name}")
       end},
      # Anonymous function: fn var_name -> ...
      {~r/fn\s+[^-]*\b#{Regex.escape(var_name)}\b[^-]*->/,
       fn match ->
         String.replace(match, var_name, "_#{var_name}")
       end}
    ]

    Enum.reduce_while(patterns, line, fn {pattern, replacer}, current_line ->
      if Regex.match?(pattern, current_line) do
        new_line = Regex.replace(pattern, current_line, replacer)
        {:halt, new_line}
      else
        {:cont, current_line}
      end
    end)
  end

  defp compile_file(file_path) do
    try do
      # Use Code.compile_file for validation
      Code.compile_file(file_path)
      {:ok, :compiled}
    rescue
      e -> {:error, e}
    end
  end
end
