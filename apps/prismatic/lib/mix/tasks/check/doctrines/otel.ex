# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Otel do
  @moduledoc """
  OTEL (Observability Telemetry Enforcement Layer) doctrine enforcement.

  Validates: GenServer telemetry, controller logging, rescue block logging,
  API instrumentation.

  ## Bypass Markers

  - `# OTEL:NO_TELEMETRY_OK` — skip the GenServer-telemetry check (file-scope only,
    since the violation is file-level rather than tied to a single line).
  - `# OTEL:SILENT_RESCUE_OK` — skip a rescue-without-logging violation. Works at
    line scope (within ±3 lines of the rescue) for granular per-block opt-out, or
    at file scope for whole-file silence.
  - `# OTEL:NO_LOGGING_OK` — alias for `SILENT_RESCUE_OK`. Predominant existing
    usage (60+ files); honored at both scopes.
  - `# OTEL:EXEMPT` — skip the entire OTEL pillar for this file.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  # Aliases — short forms developers tend to write. Honored at both file and
  # line scope. Keys are canonical markers; values are accepted alternatives.
  @marker_aliases %{
    "OTEL:SILENT_RESCUE_OK" => ["OTEL:NO_LOGGING_OK", "OTEL:RESCUE_OK"],
    "OTEL:NO_TELEMETRY_OK" => ["OTEL:GENSERVER_NO_TELEMETRY_OK", "OTEL:TELEMETRY_OK"]
  }

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, opts) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :otel) or Helpers.comment_only_changes?(file, opts) do
      []
    else
      List.flatten([
        check_genserver_telemetry(file, content),
        check_rescue_logging(file, content)
      ])
    end
  end

  defp check_genserver_telemetry(file, content) do
    if file_marker?(content, "OTEL:NO_TELEMETRY_OK") do
      []
    else
      is_genserver =
        Regex.match?(~r/use GenServer/, content) or
          Regex.match?(~r/@behaviour GenServer/, content)

      if is_genserver and
           not Regex.match?(~r/:telemetry\.execute|Telemetry\.execute|telemetry_event/, content) do
        [
          Helpers.violation(
            file,
            "GENSERVER_NO_TELEMETRY",
            "GenServer without telemetry instrumentation.",
            :otel
          )
        ]
      else
        []
      end
    end
  end

  defp check_rescue_logging(file, content) do
    if file_marker?(content, "OTEL:SILENT_RESCUE_OK") do
      []
    else
      # Find rescue blocks without Logger calls
      lines = String.split(content, "\n")
      in_rescue = false

      {violations, _, _} =
        Enum.reduce(Enum.with_index(lines, 1), {[], in_rescue, nil}, fn {line, idx},
                                                                        {acc, in_r, rescue_line} ->
          trimmed = String.trim(line)

          cond do
            Regex.match?(~r/^\s*rescue\b/, line) ->
              {acc, true, idx}

            in_r and Regex.match?(~r/Logger\.|:telemetry|IO\.inspect/, line) ->
              {acc, false, nil}

            in_r and (Regex.match?(~r/^\s+end\b/, line) or Regex.match?(~r/^\s+after\b/, line)) ->
              v =
                Helpers.violation(
                  file,
                  "SILENT_RESCUE",
                  "Rescue block without logging (line #{rescue_line}). Add Logger call.",
                  :otel,
                  rescue_line
                )

              {[v | acc], false, nil}

            in_r and String.starts_with?(trimmed, "def ") ->
              {acc, false, nil}

            true ->
              {acc, in_r, rescue_line}
          end
        end)

      violations
      |> Enum.reverse()
      |> filter_marked(content, "OTEL:SILENT_RESCUE_OK")
    end
  end

  # File-scope marker check honouring canonical name + aliases. The 60+ files
  # using `# OTEL:NO_LOGGING_OK` rely on this alias resolution.
  @spec file_marker?(String.t(), String.t()) :: boolean()
  defp file_marker?(content, canonical) do
    [canonical | Map.get(@marker_aliases, canonical, [])]
    |> Enum.any?(&Helpers.has_marker?(content, "# #{&1}"))
  end

  # Line-scope filter on a list of violations. Suppresses any whose `:line`
  # has the canonical marker or any alias within ±3 lines.
  @spec filter_marked([Helpers.violation()], String.t(), String.t()) :: [Helpers.violation()]
  defp filter_marked(violations, content, canonical) do
    lines = String.split(content, "\n")
    markers = Enum.map([canonical | Map.get(@marker_aliases, canonical, [])], &"# #{&1}")

    Enum.reject(violations, fn v ->
      v.line != nil and
        Enum.any?(markers, &Helpers.line_scoped_skip?(lines, v.line, &1))
    end)
  end
end
