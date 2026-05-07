defmodule Mix.Tasks.Observability.Reindex do
  @shortdoc "Reindex observability events into Meilisearch (depends on indexer module)."

  @moduledoc """
  Stub for the Meilisearch reindex pipeline.

  The indexer module `Prismatic.Observability.MeilisearchIndexer`
  is part of a follow-up phase. Until it lands, this task validates
  switch parsing and prints a guard message — and exits non-zero so
  CI never thinks a stub is a successful reindex.

  ## Planned switches

      --chunk-size N    rows per batch (default: 1000)
      --reset           drop and recreate the index (default: false)
      --since ISO8601   only reindex events newer than ts
      --index NAME      index name (default: observability_events)
  """

  use Mix.Task

  @switches [
    chunk_size: :integer,
    reset: :boolean,
    since: :string,
    index: :string
  ]

  @impl Mix.Task
  def run(argv) do
    {opts, _, _} = OptionParser.parse(argv, switches: @switches)
    _ = opts

    Mix.shell().error("""
    [observability.reindex] Meilisearch indexer (Prismatic.Observability.MeilisearchIndexer)
    has not been implemented yet — see Track B in
    docs/architecture/logger-observability-audit.md for the design.

    To reindex from Postgres trigram (the current fallback) just rely on the
    LiveView log explorer at /admin/observability/logs which queries Postgres
    directly.
    """)

    System.halt(1)
  end
end
