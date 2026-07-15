defmodule Mix.Tasks.Prismatic.Docs.Clean do
  @moduledoc """
  Remove the built documentation portal output (`doc/`) and any leftover
  staging directories from an interrupted `mix prismatic.docs.build` run
  (`doc.tmp/`, `doc.stale/`).

  ## Usage

      mix prismatic.docs.clean

  ## Exit codes

      0 - cleaned (or nothing to clean)
      2 - unexpected error (filesystem failure)
  """

  @shortdoc "Remove the built documentation portal (doc/) and staging dirs"

  use Mix.Task

  @staging_dir_names ~w(doc doc.tmp doc.stale)

  @impl Mix.Task
  @spec run(list(String.t())) :: no_return()
  def run(_args) do
    root = File.cwd!()
    dirs = Enum.map(@staging_dir_names, &Path.join(root, &1))

    removed =
      Enum.filter(dirs, fn dir ->
        existed? = File.dir?(dir)
        File.rm_rf!(dir)
        existed?
      end)

    if removed == [] do
      IO.puts("✅ Nothing to clean — no documentation portal output present")
    else
      relative = Enum.map_join(removed, ", ", &Path.relative_to(&1, root))
      IO.puts("✅ Removed: #{relative}")
    end

    System.halt(0)
  rescue
    e in File.Error ->
      IO.puts("❌ Unexpected error cleaning documentation portal: #{Exception.message(e)}")
      System.halt(2)
  end
end
