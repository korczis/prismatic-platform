defmodule Mix.Tasks.Prismatic.Claude.Export do
  @moduledoc """
  Mix task for exporting canonical JSON from stdin to .claude YAML files in OUT_DIR.

  This task reads canonical JSON data from standard input and converts it to
  .claude YAML format files in the specified output directory.

  ## Usage

      mix prismatic.claude.export OUT_DIR < canon.json

  ## Arguments

  * `OUT_DIR` - The output directory where .claude YAML files will be written

  ## Examples

      echo '{"agents": [], "commands": []}' | mix prismatic.claude.export ./output
  """

  use Mix.Task
  @shortdoc "Exportuj kanonický JSON ze stdin do .claude YAML ve složce OUT_DIR"
  alias PrismaticClaude.Exporter

  @impl true
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Prismatic.Claude.Export.run([1])
    result

    iex> Mix.Tasks.Prismatic.Claude.Export.run([1])
    result

    iex> Mix.Tasks.Prismatic.Claude.Export.run([1])
    result
  """
  def run([out_dir]) do
    Mix.Task.run("app.start")
    bin = IO.read(:stdio, :eof)
    canon = Jason.decode!(bin, keys: :strings)
    :ok = Exporter.write_all(canon, out_dir)
    Mix.shell().info("Wrote .claude YAML to #{out_dir}")
  end

  @impl true
  def run(_), do: Mix.shell().error("Usage: mix prismatic.claude.export OUT_DIR < canon.json")
end
