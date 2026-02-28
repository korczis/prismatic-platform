defmodule Credo.Check.Regression.AnsiContamination do
  @moduledoc """
  Detects ANSI escape codes embedded in source files.

  ## Rationale

  ANSI escape codes (color codes, cursor movement, etc.) in source files
  indicate copy-paste contamination from terminal output. These invisible
  characters can cause:
  - Compilation errors with cryptic messages
  - Git state corruption (rebase, merge operations)
  - Regex parsing failures
  - String comparison mismatches

  ## Historical Context

  - 2026-02-22: ANSI escape codes from shell theme corrupted git rebase
    state files (MERGE_MSG, done file, stopped-sha), causing `git rebase
    --continue` to fail silently. Required manual intervention to fix.

  ## Example

      # Bad - invisible ANSI codes embedded in string (shown as \\e[0m)
      message = "\\e[0;32mSuccess\\e[0m"

      # Good - use IO.ANSI for terminal output
      message = IO.ANSI.green() <> "Success" <> IO.ANSI.reset()

  ## Configuration

      {Credo.Check.Regression.AnsiContamination, []}
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.SourceFile

  # ANSI escape sequence pattern: ESC[ followed by parameters and a command letter
  # Matches actual escape byte (0x1B / \\e) followed by [ and optional params
  @ansi_pattern ~r/\x1b\[[0-9;]*[a-zA-Z]/

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> SourceFile.lines()
    |> Enum.reduce([], fn {line_no, line_text}, issues ->
      if has_ansi_codes?(line_text) do
        [
          format_issue(
            issue_meta,
            message:
              "ANSI escape codes detected in source file. This indicates terminal output contamination.",
            trigger: "ANSI escape",
            line_no: line_no
          )
          | issues
        ]
      else
        issues
      end
    end)
  end

  defp has_ansi_codes?(line) when is_binary(line) do
    Regex.match?(@ansi_pattern, line)
  end

  defp has_ansi_codes?(_), do: false
end
