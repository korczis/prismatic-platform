defmodule Mix.Tasks.Bench.All do
  @moduledoc """
  Run all benchmarks across the entire Prismatic platform.

  This is an alias for `mix bench` with no filters.

  ## Usage

      mix bench.all
      mix bench.all --html
      mix bench.all --quick
  """

  use Mix.Task

  @shortdoc "Run all platform benchmarks"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("bench", args)
  end
end
