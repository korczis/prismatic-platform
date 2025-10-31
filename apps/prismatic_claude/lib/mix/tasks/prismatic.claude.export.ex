defmodule Mix.Tasks.Prismatic.Claude.Export do
  use Mix.Task
  @shortdoc "Exportuj kanonický JSON ze stdin do .claude YAML ve složce OUT_DIR"
  alias PrismaticClaude.Exporter

  @impl true
  def run([out_dir]) do
    Mix.Task.run("app.start")
    {:ok, bin} = IO.read(:stdio, :all) |> then(&{:ok, &1})
    canon = Jason.decode!(bin, keys: :strings)
    :ok = Exporter.write_all(canon, out_dir)
    Mix.shell().info("Wrote .claude YAML to #{out_dir}")
  end

  def run(_), do: Mix.shell().error("Usage: mix prismatic.claude.export OUT_DIR < canon.json")
end
