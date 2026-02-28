#!/usr/bin/env elixir
# ALPHA SQUAD MISSION: @impl Annotations Automation
#
# This script adds missing `@impl true` annotations to callback functions
# in modules that implement behaviours (GenServer, Supervisor, Phoenix.LiveView, etc.)
#
# Usage:
#   elixir scripts/transform_impl_annotations.exs --dry-run   # Preview changes
#   elixir scripts/transform_impl_annotations.exs             # Apply changes
#   elixir scripts/transform_impl_annotations.exs --verbose   # Apply with details

defmodule ImplAnnotationTransformer do
  @moduledoc """
  Transforms Elixir source files to add missing `@impl true` annotations
  before callback functions in modules implementing behaviours.

  SAFE APPROACH: Uses regex-based line-by-line analysis to add @impl
  only where it's definitively missing.
  """

  # GenServer callbacks that are unambiguous
  @genserver_callbacks MapSet.new(~w(handle_call handle_cast handle_continue terminate code_change format_status))

  # Supervisor callbacks (init is shared between GenServer and Supervisor)
  @supervisor_callbacks MapSet.new(~w())

  # Application callbacks
  @application_callbacks MapSet.new(~w(start stop prep_stop config_change))

  # GenStage callbacks
  @genstage_callbacks MapSet.new(~w(handle_demand handle_events handle_cancel handle_subscribe))

  # Phoenix.LiveView callbacks (excluding mount and handle_event which are ambiguous)
  @liveview_callbacks MapSet.new(~w(handle_params))

  # Phoenix.Channel callbacks
  @channel_callbacks MapSet.new(~w(join handle_in handle_out))

  # Mapping of callback to the behaviour it belongs to
  @callback_to_behaviour %{
    "handle_call" => "GenServer",
    "handle_cast" => "GenServer",
    "handle_continue" => "GenServer",
    "terminate" => "GenServer",
    "code_change" => "GenServer",
    "format_status" => "GenServer",
    "start" => "Application",
    "stop" => "Application",
    "prep_stop" => "Application",
    "config_change" => "Application",
    "handle_demand" => "GenStage",
    "handle_events" => "GenStage",
    "handle_cancel" => "GenStage",
    "handle_subscribe" => "GenStage",
    "handle_params" => "Phoenix.LiveView",
    "join" => "Phoenix.Channel",
    "handle_in" => "Phoenix.Channel",
    "handle_out" => "Phoenix.Channel"
  }

  # All safe callbacks
  @all_safe_callbacks MapSet.union(
    MapSet.union(@genserver_callbacks, @application_callbacks),
    MapSet.union(
      MapSet.union(@genstage_callbacks, @liveview_callbacks),
      @channel_callbacks
    )
  )

  # Behaviours patterns
  @behaviour_use_patterns %{
    "GenServer" => ~r/use GenServer/,
    "Supervisor" => ~r/use Supervisor/,
    "Application" => ~r/use Application/,
    "GenStage" => ~r/use GenStage/,
    "Phoenix.LiveView" => ~r/use Phoenix\.LiveView/,
    "Phoenix.LiveComponent" => ~r/use Phoenix\.LiveComponent/,
    "Phoenix.Channel" => ~r/use Phoenix\.Channel/
  }

  def run(args \\ []) do
    dry_run = "--dry-run" in args
    verbose = "--verbose" in args

    IO.puts("\n========================================")
    IO.puts("  ALPHA SQUAD: @impl Annotation Transformer")
    IO.puts("========================================")
    IO.puts("  Mode: #{if dry_run, do: "DRY RUN (preview only)", else: "LIVE (applying changes)"}")
    IO.puts("  Verbose: #{verbose}")
    IO.puts("========================================\n")

    # Find all Elixir files in apps/*/lib (excluding deps)
    files = find_elixir_files()
    IO.puts("Found #{length(files)} Elixir files to analyze\n")

    # Process each file
    results = files
    |> Enum.map(fn file -> process_file(file, dry_run, verbose) end)
    |> Enum.filter(fn {_, count, _} -> count > 0 end)

    # Summary
    total_files = length(results)
    total_annotations = results |> Enum.map(fn {_, count, _} -> count end) |> Enum.sum()

    IO.puts("\n========================================")
    IO.puts("  MISSION SUMMARY")
    IO.puts("========================================")
    IO.puts("  Files modified: #{total_files}")
    IO.puts("  Annotations added: #{total_annotations}")
    IO.puts("  Estimated QDP eliminated: #{total_annotations}")
    IO.puts("========================================")

    if dry_run do
      IO.puts("\n  Run without --dry-run to apply changes")
    else
      IO.puts("\n  Changes applied successfully!")
      IO.puts("  Run 'mix compile --warnings-as-errors' to verify")
    end

    # Return summary for scripting
    {total_files, total_annotations}
  end

  defp find_elixir_files do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.reject(fn path -> String.contains?(path, "/deps/") end)
    |> Enum.sort()
  end

  defp process_file(file_path, dry_run, verbose) do
    content = File.read!(file_path)

    # Detect which behaviours this file uses
    behaviours = detect_behaviours(content)

    if Enum.empty?(behaviours) do
      {file_path, 0, content}
    else
      {new_content, count} = add_impl_annotations(content, behaviours)

      if count > 0 do
        if verbose do
          IO.puts("  [#{count} annotations] #{file_path}")
        end

        unless dry_run do
          File.write!(file_path, new_content)
        end

        {file_path, count, new_content}
      else
        {file_path, 0, content}
      end
    end
  end

  defp detect_behaviours(content) do
    @behaviour_use_patterns
    |> Enum.filter(fn {_behaviour, pattern} ->
      Regex.match?(pattern, content)
    end)
    |> Enum.map(fn {behaviour, _} -> behaviour end)
    |> MapSet.new()
  end

  defp add_impl_annotations(content, behaviours) do
    lines = String.split(content, "\n")
    indexed_lines = Enum.with_index(lines)

    # Find all function definitions that need @impl
    modifications = indexed_lines
    |> Enum.reduce([], fn {line, idx}, acc ->
      case needs_impl?(line, lines, idx, behaviours) do
        {:needs_impl, indent} -> [{idx, indent} | acc]
        :no_impl_needed -> acc
      end
    end)
    |> Enum.reverse()

    # Apply modifications in reverse order (so indices remain valid)
    {new_lines, count} = modifications
    |> Enum.reverse()
    |> Enum.reduce({lines, 0}, fn {idx, indent}, {current_lines, c} ->
      # Insert @impl true before the line at idx
      impl_line = "#{indent}@impl true"
      new_lines = List.insert_at(current_lines, idx, impl_line)
      {new_lines, c + 1}
    end)

    new_content = Enum.join(new_lines, "\n")
    {new_content, count}
  end

  defp needs_impl?(line, all_lines, idx, behaviours) do
    trimmed = String.trim(line)

    # Check if this is a callback function definition
    case extract_callback_name(trimmed) do
      nil -> :no_impl_needed
      callback_name ->
        # Check if this callback belongs to a behaviour we use
        case Map.get(@callback_to_behaviour, callback_name) do
          nil -> :no_impl_needed
          required_behaviour ->
            if MapSet.member?(behaviours, required_behaviour) do
              # Now check if there's already an @impl above this line
              if has_impl_immediately_above?(all_lines, idx) do
                :no_impl_needed
              else
                indent = get_indent(line)
                {:needs_impl, indent}
              end
            else
              :no_impl_needed
            end
        end
    end
  end

  defp extract_callback_name(trimmed) do
    cond do
      String.starts_with?(trimmed, "def ") or String.starts_with?(trimmed, "defp ") ->
        case Regex.run(~r/^defp?\s+([a-z_][a-z0-9_]*)\s*\(/, trimmed) do
          [_, func_name] ->
            if MapSet.member?(@all_safe_callbacks, func_name), do: func_name, else: nil
          _ -> nil
        end
      true -> nil
    end
  end

  defp has_impl_immediately_above?(all_lines, idx) do
    # Look at the lines immediately above (up to 10 lines), skipping comments, docs, specs
    # Stop when we hit an @impl, another def, or module-level code
    check_lines_above(all_lines, idx - 1, 10)
  end

  defp check_lines_above(_all_lines, idx, _remaining) when idx < 0, do: false
  defp check_lines_above(_all_lines, _idx, 0), do: false

  defp check_lines_above(all_lines, idx, remaining) do
    line = Enum.at(all_lines, idx)
    trimmed = String.trim(line)

    cond do
      # Found @impl - already annotated
      String.starts_with?(trimmed, "@impl") -> true

      # Another function definition - stop looking
      String.starts_with?(trimmed, "def ") -> false
      String.starts_with?(trimmed, "defp ") -> false

      # Module-level constructs - stop looking
      String.starts_with?(trimmed, "defmodule ") -> false
      String.starts_with?(trimmed, "use ") -> false
      String.starts_with?(trimmed, "@behaviour ") -> false

      # Skip these and keep looking
      trimmed == "" -> check_lines_above(all_lines, idx - 1, remaining - 1)
      String.starts_with?(trimmed, "#") -> check_lines_above(all_lines, idx - 1, remaining - 1)
      String.starts_with?(trimmed, "@doc") -> check_lines_above(all_lines, idx - 1, remaining - 1)
      String.starts_with?(trimmed, "@spec") -> check_lines_above(all_lines, idx - 1, remaining - 1)
      String.starts_with?(trimmed, "@typedoc") -> check_lines_above(all_lines, idx - 1, remaining - 1)
      String.starts_with?(trimmed, "\"\"\"") -> check_lines_above(all_lines, idx - 1, remaining - 1)
      trimmed == "\"\"\"" -> check_lines_above(all_lines, idx - 1, remaining - 1)

      # Unknown line - could be part of a multi-line doc, keep looking
      true -> check_lines_above(all_lines, idx - 1, remaining - 1)
    end
  end

  defp get_indent(line) do
    case Regex.run(~r/^(\s*)/, line) do
      [_, indent] -> indent
      _ -> ""
    end
  end
end

# Run the transformer
args = System.argv()
ImplAnnotationTransformer.run(args)
