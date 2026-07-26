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
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
  end

  defp traverse({:try, meta, [try_block]} = ast, issues, issue_meta) do
    rescue_clauses = Keyword.get(try_block, :rescue, [])
    check_rescue_clauses(ast, rescue_clauses, meta, issues, issue_meta)
  end

  # `def`/`defp` with a bare `rescue` (no explicit `try`) desugars to
  # `{:def, meta, [head, [do: body, rescue: clauses]]}` rather than wrapping
  # the body in a `:try` node, so it needs its own match here.
  defp traverse({def_kind, meta, [_head, opts]} = ast, issues, issue_meta)
       when def_kind in [:def, :defp] and is_list(opts) do
    case Keyword.get(opts, :rescue) do
      nil -> {ast, issues}
      rescue_clauses -> check_rescue_clauses(ast, rescue_clauses, meta, issues, issue_meta)
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp check_rescue_clauses(ast, rescue_clauses, meta, issues, issue_meta) do
    if has_silent_rescue?(rescue_clauses) do
      {ast, [issue_for(issue_meta, Keyword.get(meta, :line)) | issues]}
    else
      {ast, issues}
    end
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
        {:., _, [{:__aliases__, _, [:Logger]}, _]} = node, _acc ->
          {node, true}

        {:reraise, _, _} = node, _acc ->
          {node, true}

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
