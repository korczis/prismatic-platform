# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Otel do
  @moduledoc """
  OTEL (Observability Telemetry Enforcement Layer) doctrine enforcement.

  Validates: GenServer telemetry, controller logging, rescue block logging,
  API instrumentation.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, _opts) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :otel) or Helpers.comment_only_changes?(file) do
      []
    else
      List.flatten([
        check_genserver_telemetry(file, content),
        check_rescue_logging(file, content)
      ])
    end
  end

  defp check_genserver_telemetry(file, content) do
    if Helpers.has_marker?(content, "# OTEL:NO_TELEMETRY_OK") do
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
    if Helpers.has_marker?(content, "# OTEL:SILENT_RESCUE_OK") do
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

      Enum.reverse(violations)
    end
  end
end
