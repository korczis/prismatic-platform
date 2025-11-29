defmodule Credo.Check.Regression.MissingErrorHandling do
  @moduledoc """
  Detects try/rescue blocks without proper error logging or re-raising.

  ## Rationale

  Silent error swallowing makes debugging nearly impossible.
  Every rescue should log the error or re-raise it.

  ## Example

      # Bad
      try do
        dangerous_operation()
      rescue
        _ -> nil  # ❌ Silent error swallowing
      end

      # Good
      try do
        dangerous_operation()
      rescue
        error ->
          Logger.error("Operation failed: \#{inspect(error)}")  # ✅ Logged
          {:error, :operation_failed}
      end

      # Also Good
      try do
        dangerous_operation()
      rescue
        error in ArgumentError ->
          Logger.error("Invalid argument: \#{inspect(error)}")
          reraise error, __STACKTRACE__  # ✅ Re-raised
      end
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :warning, base_priority: :normal

  @doc false
  @impl true
  def run(_source_file, _params \\ []) do
    # FIXME(ARCHER-BRAVO): Temporarily disabled due to Macro.prewalk/3 infinite loops
    # in has_logging_or_reraise?/1. Needs refactoring to use line-based or different AST approach.
    []
  end

  # Preserved for future fix
  def run_disabled(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
  end

  defp traverse({:try, meta, [try_block]} = ast, issues, issue_meta) do
    rescue_clauses = Keyword.get(try_block, :rescue, [])

    if has_silent_rescue?(rescue_clauses) do
      {ast, [issue_for(issue_meta, Keyword.get(meta, :line)) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp has_silent_rescue?(rescue_clauses) do
    Enum.any?(rescue_clauses, fn
      {:->, _, [[_pattern], body]} ->
        not has_logging_or_reraise?(body)

      _ ->
        false
    end)
  end

  defp has_logging_or_reraise?(body) do
    {_ast, found} =
      Macro.prewalk(body, false, fn
        {:., _, [{:__aliases__, _, [:Logger]}, _]}, _acc ->
          {body, true}

        {:reraise, _, _}, _acc ->
          {body, true}

        node, acc ->
          {node, acc}
      end)

    found
  end

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: "rescue clause should log errors with Logger or reraise them",
      trigger: "rescue",
      line_no: line_no
    )
  end
end
