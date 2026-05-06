defmodule PrismaticVisitorIntelligence.BroadwayIngest.EventProcessor do
  @moduledoc """
  Event processor for Broadway Ingest pipeline.

  Stub implementation - full 3NL event processing planned for future release.
  """

  @doc "Processes a visitor event through the pipeline (currently stamps `:processed_at`)."
  @spec process(map(), map()) :: {:ok, map()} | {:error, term()}
  def process(event, _config) do
    # Stub: pass through event with minimal enrichment
    enriched = Map.put(event, :processed_at, DateTime.utc_now())
    {:ok, enriched}
  end
end
