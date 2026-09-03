defmodule Mix.Tasks.Pack.Full do
  @moduledoc """
  Runs `mix pack` with `--profile full` prepended.

  What `full` includes is defined by the script, not by this task; run
  `mix pack --help` for the profile reference.

  Arguments are appended after the prepended profile, so passing your own
  `--profile` overrides it.

      mix pack.full
      mix pack.full --allow-dirty
  """

  use Mix.Task

  @shortdoc "Run scripts/pack-sources.sh with --profile full"

  @doc "Runs `mix pack` with `--profile full` prepended to `args`."
  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    Mix.Tasks.Pack.run(["--profile", "full" | args])
  end
end
