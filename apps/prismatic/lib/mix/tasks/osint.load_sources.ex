defmodule Mix.Tasks.Osint.LoadSources do
  @moduledoc """
  Mix task to load OSINT sources into Meilisearch.

  ## Usage

      # Load with default settings
      mix osint.load_sources

      # Force reload even if already loaded
      mix osint.load_sources --force

      # Load with custom batch size
      mix osint.load_sources --batch-size 50

  ## Examples

      mix osint.load_sources
      mix osint.load_sources --force --batch-size 100
  """

  use Mix.Task
  require Logger

  @shortdoc "Load 27K+ OSINT sources from filesystem into Meilisearch"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          force: :boolean,
          batch_size: :integer,
          progress: :boolean
        ],
        aliases: [
          f: :force,
          b: :batch_size,
          p: :progress
        ]
      )

    force_reload = Keyword.get(opts, :force, false)
    batch_size = Keyword.get(opts, :batch_size, 100)
    show_progress = Keyword.get(opts, :progress, true)

    Mix.shell().info("""

    🏹 ARCHER SUPREME - OSINT Sources Loading
    ========================================================================
    Force reload: #{force_reload}
    Batch size: #{batch_size}
    Progress: #{show_progress}
    ========================================================================
    """)

    case Prismatic.OSINT.SourcesLoader.load_all_sources(
           force_reload: force_reload,
           batch_size: batch_size,
           progress: show_progress
         ) do
      {:ok, stats} ->
        Mix.shell().info("""

        ✅ OSINT Sources Loaded Successfully!
        ------------------------------------------------------------------------
        Total sources: #{stats.total_sources}
        Indexed: #{stats.indexed}
        Failed: #{stats.failed}
        Duration: #{stats.duration_ms}ms (#{Float.round(stats.duration_ms / 1000, 2)}s)
        Index name: osint_sources
        ------------------------------------------------------------------------

        🎯 "Mission accomplished with textbook tactical brilliance." - ARCHER
        """)

        :ok

      {:error, reason} ->
        Mix.shell().error("""

        ❌ OSINT Sources Loading Failed!
        ------------------------------------------------------------------------
        Error: #{inspect(reason)}
        ------------------------------------------------------------------------
        """)

        exit({:shutdown, 1})
    end
  end
end
