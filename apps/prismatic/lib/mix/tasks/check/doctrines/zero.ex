# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Zero do
  @moduledoc """
  ZERO (Zero Error Runtime Operations) doctrine enforcement.

  Detects runtime error patterns: bare rescue, String.to_atom,
  unsafe binary_to_term, silenced errors, Process.exit.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @checks [
    {:bare_rescue, ~r/rescue\s*$|rescue\s+_\s*->/, "BARE_RESCUE",
     "Bare rescue without specific exception. Use 'rescue e in [SpecificError] ->'",
     "ZERO:BARE_RESCUE_OK"},
    {:catch_exit, ~r/catch\s+:exit/, "CATCH_EXIT",
     "catch :exit detected. Handle exit reasons explicitly or use supervision trees.",
     "ZERO:CATCH_EXIT_OK"},
    {:silenced_error, ~r/rescue.*->.*(:ok|nil|:error)\s*$/, "SILENCED_ERROR",
     "Error silenced in rescue. Log or propagate errors explicitly.", "ZERO:SILENCE_OK"},
    {:process_exit, ~r/Process\.exit\(/, "PROCESS_EXIT",
     "Process.exit/2 detected. Prefer GenServer.stop/1 or supervision.", "ZERO:PROCESS_EXIT_OK"},
    {:string_to_atom, ~r/String\.to_atom\(/, "STRING_TO_ATOM",
     "String.to_atom/1 (atom table exhaustion). Use String.to_existing_atom/1.",
     "ZERO:TO_ATOM_OK"},
    {:bare_raise, ~r/raise\s+"[^"]*"\s*$/, "BARE_RAISE",
     "raise with bare string. Define structured exceptions (defexception).",
     "ZERO:BARE_RAISE_OK"},
    {:unsafe_binary, ~r/:erlang\.binary_to_term\(/, "UNSAFE_DESERIALIZE",
     ":erlang.binary_to_term without [:safe]. Use :erlang.binary_to_term(data, [:safe]).",
     "ZERO:BINARY_TERM_OK"}
  ]

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, opts) do
    full_content = Helpers.read_file(file)

    if Helpers.exempt?(full_content, file, :zero) do
      []
    else
      if Helpers.comment_only_changes?(file) do
        []
      else
        # In --changed mode, only scan newly-added lines to avoid
        # false positives from pre-existing violations in unchanged code.
        scan_content = Helpers.scannable_content(file, opts)

        Enum.flat_map(@checks, fn {_id, pattern, check_name, message, marker} ->
          check_pattern(file, full_content, scan_content, pattern, check_name, message, marker)
        end)
      end
    end
  end

  defp check_pattern(file, full_content, scan_content, pattern, check_name, message, marker) do
    if Helpers.has_marker?(full_content, "# #{marker}") do
      []
    else
      matches = Helpers.scan_lines(scan_content, pattern)

      # Special case: unsafe_binary - skip if [:safe] is present on same line
      matches =
        if check_name == "UNSAFE_DESERIALIZE" do
          Enum.reject(matches, fn {_line, text} ->
            String.contains?(text, "[:safe]")
          end)
        else
          matches
        end

      # Filter BARE_RESCUE false positives
      lines_list = String.split(scan_content, "\n")

      matches =
        if check_name == "BARE_RESCUE" do
          Enum.reject(matches, fn {line_num, _text} ->
            next = Enum.at(lines_list, line_num)

            next != nil and
              (Regex.match?(~r/^\s+\w+\s+in\s+\[/, next) or
                 Regex.match?(~r/^\s+[A-Z]\w+(\.\w+)*\s*->/, next))
          end)
        else
          matches
        end

      Enum.map(matches, fn {line, _text} ->
        Helpers.violation(file, check_name, message, :zero, line)
      end)
    end
  end
end
