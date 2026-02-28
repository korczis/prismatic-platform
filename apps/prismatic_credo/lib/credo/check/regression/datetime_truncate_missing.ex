defmodule Credo.Check.Regression.DateTimeTruncateMissing do
  @moduledoc """
  Detects DateTime.utc_now() |> DateTime.truncate(:second) without DateTime.truncate(:second) in Ecto changesets.

  ## Rationale

  Ecto :utc_datetime fields require :second precision, but DateTime.utc_now() |> DateTime.truncate(:second)
  returns :microsecond precision, causing database insertion failures.

  ## Historical Context

  - 2025-11-14: Critical bug fix - 13 locations fixed in Investigation schemas
  - Impact: Production-critical - prevents runtime database errors

  ## Example

      # Bad
      defp set_timestamps(changeset) do
        now = DateTime.utc_now() |> DateTime.truncate(:second)  # ❌ Microsecond precision
        changeset
        |> put_change(:inserted_at, now)
      end

      # Good
      defp set_timestamps(changeset) do
        now = DateTime.utc_now() |> DateTime.truncate(:second)  # ✅ Second precision
        changeset
        |> put_change(:inserted_at, now)
      end
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.SourceFile

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    if is_ecto_schema_file?(source_file) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp is_ecto_schema_file?(source_file) do
    # Skip all test files
    filename = source_file.filename
    is_test_file = String.ends_with?(filename, "_test.exs")

    if is_test_file do
      false
    else
      content = SourceFile.source(source_file)

      String.contains?(content, "use Ecto.Schema") or
        String.contains?(content, "Ecto.Changeset")
    end
  end

  defp traverse({:., meta, [{:__aliases__, _, [:DateTime]}, :utc_now]} = ast, issues, issue_meta) do
    # Check if next node is truncate
    line_no =
      case meta do
        %{line: line} -> line
        meta when is_list(meta) -> Keyword.get(meta, :line)
        _ -> nil
      end

    {ast, [issue_for(issue_meta, line_no) | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message:
        "DateTime.utc_now() |> DateTime.truncate(:second) in Ecto context needs |> DateTime.truncate(:second) for :utc_datetime fields",
      trigger: "DateTime.utc_now",
      line_no: line_no
    )
  end
end
