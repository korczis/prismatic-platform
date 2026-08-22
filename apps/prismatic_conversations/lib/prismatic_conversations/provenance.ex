defmodule PrismaticConversations.Provenance do
  @moduledoc """
  Constructs and resolves the provenance chain for any canonical record.

  Every canonical or derived record must be able to answer "where did this
  come from, exactly?" (mission §8): provider -> source -> import run ->
  raw blob -> parser version -> canonical record. `ProvenanceRef` is the
  typed answer; this module builds one from the records that already carry
  the necessary foreign keys (`raw_blob_sha256`, `source_id`, `import_run_id`),
  rather than duplicating those fields into a separate provenance table.

  This module is intentionally read-only / derivational — it does not
  persist anything. Provenance is reconstructed on demand from the
  canonical graph, which is cheaper and can never drift from the records
  it describes.
  """

  alias PrismaticConversations.{Conversation, ImportRun, Message, Source}

  @type t :: %{
          provider: String.t(),
          provider_variant: String.t(),
          source_id: Ecto.UUID.t(),
          import_run_id: Ecto.UUID.t() | nil,
          raw_blob_sha256: String.t() | nil,
          parser_version: String.t() | nil,
          canonical_record_type: String.t(),
          canonical_record_id: Ecto.UUID.t(),
          raw_pointer: String.t() | nil
        }

  @doc """
  Builds a `ProvenanceRef` for a message, given its already-loaded
  conversation and source (callers are expected to `Repo.preload` these —
  this module does not query, keeping it pure and easy to test).
  """
  @spec for_message(Message.t(), Conversation.t(), Source.t(), ImportRun.t() | nil) :: t()
  def for_message(%Message{} = message, %Conversation{} = conversation, %Source{} = source, import_run) do
    %{
      provider: source.provider,
      provider_variant: source.provider_variant,
      source_id: source.id,
      import_run_id: import_run && import_run.id,
      raw_blob_sha256: message.raw_blob_sha256 || conversation.raw_blob_sha256,
      parser_version: import_run && import_run.parser_version,
      canonical_record_type: "message",
      canonical_record_id: message.id,
      raw_pointer: nil
    }
  end

  @doc """
  Builds a `ProvenanceRef` for a conversation.
  """
  @spec for_conversation(Conversation.t(), Source.t(), ImportRun.t() | nil) :: t()
  def for_conversation(%Conversation{} = conversation, %Source{} = source, import_run) do
    %{
      provider: source.provider,
      provider_variant: source.provider_variant,
      source_id: source.id,
      import_run_id: import_run && import_run.id,
      raw_blob_sha256: conversation.raw_blob_sha256,
      parser_version: import_run && import_run.parser_version,
      canonical_record_type: "conversation",
      canonical_record_id: conversation.id,
      raw_pointer: nil
    }
  end

  @doc """
  Renders a canonical citable URI for a provenance-bearing record, per
  mission §9: `prismatic://<type>/<uuid>`. This is the citation surface —
  callers needing the origin-specific detail (provider, timestamps, source
  title) read the rest of the `ProvenanceRef` map, not the URI itself.
  """
  @spec to_uri(t()) :: String.t()
  def to_uri(%{canonical_record_type: type, canonical_record_id: id}) do
    "prismatic://#{type}/#{id}"
  end
end
