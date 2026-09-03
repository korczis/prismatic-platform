defmodule Mix.Tasks.Pack.Fast do
  @moduledoc """
  Runs `mix pack` with `--profile core` prepended.

  `core` is the packer's smallest reviewable profile. Everything else — what
  the profile actually selects, and which further flags are accepted — is
  defined by the script; run `mix pack --help` for the reference.

  Arguments are appended after the prepended profile, so passing your own
  `--profile` overrides it.

      mix pack.fast
      mix pack.fast --dry-run
  """

  use Mix.Task

  @shortdoc "Run scripts/pack-sources.sh with --profile core"

  @doc "Runs `mix pack` with `--profile core` prepended to `args`."
  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    Mix.Tasks.Pack.run(["--profile", "core" | args])
  end
end
