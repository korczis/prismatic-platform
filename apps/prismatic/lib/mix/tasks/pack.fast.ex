defmodule Mix.Tasks.Pack.Fast do
  @moduledoc """
  Creates a quick, minimal source archive optimized for rapid iteration.

  Excludes git history and documentation to minimize size.
  Ideal for quick uploads to ChatGPT or Claude.

  ## Usage

      mix pack.fast
      mix pack.fast --manifest
      mix pack.fast --output-dir ./archives

  ## What's included

  - Core source code (apps/*/lib)
  - Essential configs (mix.exs, config/)
  - CLAUDE.md and README.md
  - AIAD agents and commands

  ## What's excluded

  - Git history
  - Full documentation
  - Archives
  - Test files
  """

  use Mix.Task

  @shortdoc "Quick source pack for rapid iteration (~50MB)"

  @impl Mix.Task
  def run(args) do
    Mix.Tasks.Pack.run(["--fast" | args])
  end
end
