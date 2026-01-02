defmodule Mix.Tasks.Prismatic.Claude.Import do
  @moduledoc """
  Mix task for loading, validating, and translating .claude files to canonical JSON format.

  This task reads .claude YAML/Markdown files from a specified path, validates them,
  and outputs the canonical JSON model to stdout.

  ## Usage

      mix prismatic.claude.import PATH

  ## Arguments

  * `PATH` - The path to .claude files to import and validate

  ## Examples

      mix prismatic.claude.import .claude/
      mix prismatic.claude.import .claude/ > canonical.json
  """

  use Mix.Task
  @shortdoc "Načti + validuj + přelož do kanonického modelu (stdout JSON)"
  alias PrismaticClaude

  @impl true
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Prismatic.Claude.Import.run([1])
    result

    iex> Mix.Tasks.Prismatic.Claude.Import.run([1])
    result

    iex> Mix.Tasks.Prismatic.Claude.Import.run([1])
    result
  """
  def run([path]) do
    Mix.Task.run("app.start")

    case PrismaticClaude.load_and_validate(path) do
      {:ok, items} ->
        canon = PrismaticClaude.to_canonical(items)
        IO.puts(Jason.encode!(canon, pretty: true))

      {:error, errs} ->
        shell = Mix.shell()
        Enum.each(errs, &shell.error/1)
        System.halt(1)
    end
  end

  @impl true
  def run(_), do: Mix.shell().error("Usage: mix prismatic.claude.import PATH")
end
