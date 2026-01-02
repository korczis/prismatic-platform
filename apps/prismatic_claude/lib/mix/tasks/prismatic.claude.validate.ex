defmodule Mix.Tasks.Prismatic.Claude.Validate do
  @moduledoc """
  Mix task for validating .claude manifests against their schemas.

  This task loads and validates .claude YAML/Markdown files from a specified
  path, checking them against their respective JSON schemas for correctness.

  ## Usage

      mix prismatic.claude.validate PATH

  ## Arguments

  * `PATH` - The path to .claude files to validate

  ## Examples

      mix prismatic.claude.validate .claude/
      mix prismatic.claude.validate .claude/agents/
  """

  use Mix.Task
  @shortdoc "Validuje .claude manifesty proti schema"
  alias PrismaticClaude

  @impl true
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Prismatic.Claude.Validate.run([1])
    result

    iex> Mix.Tasks.Prismatic.Claude.Validate.run([1])
    result

    iex> Mix.Tasks.Prismatic.Claude.Validate.run([1])
    result
  """
  def run([path]) do
    Mix.Task.run("app.start")

    case PrismaticClaude.load_and_validate(path) do
      {:ok, items} ->
        Mix.shell().info("OK: #{length(items)} manifest(s) valid")

      {:error, errs} ->
        shell = Mix.shell()
        Enum.each(errs, &shell.error/1)
        System.halt(1)
    end
  end

  @impl true
  def run(_), do: Mix.shell().error("Usage: mix prismatic.claude.validate PATH")
end
