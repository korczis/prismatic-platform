defmodule Mix.Tasks.Pack.Full do
  @moduledoc """
  Creates a comprehensive source archive with everything.

  Includes git history, all documentation, archives, and full context.
  Ideal for deep code analysis and architectural review.

  ## Usage

      mix pack.full
      mix pack.full --quality --manifest
      mix pack.full --garden --mycelial

  ## What's included

  - All source code
  - Git history (200 commits)
  - Full documentation
  - Archives
  - Garden repositories (with --garden)
  - Mycelial patterns (with --mycelial)
  - Session context
  - Quality metrics (with --quality)

  ## Size warning

  Full archives can exceed 400MB. Consider --split for upload limits.
  """

  use Mix.Task

  @shortdoc "Complete source pack with full context (~400MB)"

  @impl Mix.Task
  def run(args) do
    Mix.Tasks.Pack.run(["--full" | args])
  end
end
