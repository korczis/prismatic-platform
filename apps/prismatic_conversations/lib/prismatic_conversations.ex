defmodule PrismaticConversations do
  @moduledoc """
  Provider-agnostic, local-first archive of AI conversations as a citable
  knowledge corpus.

  This module is the umbrella app's public entry point. It intentionally
  exposes nothing yet beyond `Providers.Registry` introspection — the
  ingest/retrieval API (mission §21: `search/1`, `retrieve/1`, `context/1`,
  `provenance/1`) lands in Phase 3, once a provider has actually populated
  data to query. Exposing a wide public API before there's anything to
  call it against would be aspirational, not evidence-backed (mission
  §0.2's "evidence first" applies to the API surface too, not only data).

  See `docs/conversations/RESEARCH.md` for the Phase 0 grounding and
  `docs/conversations/ARCHITECTURE.md` (once written) for the full design.
  """

  alias PrismaticConversations.Providers.Registry

  @doc """
  Lists all registered conversation import providers with their declared
  capabilities.
  """
  @spec list_providers() :: {:ok, [{module(), map()}]}
  def list_providers, do: Registry.list_providers()

  @doc """
  Fetches a single provider's registration by its `provider_id`.
  """
  @spec get_provider(String.t()) :: {:ok, {module(), map()}} | {:error, :not_found}
  def get_provider(provider_id), do: Registry.get_provider(provider_id)
end
