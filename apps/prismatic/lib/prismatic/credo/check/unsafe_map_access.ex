defmodule Credo.Check.Regression.UnsafeMapAccess do
  @moduledoc """
  Detects unsafe map access with brackets [] that can raise KeyError.

  ## Rationale

  Using map[key] raises KeyError if key doesn't exist.
  Use Map.get/2 or pattern matching for safer code.

  ## Example

      # Bad
      value = Map.get(user, :email)  # ❌ Raises if :email missing

      # Good
      value = Map.get(user, :email)  # ✅ Returns nil if missing
      value = Map.get(user, :email, "default@example.com")  # ✅ With default

      # Also Good (pattern matching)
      %{email: value} = user  # ✅ Explicit match
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_pattern_match: true
  ]

  use Credo.Check, category: :warning, base_priority: :low

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
  end

  defp traverse({{:., meta, [Access, :get]}, _, [_map, _key]} = ast, issues, issue_meta) do
    line_no = Keyword.get(meta, :line)
    {ast, [issue_for(issue_meta, line_no) | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: "Use Map.get/2 instead of map[key] to avoid KeyError",
      trigger: "Access.get",
      line_no: line_no
    )
  end
end
