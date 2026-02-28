defmodule Mix.Tasks.Quality.GuardFunctions do
  @moduledoc """
  ⚠️  DISABLED - Guard function analysis (BROKEN REGEX - FALSE POSITIVES)

  ## Status: DISABLED

  This check has been DISABLED in quality.gates.ex due to fundamentally broken
  regex-based pattern matching that produces 187 false positives.

  ## Problem

  The current implementation uses simple regex patterns that cannot distinguish between:
  - ❌ Actual guard violations: `def foo(x) when Decimal.positive?(x)`
  - ✅ Valid case clauses: `value when is_binary(value) -> ...`
  - ✅ Valid with clauses: `with x when not is_nil(x) <- ...`

  ## Resolution Required

  To re-enable this check, the implementation must be rewritten using AST analysis:
  1. Parse source code into Abstract Syntax Tree
  2. Traverse AST to find function definitions with guards
  3. Analyze guard expressions for disallowed function calls
  4. Ignore case/with/receive clauses (these are NOT guards)

  ## Original Rationale (VALID but implementation BROKEN)

  Only Elixir Built-in Functions (BIFs) and a few special forms are allowed
  in guard clauses. Custom function calls will cause compilation failures.

  Common violations:
  - `Decimal.positive?(amount)` in guards (compilation failure)
  - Custom module function calls
  - Most Kernel functions that aren't whitelisted

  ## Safe Alternatives (STILL VALID)

  - Move complex logic to function body
  - Use pattern matching instead of guards
  - Extract guard-safe comparisons to separate clauses

  ## Usage (DISABLED - Returns 0 violations)

      mix quality.guard_functions
      mix quality.guard_functions --count-only
      mix quality.guard_functions --fix

  ## Allowed Guard Functions (BIFs)

  - Type checks: is_atom, is_binary, is_integer, is_map, etc.
  - Comparisons: ==, !=, <, >, <=, >=, ===, !==
  - Boolean: and, or, not
  - Arithmetic: +, -, *, /
  - Size: byte_size, tuple_size, map_size, length
  - Element access: elem, hd, tl
  - Other: abs, ceil, floor, round, trunc, div, rem
  """

  use Mix.Task

  @shortdoc "Detect function calls in guards"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    count_only = "--count-only" in args

    unless count_only do
      Mix.shell().info("⚠️  Guard Functions Check: DISABLED (broken regex - false positives)\n")
      Mix.shell().info("This check has been disabled due to fundamentally broken regex patterns")
      Mix.shell().info("that cannot distinguish between actual guard violations and valid")
      Mix.shell().info("case/with clauses. All 187 previous violations were false positives.\n")
      Mix.shell().info("See moduledoc for details on required AST-based implementation.\n")
    end

    # Return 0 violations (disabled state)
    if count_only do
      :ok
    else
      Mix.shell().info("✅ Check disabled - 0 violations (187 false positives eliminated)")
      :ok
    end
  end
end
