defmodule Mix.Tasks.Pack.Estimate do
  @moduledoc """
  Runs `mix pack` with `--estimate` prepended.

  The size and token estimate is produced by the script from the same file
  selection the packer would use, so the numbers describe the archive that
  would actually be built. Combine with a profile to estimate that profile.

      mix pack.estimate
      mix pack.estimate --profile llm-max
  """

  use Mix.Task

  @shortdoc "Run scripts/pack-sources.sh with --estimate"

  @doc "Runs `mix pack` with `--estimate` prepended to `args`."
  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    Mix.Tasks.Pack.run(["--estimate" | args])
  end
end
