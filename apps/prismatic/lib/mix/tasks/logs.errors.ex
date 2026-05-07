defmodule Mix.Tasks.Logs.Errors do
  @shortdoc "List recent error / warning events from the observability store."
  @moduledoc """
  Convenience wrapper around `mix logs.tail --min-level warning`. See
  `mix help logs.tail` for full flag documentation.
  """

  use Mix.Task

  @impl Mix.Task
  def run(argv) do
    Mix.Tasks.Logs.Tail.run(argv ++ ["--min-level", "warning"])
  end
end
