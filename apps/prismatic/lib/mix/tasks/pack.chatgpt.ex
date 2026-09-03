defmodule Mix.Tasks.Pack.Chatgpt do
  @moduledoc """
  Runs `mix pack` with `--profile chatgpt` prepended.

  What `chatgpt` includes is defined by the script, not by this task; run
  `mix pack --help` for the profile reference. Uploading is not part of this
  task — use `scripts/chatgpt-project-sync.sh`.

  Arguments are appended after the prepended profile, so passing your own
  `--profile` overrides it.

      mix pack.chatgpt
      mix pack.chatgpt --dry-run
  """

  use Mix.Task

  @shortdoc "Run scripts/pack-sources.sh with --profile chatgpt"

  @doc "Runs `mix pack` with `--profile chatgpt` prepended to `args`."
  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    Mix.Tasks.Pack.run(["--profile", "chatgpt" | args])
  end
end
