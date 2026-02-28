defmodule Mix.Tasks.Scripts.Run do
  @moduledoc """
  Execute a script by name with arguments.

  ## Usage

      mix scripts.run quality quick
      mix scripts.run deploy staging --dry-run
      mix scripts.run hygiene-check --strict

  ## Description

  This task provides a shorthand for executing scripts from the platform's
  script registry. It's equivalent to `mix scripts run NAME ARGS`.
  """

  use Mix.Task

  @shortdoc "Execute a script by name"

  @impl Mix.Task
  def run([]) do
    Mix.shell().error("Usage: mix scripts.run <script-name> [args...]")
    Mix.shell().info("Run 'mix scripts' to see available scripts")
  end

  def run([name | args]) do
    Mix.Tasks.Scripts.run(["run", name | args])
  end
end
