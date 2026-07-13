defmodule Mix.Tasks.Prismatic.Docs.Build do
  @moduledoc """
  Build the ExDoc documentation portal (`doc/`) served at `/docs` by
  `PrismaticWeb.Plugs.ExDocStatic`.

  ## Usage

      mix prismatic.docs.build

  This is a thin CLI wrapper around `Prismatic.Docs.PortalBuild.build/0`,
  which does the actual work (generate into a staging directory, validate,
  stamp with build metadata, atomically swap into `doc/`) — see that
  module's `@moduledoc` for the full design rationale.

  ## Exit codes

      0 - build + validation succeeded, `doc/` updated
      1 - ExDoc ran but produced output that failed validation (`doc/` left
          untouched)
      2 - unexpected error (git/ExDoc/filesystem failure)
  """

  @shortdoc "Build the ExDoc documentation portal (doc/) served at /docs"

  use Mix.Task

  alias Prismatic.Docs.PortalBuild

  @impl Mix.Task
  @spec run(list(String.t())) :: no_return()
  def run(_args) do
    IO.puts("📚 Building ExDoc documentation portal...")

    case PortalBuild.build() do
      {:ok, %{dir: dir, version: version, git_sha: git_sha, git_ref: git_ref}} ->
        IO.puts(
          "✅ Documentation portal built at #{dir} " <>
            "(version #{version}, #{git_ref}@#{PortalBuild.short_sha(git_sha)})"
        )

        IO.puts("   #{PortalBuild.browser_url()}")
        System.halt(0)

      {:error, {:validation, missing}} ->
        IO.puts("❌ ExDoc build produced incomplete output, doc/ left untouched:")
        Enum.each(missing, &IO.puts("  - #{&1}"))
        System.halt(1)

      {:error, {:exception, message}} ->
        IO.puts("❌ Unexpected error building documentation portal: #{message}")
        System.halt(2)
    end
  end
end
