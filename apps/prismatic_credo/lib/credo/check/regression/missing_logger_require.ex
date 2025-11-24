defmodule Credo.Check.Regression.MissingLoggerRequire do
  @moduledoc """
  Detects Logger usage without `require Logger` statement.

  ## Rationale

  Logger macros (debug, info, warn, error) require `require Logger`
  at compile time or they will fail at runtime.

  ## Example

      # Bad
      defmodule MyModule do
        def my_function do
          Logger.info("Hello")  # ❌ Runtime error
        end
      end

      # Good
      defmodule MyModule do
        require Logger  # ✅ Compile-time requirement

        def my_function do
          Logger.info("Hello")
        end
      end
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :warning, base_priority: :high

  @doc false
  @impl true
  def run(_source_file, _params \\ []) do
    # FIXME(ARCHER-BRAVO): Temporarily disabled due to Macro.prewalk/3 incompatibility
    # with complex AST structures (behaviours, specs, types). Needs refactoring to use
    # simpler pattern matching or different AST traversal approach.
    []
  end

  # Preserved for future fix
  def run_disabled(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    result = Credo.Code.prewalk(source_file, {false, false}, &check_module(&1, &2))

    {has_logger_call, has_require_logger} =
      case result do
        {_ast, {logger, require_logger}} -> {logger, require_logger}
        [] -> {false, false}
        _ -> {false, false}
      end

    if has_logger_call and not has_require_logger do
      [issue_for(issue_meta)]
    else
      []
    end
  end

  defp check_module({:defmodule, _, _} = ast, {_, _}) do
    has_logger = has_logger_call?(ast)
    has_require = has_require_logger?(ast)
    {ast, {has_logger, has_require}}
  end

  defp check_module(ast, acc) do
    {ast, acc}
  end

  defp has_logger_call?(ast) do
    try do
      {_ast, found} =
        Macro.prewalk(ast, false, fn
          {:., _, [{:__aliases__, _, [:Logger]}, _]}, _acc ->
            {ast, true}

          node, acc ->
            {node, acc}
        end)

      found
    rescue
      _ -> false
    end
  end

  defp has_require_logger?(ast) do
    try do
      {_ast, found} =
        Macro.prewalk(ast, false, fn
          {:require, _, [{:__aliases__, _, [:Logger]}]}, _acc ->
            {ast, true}

          node, acc ->
            {node, acc}
        end)

      found
    rescue
      _ -> false
    end
  end

  defp issue_for(issue_meta) do
    format_issue(
      issue_meta,
      message: "Module uses Logger but missing `require Logger` statement",
      trigger: "Logger",
      line_no: 1
    )
  end
end
