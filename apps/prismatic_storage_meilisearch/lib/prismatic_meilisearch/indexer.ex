defmodule PrismaticMeilisearch.Indexer do
  @moduledoc """
  Meilisearch document indexing interface.

  Provides high-level API for indexing documents into Meilisearch for full-text search.
  This module acts as a facade over the PrismaticStorageMeilisearch adapter.

  ## Implementation Status

  **Current**: Stub implementation with feature flag support
  **Future**: Full integration with PrismaticStorageMeilisearch adapter

  ## Usage

      # Index a document
      PrismaticMeilisearch.Indexer.index_document("company_entities", document)

      # Check health
      PrismaticMeilisearch.Indexer.health_check()
  """

  require Logger

  @doc """
  Index a document into Meilisearch.

  Returns `:ok` on success, `{:error, reason}` on failure.

  ## Parameters

    * `index_name` - Name of the Meilisearch index
    * `document` - Map containing document data to index

  ## Examples

      iex> PrismaticMeilisearch.Indexer.index_document("companies", %{id: "123", name: "ACME"})
      :ok
  """
  @spec index_document(String.t(), map()) :: :ok | {:error, term()}
  def index_document(index_name, document) when is_binary(index_name) and is_map(document) do
    if meilisearch_enabled?() do
      # Future: Delegate to PrismaticStorageMeilisearch adapter
      # PrismaticStorageMeilisearch.put(index_name, document.id, document)
      Logger.debug("Meilisearch indexing (stub): #{index_name} - #{inspect(Map.keys(document))}")
      :ok
    else
      Logger.debug("Meilisearch disabled - skipping index for #{index_name}")
      :ok
    end
  rescue
    e ->
      Logger.warning("Meilisearch indexing failed: #{inspect(e)}")
      {:error, e}
  end

  @doc """
  Perform health check on Meilisearch connection.

  Returns `:ok` if Meilisearch is reachable and healthy, `{:error, reason}` otherwise.

  ## Examples

      iex> PrismaticMeilisearch.Indexer.health_check()
      :ok

      iex> PrismaticMeilisearch.Indexer.health_check()
      {:error, :connection_refused}
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    if meilisearch_enabled?() do
      # Future: Actual health check via adapter
      # case PrismaticStorageMeilisearch.health_check() do
      #   {:ok, _} -> :ok
      #   error -> error
      # end
      Logger.debug("Meilisearch health check (stub): OK")
      :ok
    else
      Logger.debug("Meilisearch disabled - health check skipped")
      :ok
    end
  rescue
    e ->
      Logger.warning("Meilisearch health check failed: #{inspect(e)}")
      {:error, e}
  end

  # Private Functions

  @doc false
  defp meilisearch_enabled? do
    Application.get_env(:prismatic_storage_meilisearch, :enabled, false)
  end
end
