# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Perf do
  @moduledoc """
  PERF (Performance Engineering Runtime Fence) doctrine enforcement.

  Detects: N+1 queries, unbounded Repo.all, string concat in loops,
  list ++ appends, sync GenServer.call in async handlers, Enum.count for emptiness.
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
    full_content = Helpers.read_file(file)

    if Helpers.exempt?(full_content, file, :perf) or Helpers.comment_only_changes?(file) do
      []
    else
      # In --changed mode, only scan newly-added lines to avoid
      # false positives from pre-existing violations in unchanged code.
      scan_content = Helpers.scannable_content(file, opts)

      List.flatten([
        check_n_plus_one(file, scan_content),
        check_unbounded_query(file, scan_content),
        check_string_concat_loop(file, scan_content),
        check_enum_count_empty(file, scan_content),
        check_sync_in_async(file, scan_content)
      ])
    end
  end

  defp check_n_plus_one(file, content) do
    if Helpers.has_marker?(content, "# PERF:N_PLUS_ONE_OK"),
      do: [],
      else: do_check_n_plus_one(file, content)
  end

  defp do_check_n_plus_one(file, content) do
    # Look for Repo calls inside Enum iterations
    lines = String.split(content, "\n")
    in_enum = false
    enum_depth = 0
    violations = []

    {violations, _, _} =
      Enum.reduce(Enum.with_index(lines, 1), {violations, in_enum, enum_depth}, fn {line, idx},
                                                                                   {acc, in_e,
                                                                                    depth} ->
        trimmed = String.trim(line)

        cond do
          Regex.match?(~r/Enum\.(each|map|reduce|flat_map)\(/, trimmed) ->
            {acc, true, depth + 1}

          in_e and Regex.match?(~r/Repo\.(get|one|all|insert|update|delete)/, trimmed) ->
            v =
              Helpers.violation(
                file,
                "N+1_QUERY",
                "Repo call inside Enum iteration. Use Repo.preload or batch query.",
                :perf,
                idx
              )

            {[v | acc], in_e, depth}

          in_e and String.contains?(trimmed, "end") ->
            new_depth = depth - 1
            {acc, new_depth > 0, new_depth}

          true ->
            {acc, in_e, depth}
        end
      end)

    Enum.reverse(violations)
  end

  defp check_unbounded_query(file, content) do
    if Helpers.has_marker?(content, "# PERF:UNBOUNDED_OK") do
      []
    else
      Helpers.scan_lines(content, ~r/Repo\.all\(/)
      |> Enum.flat_map(fn {line_num, _line} ->
        # Check surrounding lines for limit
        lines = String.split(content, "\n")

        context =
          lines
          |> Enum.slice(max(line_num - 6, 0), 10)
          |> Enum.join("\n")

        if Regex.match?(~r/limit|take|first|last|Scrivener|paginate/, context) do
          []
        else
          [
            Helpers.violation(
              file,
              "UNBOUNDED_QUERY",
              "Repo.all without limit. Add |> limit() or use pagination.",
              :perf,
              line_num
            )
          ]
        end
      end)
    end
  end

  defp check_string_concat_loop(file, content) do
    if Helpers.has_marker?(content, "# PERF:STRING_CONCAT_OK") do
      []
    else
      # Simplified: check for <> inside Enum blocks
      lines = String.split(content, "\n")
      in_enum = false

      {violations, _} =
        Enum.reduce(Enum.with_index(lines, 1), {[], in_enum}, fn {line, idx}, {acc, in_e} ->
          cond do
            Regex.match?(~r/Enum\.(each|map|reduce)/, line) ->
              {acc, true}

            in_e and String.contains?(line, "<>") ->
              v =
                Helpers.violation(
                  file,
                  "STRING_CONCAT_LOOP",
                  "String concat (<>) in loop. Use IO.iodata_to_binary or Enum.join.",
                  :perf,
                  idx
                )

              {[v | acc], in_e}

            in_e and String.contains?(String.trim(line), "end") ->
              {acc, false}

            true ->
              {acc, in_e}
          end
        end)

      Enum.reverse(violations)
    end
  end

  defp check_enum_count_empty(file, content) do
    Helpers.scan_lines(content, ~r/Enum\.count\(.*==\s*0|Enum\.count\(.*>\s*0/)
    |> Enum.map(fn {line_num, _} ->
      Helpers.violation(
        file,
        "ENUM_COUNT_EMPTY",
        "Enum.count for emptiness. Use Enum.empty?/1 or match [].",
        :perf,
        line_num
      )
    end)
  end

  defp check_sync_in_async(file, content) do
    if Helpers.has_marker?(content, "# PERF:SYNC_IN_ASYNC_OK") do
      []
    else
      lines = String.split(content, "\n")
      in_handler = false

      {violations, _} =
        Enum.reduce(Enum.with_index(lines, 1), {[], in_handler}, fn {line, idx}, {acc, in_h} ->
          cond do
            Regex.match?(~r/def handle_(info|cast)/, line) ->
              {acc, true}

            in_h and Regex.match?(~r/GenServer\.call\(/, line) ->
              v =
                Helpers.violation(
                  file,
                  "SYNC_IN_ASYNC",
                  "GenServer.call in handle_info/cast blocks async handler. Use cast or Task.",
                  :perf,
                  idx
                )

              {[v | acc], in_h}

            in_h and Regex.match?(~r/^\s+def\s/, line) ->
              {acc, false}

            true ->
              {acc, in_h}
          end
        end)

      Enum.reverse(violations)
    end
  end
end
