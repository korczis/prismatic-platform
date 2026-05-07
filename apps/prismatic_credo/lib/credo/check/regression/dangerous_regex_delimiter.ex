defmodule Credo.Check.Regression.DangerousRegexDelimiter do
  @moduledoc """
  Detects regex sigils using forward slash `/` as delimiter when the pattern
  contains forward slashes, which can cause `Regex.CompileError`.

  Also detects empty regex patterns (`~r//`, `~r{}`, etc.) which are almost
  always a mistake.

  ## Rationale

  Using `~r/pattern_with_/slashes/` leads to ambiguous parsing and
  `Regex.CompileError` at compile time. Use `~r{pattern}` or `~r|pattern|`
  instead when the pattern contains forward slashes.

  Empty regex patterns like `~r//` or `~r{}` are always a code smell -
  they match everything and indicate incomplete implementation.

  ## Historical Context

  - 2026-02-22: Regex.CompileError in releases_live/components.ex:663
    caused by `~r/\\*\\*(.+?)\\*\\*/` delimiter conflict. Fixed by
    switching to `~r{\\*\\*(.+?)\\*\\*}`.

  ## Example

      # Bad - forward slash delimiter with slashes in pattern
      ~r/foo/bar/

      # Bad - empty regex
      ~r//

      # Good - use braces when pattern may conflict
      ~r{foo/bar}

      # Good - meaningful pattern
      ~r{\\*\\*(.+?)\\*\\*}

  ## Configuration

      {Credo.Check.Regression.DangerousRegexDelimiter, []}
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> SourceFile.lines()
    |> Enum.reduce([], fn {line_no, line_text}, issues ->
      issues
      |> check_empty_regex(line_text, line_no, issue_meta)
      |> check_slash_delimiter_conflict(line_text, line_no, issue_meta)
    end)
  end

  # Detect empty regex patterns: ~r//, ~r{}, ~r||, ~r()
  #
  # The previous regex `~r[\/\{|\(][\}|\)\/]` produced false positives because
  # it matched ANY opener char followed by ANY closer char — including
  # `~r{/...}` (open-brace + slash, where the slash is part of the pattern body
  # not the delimiter). The fix requires same opener and closer with NO content
  # between them.
  @empty_regex_patterns ~r{~r(?://|\{\}|\|\||\(\))}
  defp check_empty_regex(issues, line_text, line_no, issue_meta) do
    if Regex.match?(@empty_regex_patterns, line_text) do
      [
        format_issue(
          issue_meta,
          message:
            "Empty regex pattern detected. This matches everything and is likely a mistake.",
          trigger: "~r//",
          line_no: line_no
        )
        | issues
      ]
    else
      issues
    end
  end

  # Detect ~r/ delimiter when line has 3+ forward slashes after ~r (potential conflict)
  defp check_slash_delimiter_conflict(issues, line_text, line_no, issue_meta) do
    # Match ~r/ followed by content containing at least one more unescaped /
    # Pattern: ~r/ ... / ... / (3+ slashes = ambiguous)
    if Regex.match?(~r{~r/[^/]*/[^/]*/}, line_text) do
      [
        format_issue(
          issue_meta,
          message:
            "Regex uses `/` delimiter with slashes in pattern, risking CompileError. Use ~r{} or ~r|| instead.",
          trigger: "~r/",
          line_no: line_no
        )
        | issues
      ]
    else
      issues
    end
  end
end
