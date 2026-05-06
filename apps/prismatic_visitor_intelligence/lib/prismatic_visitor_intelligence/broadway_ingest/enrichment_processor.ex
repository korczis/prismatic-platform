defmodule PrismaticVisitorIntelligence.BroadwayIngest.EnrichmentProcessor do
  @moduledoc """
  Enrichment processor for Broadway Ingest pipeline.

  Stub implementation - full 3NL enrichment planned for future release.
  """

  @doc "Enriches a visitor event with derived attributes (currently stamps `:enriched_at`)."
  @spec enrich(map(), map()) :: {:ok, map()} | {:error, term()}
  def enrich(event, _config) do
    # Stub: pass through event with minimal enrichment
    enriched = Map.put(event, :enriched_at, DateTime.utc_now())
    {:ok, enriched}
  end
end
