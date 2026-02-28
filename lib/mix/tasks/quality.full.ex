defmodule Mix.Tasks.Quality.Full do
  @moduledoc """
  Complete quality checks (~2 minutes) - comprehensive validation.

  ## Usage

      mix quality.full

  ## Checks Performed

  - Code formatting
  - Compilation (zero warnings)
  - Static hygiene scan
  - Credo strict mode
  - Dialyzer type checking
  - Security scan (Sobelow)
  - Test suite

  ## When to Use

  Use this before:
  - Creating pull requests
  - Major commits
  - Deploying to production

  For faster feedback, use `mix quality.quick`.

  ## Integration

  This wraps the `./scripts/quality.sh full` command.
  """

  use Mix.Task

  @shortdoc "Complete quality checks (~2min)"

  @script_path "scripts/quality.sh"

  @impl Mix.Task
  def run(args) do
    script = Path.join(File.cwd!(), @script_path)

    if File.exists?(script) do
      case System.cmd("bash", [script, "full" | args], into: IO.stream(:stdio, :line)) do
        {_, 0} -> :ok
        {_, code} -> Mix.raise("Quality check failed with code #{code}")
      end
    else
      Mix.shell().error("Script not found: #{@script_path}")
      Mix.shell().info("Falling back to mix quality.gates...")
      Mix.Task.run("quality.gates", args)
    end
  end
end
