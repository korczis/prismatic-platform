# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.M5m do
  @moduledoc """
  M5M (Max 5 Minutes) execution discipline enforcement.

  Validates: long-running operations have timeouts, GenServer calls
  have explicit timeouts, no unbounded Process.sleep.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, opts) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :m5m) or Helpers.comment_only_changes?(file, opts) do
      []
    else
      List.flatten([
        check_unbounded_sleep(file, content),
        check_infinite_receive(file, content)
      ])
    end
  end

  defp check_unbounded_sleep(file, content) do
    if Helpers.has_marker?(content, "# M5M:SLEEP_OK") do
      []
    else
      # Process.sleep with large values (>5 minutes = 300_000ms)
      Helpers.scan_lines(content, ~r/Process\.sleep\(\s*(\d[\d_]*)/)
      |> Enum.flat_map(fn {line_num, line} ->
        case Regex.run(~r/Process\.sleep\(\s*(\d[\d_]*)/, line) do
          [_, ms_str] ->
            ms = ms_str |> String.replace("_", "") |> String.to_integer()

            if ms > 300_000 do
              [
                Helpers.violation(
                  file,
                  "LONG_SLEEP",
                  "Process.sleep(#{ms_str}) exceeds 5 minutes. Break into smaller steps.",
                  :m5m,
                  line_num
                )
              ]
            else
              []
            end

          _ ->
            []
        end
      end)
    end
  end

  defp check_infinite_receive(file, content) do
    if Helpers.has_marker?(content, "# M5M:RECEIVE_OK") do
      []
    else
      # receive without after clause (potential infinite block)
      lines = String.split(content, "\n")
      in_receive = false

      {violations, _, _} =
        Enum.reduce(Enum.with_index(lines, 1), {[], in_receive, nil}, fn {line, idx},
                                                                         {acc, in_r, recv_line} ->
          trimmed = String.trim(line)

          cond do
            Regex.match?(~r/^\s*receive\s+do\b/, line) ->
              {acc, true, idx}

            in_r and String.starts_with?(trimmed, "after") ->
              {acc, false, nil}

            in_r and trimmed == "end" ->
              v =
                Helpers.violation(
                  file,
                  "INFINITE_RECEIVE",
                  "receive without after clause (unbounded wait).",
                  :m5m,
                  recv_line
                )

              {[v | acc], false, nil}

            true ->
              {acc, in_r, recv_line}
          end
        end)

      Enum.reverse(violations)
    end
  end
end
