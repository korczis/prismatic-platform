# TACH:EXEMPT - Enforcement infrastructure
# NMND:EXEMPT - Contains pattern strings for detection
defmodule Mix.Tasks.Check.Doctrines.Nmnd do
  @moduledoc """
  NMND (No Mercy, No Doubts) doctrine enforcement.

  Detects: TODO, FIXME, HACK, XXX patterns in lib/ code,
  placeholder/stub implementations, incomplete implementations.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @forbidden_patterns [
    {~r/\bTODO\b/, "TODO", "TODO marker in production code. Implement or remove."},
    {~r/\bFIXME\b/, "FIXME", "FIXME marker in production code. Fix the issue."},
    {~r/\bHACK\b/, "HACK", "HACK marker in production code. Implement properly."},
    {~r/\bXXX\b/, "XXX", "XXX marker in production code. Resolve the issue."}
  ]

  @stub_patterns [
    {~r/raise\s+"not implemented"/, "NOT_IMPLEMENTED", "Stub implementation. Implement fully."},
    {~r/raise\s+"TODO"/, "RAISE_TODO", "raise TODO in production code. Implement."}
  ]

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, _opts) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :nmnd) or Helpers.comment_only_changes?(file) do
      []
    else
      forbidden = check_forbidden_patterns(file, content)

      stubs =
        Enum.flat_map(@stub_patterns, fn {pattern, check_name, message} ->
          Helpers.scan_lines(content, pattern)
          |> Enum.map(fn {line, _} ->
            Helpers.violation(file, check_name, message, :nmnd, line)
          end)
        end)

      forbidden ++ stubs
    end
  end

  # TODO/FIXME/HACK/XXX detection is run on a "code-only" projection of each
  # line: string literals, regex sigils, HEEX sigils and end-of-line comments
  # are stripped first, so legitimate textual occurrences (postal-code format
  # strings like "XXXXX or XXX XX", regex patterns like ~r/#\s*TODO/, HEEX
  # template text like <span>HACK comments</span>, and string-embedded TODO
  # status labels) are not flagged as production-code markers.
  defp check_forbidden_patterns(file, content) do
    {lines_code_only, _final_state} =
      content
      |> String.split("\n")
      |> Enum.map_reduce(:normal, &strip_with_state/2)

    Enum.flat_map(@forbidden_patterns, fn {pattern, check_name, message} ->
      lines_code_only
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {code, idx} ->
        if Regex.match?(pattern, code) do
          [Helpers.violation(file, check_name, message, :nmnd, idx)]
        else
          []
        end
      end)
    end)
  end

  # Per-line stripping with cross-line state for HEEX/heredoc sigils.
  # State :normal -> :in_heex when ~H""" opens; :in_heex -> :normal when """ closes.
  # Within :in_heex the entire line is treated as template (returns "").
  defp strip_with_state(line, :in_heex) do
    if String.match?(line, ~r/^\s*"""/) do
      {"", :normal}
    else
      {"", :in_heex}
    end
  end

  defp strip_with_state(line, :normal) do
    cond do
      String.match?(line, ~r/~[HS]"""/) and not String.match?(line, ~r/~[HS]""".*"""/) ->
        # Open heredoc on this line, no close on same line: enter heredoc state.
        # Strip from sigil opener onwards on this line.
        stripped = Regex.replace(~r/~[HS]""".*$/, line, "")
        {strip_inline(stripped), :in_heex}

      true ->
        {strip_inline(line), :normal}
    end
  end

  # Strip strings, regex/sigil literals, and end-of-line comments from a single
  # line of Elixir code. The result still preserves identifier names, keywords,
  # and operators so production-code markers remain detectable.
  defp strip_inline(line) do
    line
    # ~r/.../, ~R/.../ regex sigils with /-delimiter (optional flags)
    |> String.replace(~r{~[rR]/(?:[^/\\]|\\.)*/[a-zA-Z]*}, "")
    # ~r"...", ~R"..." regex sigils with "-delimiter
    |> String.replace(~r/~[rR]"(?:[^"\\]|\\.)*"[a-zA-Z]*/, "")
    # ~r{...}, ~R{...} regex sigils with {-delimiter
    |> String.replace(~r/~[rR]\{(?:[^}\\]|\\.)*\}[a-zA-Z]*/, "")
    # Single-line ~H"...", ~S"..." sigils
    |> String.replace(~r/~[HS]"(?:[^"\\]|\\.)*"/, "")
    # Charlist sigils ~c"...", ~c'...'
    |> String.replace(~r/~[cC]['"](?:[^'"\\]|\\.)*['"]/, "")
    # Double-quoted strings (with backslash escapes)
    |> String.replace(~r/"(?:[^"\\]|\\.)*"/, "")
    # Single-quoted charlists (with backslash escapes)
    |> String.replace(~r/'(?:[^'\\]|\\.)*'/, "")
    # End-of-line comments (after string stripping, # is unambiguous)
    |> String.replace(~r/#.*$/, "")
  end
end
