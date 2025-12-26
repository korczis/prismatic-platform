defmodule Mix.Tasks.Hygiene do
  @moduledoc """
  Static hygiene scanner - Elixir wrapper for hygiene-check.sh.

  ## Usage

      # Standard scan
      mix hygiene

      # Strict mode (fail on any violation)
      mix hygiene --strict

      # Show fix suggestions
      mix hygiene --fix

      # JSON output for CI
      mix hygiene --json

  ## Checks

  ### Critical (always fail):
  - Decimal.* in guard clauses (causes compilation failure)
  - Malformed TODO comments (breaks TODO tracking)

  ### Warning (legacy whitelist):
  - Process.sleep in lib/ (should use send_after)
  - String.to_atom (should use to_existing_atom)
  - Infinity timeout (should use bounded timeout)
  - O(n) empty checks (should use Enum.empty?)

  ## Exit Codes

  - 0: All checks passed (or non-blocking violations in normal mode)
  - 1: Critical violations found (or any violations in strict mode)

  ## Integration

  This task is integrated with:
  - Pre-commit hooks (--strict mode)
  - CI pipeline (--json mode)
  - Quality gates (mix quality.gates)
  """

  use Mix.Task

  @shortdoc "Static hygiene scanner for code quality"

  @script_path "scripts/hygiene-check.sh"

  @impl Mix.Task
  def run(args) do
    script = Path.join(File.cwd!(), @script_path)

    if File.exists?(script) do
      case System.cmd("bash", [script | args], into: IO.stream(:stdio, :line)) do
        {_, 0} -> :ok
        {_, code} -> Mix.raise("Hygiene check failed with code #{code}")
      end
    else
      Mix.shell().error("Script not found: #{@script_path}")
      Mix.shell().info("Run from project root directory")
    end
  end
end

defmodule Mix.Tasks.Hygiene.Strict do
  @moduledoc "Run hygiene scan in strict mode (fail on any violation)"
  use Mix.Task
  @shortdoc "Strict hygiene scan"

  @impl Mix.Task
  def run(args), do: Mix.Tasks.Hygiene.run(["--strict" | args])
end

defmodule Mix.Tasks.Hygiene.Fix do
  @moduledoc "Run hygiene scan with fix suggestions"
  use Mix.Task
  @shortdoc "Hygiene scan with fix suggestions"

  @impl Mix.Task
  def run(args), do: Mix.Tasks.Hygiene.run(["--fix" | args])
end
