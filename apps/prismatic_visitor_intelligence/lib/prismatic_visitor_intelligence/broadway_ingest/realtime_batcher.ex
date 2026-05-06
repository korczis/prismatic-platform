defmodule PrismaticVisitorIntelligence.BroadwayIngest.RealtimeBatcher do
  @moduledoc """
  Realtime batcher for Broadway Ingest pipeline.

  Stub implementation - full realtime broadcasting planned for future release.
  """

  require Logger

  @doc false
  @spec handle_batch(list(), Broadway.BatchInfo.t(), map()) :: list()
  def handle_batch(messages, _batch_info, _config) do
    Logger.debug("RealtimeBatcher processing #{length(messages)} messages")
    messages
  end
end
