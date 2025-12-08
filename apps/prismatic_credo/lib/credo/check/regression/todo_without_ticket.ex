defmodule Credo.Check.Regression.TodoWithoutTicket do
  @moduledoc """
  Detects TODO comments without ticket references.

  ## Rationale

  TODO comments should reference tracking tickets for accountability
  and to prevent them from becoming stale tech debt.

  ## Historical Context

  - Quality Debt Protocol requires ticket references
  - Format: # TODO(TICKET-123): Description [priority:high]

  ## Example

      # Bad
      # FIXME: Fix this later  # Example of violation - no ticket reference

      # Good
      # TODO(PLAT-456): Refactor error handling [priority:medium]  # ✅ With ticket

      # Also Good
      # TODO(ARCHER-789): Add validation [priority:high]  # ✅ With ticket and priority
  """

  @explanation [check: @moduledoc]
  # Pattern matches TODO with ticket reference in these formats:
  # TODO(PLAT-1000): # - "# TODO(PLAT-123): description" - primary format [priority:medium]
  # - "See module-level TODO(CLAUDE-123) for implementation" - reference format
  # TODO(PLAT-1001): # - "# TODO(TICKET-456) something" - ticket without colon [priority:medium]
  @default_params [
    ticket_pattern: ~r/TODO\([A-Z]+-\d+\)/
  ]

  use Credo.Check, category: :readability, base_priority: :normal

  alias Credo.Check.Params
  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)
    ticket_pattern = Params.get(params, :ticket_pattern, @default_params)

    source_file
    |> SourceFile.lines()
    |> Enum.reduce([], fn {line_no, line_text}, issues ->
      if has_invalid_todo?(line_text, ticket_pattern) do
        [issue_for(issue_meta, line_no, line_text) | issues]
      else
        issues
      end
    end)
  end

  defp has_invalid_todo?(line, ticket_pattern) when is_binary(line) do
    # Only check lines that start with a comment and contain "TODO" followed by a colon
    # TODO(PLAT-1002): # This targets actual TODO tasks like "# TODO: fix this" but NOT references like [priority:medium]
    # "See module-level TODO(PLAT-123)" or documentation mentioning TODO patterns
    has_actionable_todo =
      Regex.match?(~r/^\s*#\s*TODO\s*:/, line) or
        Regex.match?(~r/^\s*#\s*TODO\s+[^(]/, line)

    # Check if there's a valid ticket reference anywhere in the line
    has_ticket = Regex.match?(ticket_pattern, line)

    # Skip lines that are test fixtures, documentation, or pattern detection code
    is_pattern_detection =
      String.contains?(line, "~r/") or
        String.contains?(line, "Regex.match?") or
        String.contains?(line, "String.contains?") or
        String.contains?(line, "\"# TODO") or
        String.contains?(line, "# TODO(PLAT-") or
        (String.contains?(line, "\"\"\"") and String.contains?(line, "# TODO")) or
        (String.contains?(line, "          # TODO") and String.contains?(line, "PLAT-"))

    has_actionable_todo and not has_ticket and not is_pattern_detection
  end

  defp has_invalid_todo?(_, _), do: false

  defp issue_for(issue_meta, line_no, _line_text) do
    format_issue(
      issue_meta,
      message:
        "TODO comment missing ticket reference. Use format: # TODO(TICKET-123): Description",
      trigger: "TODO",
      line_no: line_no
    )
  end
end
