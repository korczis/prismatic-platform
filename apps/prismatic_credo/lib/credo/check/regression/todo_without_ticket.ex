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
      # TODO: Fix this later  # ❌ No ticket reference (example of violation)

      # Good
      # TODO(PLAT-456): Refactor error handling [priority:medium]  # ✅ With ticket

      # Also Good
      # TODO(ARCHER-789): Add validation [priority:high]  # ✅ With ticket and priority
  """

  @explanation [check: @moduledoc]
  @default_params [
    ticket_pattern: ~r/TODO\([A-Z]+-\d+\):/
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
    # Only check actual comment lines, not "TODO" in strings
    # Look for "# TODO" pattern indicating a real TODO comment
    has_comment_todo = Regex.match?(~r/^\s*#.*TODO/, line)
    has_ticket = Regex.match?(ticket_pattern, line)

    has_comment_todo and not has_ticket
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
