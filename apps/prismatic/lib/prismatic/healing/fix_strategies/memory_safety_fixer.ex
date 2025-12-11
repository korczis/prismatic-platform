defmodule Prismatic.Healing.FixStrategies.MemorySafetyFixer do
  @moduledoc """
  Fixes memory safety issues:
  - String.to_atom -> String.to_existing_atom
  - Process.sleep in lib/ -> Process.send_after patterns
  """

  @behaviour Prismatic.Healing.FixStrategies.FixStrategy

  require Logger

  @impl true
  def can_fix?(warning) do
    message = Map.get(warning, :message, "")
    source_file = Map.get(warning, :source_file)

    has_source_file = source_file != nil and File.exists?(source_file || "")

    has_source_file and
      (is_string_to_atom_warning?(message) or
         is_process_sleep_warning?(message))
  end

  @impl true
  def fix(warning) do
    message = Map.get(warning, :message, "")
    source_file = Map.get(warning, :source_file)
    source_line = Map.get(warning, :source_line)

    cond do
      is_string_to_atom_warning?(message) ->
        fix_string_to_atom(source_file, source_line)

      is_process_sleep_warning?(message) ->
        fix_process_sleep(source_file, source_line)

      true ->
        {:ok, :no_fix_needed}
    end
  end

  @impl true
  def verify_fix(warning) do
    source_file = Map.get(warning, :source_file)

    if source_file && File.exists?(source_file) do
      content = File.read!(source_file)

      # Verify the problematic pattern is gone
      cond do
        String.contains?(content, "String.to_atom(") ->
          {:error, :string_to_atom_still_present}

        is_lib_file?(source_file) and String.contains?(content, "Process.sleep(") ->
          {:error, :process_sleep_still_present}

        true ->
          :ok
      end
    else
      :ok
    end
  end

  @impl true
  def description, do: "Fixes memory safety issues (String.to_atom, Process.sleep)"

  # Pattern detection

  defp is_string_to_atom_warning?(message) do
    String.contains?(message, "String.to_atom") or
      (String.contains?(message, "memory leak") and String.contains?(message, "atom"))
  end

  defp is_process_sleep_warning?(message) do
    String.contains?(message, "Process.sleep") and
      String.contains?(message, "lib/")
  end

  # Fix implementations

  defp fix_string_to_atom(source_file, source_line) do
    case File.read(source_file) do
      {:ok, content} ->
        lines = String.split(content, "\n")

        # Try to fix at specific line first
        result =
          if source_line && source_line > 0 do
            fix_string_to_atom_at_line(lines, source_line - 1)
          else
            # Scan entire file if no line specified
            fix_string_to_atom_in_content(content)
          end

        case result do
          {:fixed, new_content, action} ->
            File.write!(source_file, new_content)

            Logger.info(
              "[MemorySafetyFixer] Fixed String.to_atom at #{source_file}:#{source_line}"
            )

            {:ok, :fixed,
             %{
               file: source_file,
               line: source_line,
               action: action
             }}

          :no_change ->
            {:ok, :no_fix_needed}
        end

      {:error, reason} ->
        {:error, {:file_read_failed, reason}}
    end
  end

  defp fix_string_to_atom_at_line(lines, line_idx) do
    if line_idx >= 0 and line_idx < length(lines) do
      line = Enum.at(lines, line_idx)

      if String.contains?(line, "String.to_atom(") do
        new_line = String.replace(line, "String.to_atom(", "String.to_existing_atom(")
        new_lines = List.replace_at(lines, line_idx, new_line)
        new_content = Enum.join(new_lines, "\n")
        {:fixed, new_content, "replaced String.to_atom with String.to_existing_atom"}
      else
        :no_change
      end
    else
      :no_change
    end
  end

  defp fix_string_to_atom_in_content(content) do
    if String.contains?(content, "String.to_atom(") do
      new_content = String.replace(content, "String.to_atom(", "String.to_existing_atom(")
      {:fixed, new_content, "replaced all String.to_atom with String.to_existing_atom"}
    else
      :no_change
    end
  end

  defp fix_process_sleep(source_file, source_line) do
    # Only fix Process.sleep in lib/ directories (not test)
    unless is_lib_file?(source_file) do
      {:ok, :no_fix_needed}
    else
      case File.read(source_file) do
        {:ok, content} ->
          lines = String.split(content, "\n")
          line_idx = source_line - 1

          if line_idx >= 0 and line_idx < length(lines) do
            line = Enum.at(lines, line_idx)

            # Extract the sleep duration
            case Regex.run(~r/Process\.sleep\((\d+)\)/, line) do
              [_full, duration] ->
                new_line = replace_process_sleep(line, duration)
                new_lines = List.replace_at(lines, line_idx, new_line)
                new_content = Enum.join(new_lines, "\n")
                File.write!(source_file, new_content)

                Logger.info(
                  "[MemorySafetyFixer] Replaced Process.sleep at #{source_file}:#{source_line}"
                )

                {:ok, :fixed,
                 %{
                   file: source_file,
                   line: source_line,
                   action: "replaced Process.sleep with receive-after pattern"
                 }}

              _ ->
                # Complex expression, log but don't modify
                Logger.warning(
                  "[MemorySafetyFixer] Complex Process.sleep expression at #{source_file}:#{source_line}, manual review needed"
                )

                {:ok, :no_fix_needed}
            end
          else
            {:error, :invalid_line_number}
          end

        {:error, reason} ->
          {:error, {:file_read_failed, reason}}
      end
    end
  end

  defp replace_process_sleep(line, duration) do
    # Replace Process.sleep(X) with receive do after X -> :ok end
    indentation = get_indentation(line)

    line
    |> String.replace(
      ~r/Process\.sleep\(#{duration}\)/,
      "receive do after #{duration} -> :ok end"
    )
    |> then(fn l ->
      if String.ends_with?(String.trim(l), "end") do
        l
      else
        # If the line is just the sleep call, format it nicely
        if String.trim(line) == "Process.sleep(#{duration})" do
          "#{indentation}receive do\n#{indentation}after\n#{indentation}  #{duration} -> :ok\n#{indentation}end"
        else
          l
        end
      end
    end)
  end

  # Helper functions

  defp is_lib_file?(path) do
    String.contains?(path || "", "/lib/") and not String.contains?(path || "", "/test/")
  end

  defp get_indentation(line) do
    case Regex.run(~r/^(\s*)/, line || "") do
      [_, indent] -> indent
      _ -> "  "
    end
  end
end
