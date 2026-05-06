defmodule PrismaticVisitorIntelligence.BroadwayIngest.StorageBatcher do
  @moduledoc """
  Storage batcher for Broadway Ingest pipeline.

  Stub implementation - full storage batching planned for future release.
  """

  require Logger

  @doc false
  @spec handle_batch(list(), Broadway.BatchInfo.t(), map()) :: list()
  def handle_batch(messages, _batch_info, _config) do
    Logger.debug("StorageBatcher processing #{length(messages)} messages")
    messages
  end
end
