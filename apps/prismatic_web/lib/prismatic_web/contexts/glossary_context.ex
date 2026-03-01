defmodule PrismaticWeb.Contexts.GlossaryContext do
  @moduledoc """
  Context module for glossary term operations backed by Meilisearch.

  Provides read-only operations for glossary terms indexed from
  the promo site's 600+ markdown files via `Prismatic.Glossary.GlossaryIndexer`.

  All data is served from Meilisearch with full-text search, typo tolerance,
  and faceted filtering. No PostgreSQL dependency.
  """

  alias Prismatic.Glossary.GlossaryIndexer

  @doc """
  Returns the list of glossary terms.

  ## Options

  - `:domain` - Filter by domain
  - `:complexity` - Filter by complexity level
  - `:limit` - Maximum results (default: 1000)

  ## Examples

      iex> list_glossary_terms()
      [%{"id" => "actor-model", "title" => "Actor Model", ...}, ...]

      iex> list_glossary_terms(domain: "security")
      [%{"domain" => "security", ...}, ...]
  """
  @spec list_glossary_terms(keyword()) :: [map()]
  def list_glossary_terms(opts \\ []) do
    # GlossaryIndexer.list_all/1 always returns {:ok, terms} (falls back to ETS internally)
    {:ok, terms} = GlossaryIndexer.list_all(opts)
    atomize_terms(terms)
  end

  @doc """
  Gets a single glossary term by ID (slug).

  Raises if the term does not exist.

  ## Examples

      iex> get_glossary_term!("actor-model")
      %{id: "actor-model", title: "Actor Model", ...}
  """
  @spec get_glossary_term!(String.t()) :: map()
  def get_glossary_term!(id) do
    case GlossaryIndexer.get_by_slug(id) do
      {:ok, term} -> atomize_term(term)
      {:error, _} -> raise "Glossary term not found: #{id}"
    end
  end

  @doc """
  Gets a single glossary term by slug.

  ## Examples

      iex> get_glossary_term_by_slug("actor-model")
      {:ok, %{id: "actor-model", ...}}

      iex> get_glossary_term_by_slug("nonexistent")
      {:error, :not_found}
  """
  @spec get_glossary_term_by_slug(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_glossary_term_by_slug(slug) do
    case GlossaryIndexer.get_by_slug(slug) do
      {:ok, term} -> {:ok, atomize_term(term)}
      {:error, :not_found} -> {:error, :not_found}
      {:error, _} -> {:error, :not_found}
    end
  end

  @doc """
  Search glossary terms by text using Meilisearch full-text search.

  Supports typo tolerance, relevance ranking, and highlighting.

  ## Examples

      iex> search_glossary_terms("actor model")
      [%{title: "Actor Model", ...}, ...]
  """
  @spec search_glossary_terms(String.t()) :: [map()]
  def search_glossary_terms(search_text) when is_binary(search_text) and search_text != "" do
    # GlossaryIndexer.search/2 always returns {:ok, results} (falls back to ETS internally)
    {:ok, results} = GlossaryIndexer.search(search_text, limit: 100)
    atomize_terms(results)
  end

  def search_glossary_terms(_), do: []

  @doc """
  Get related terms for a given term slug.

  ## Examples

      iex> get_related_terms("actor-model")
      [%{id: "genserver", ...}, ...]
  """
  @spec get_related_terms(String.t()) :: [map()]
  def get_related_terms(slug) do
    case get_glossary_term_by_slug(slug) do
      {:ok, %{related_terms: related_slugs}} when is_list(related_slugs) ->
        related_slugs
        |> Enum.map(fn related_slug ->
          case GlossaryIndexer.get_by_slug(related_slug) do
            {:ok, term} -> atomize_term(term)
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  end

  @doc """
  Get terms by domain.

  ## Examples

      iex> get_terms_by_domain("security")
      [%{domain: "security", ...}, ...]
  """
  @spec get_terms_by_domain(String.t()) :: [map()]
  def get_terms_by_domain(domain) when is_binary(domain) do
    list_glossary_terms(domain: domain)
  end

  @doc """
  Trigger glossary term indexing from promo site files.

  ## Examples

      iex> seed_glossary_terms()
      :ok
  """
  @spec seed_glossary_terms() :: :ok
  def seed_glossary_terms do
    GlossaryIndexer.load_all_terms(force_reload: true)
    :ok
  end

  @doc """
  Returns the total count of indexed glossary terms.
  """
  @spec term_count() :: non_neg_integer()
  def term_count do
    case GlossaryIndexer.count() do
      {:ok, count} -> count
      _ -> 0
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Atomize keys for LiveView compatibility
  # ---------------------------------------------------------------------------

  @spec atomize_terms([map()]) :: [map()]
  defp atomize_terms(terms) when is_list(terms) do
    Enum.map(terms, &atomize_term/1)
  end

  @spec atomize_term(map()) :: map()
  defp atomize_term(term) when is_map(term) do
    %{
      id: get_string(term, "id"),
      title: get_string(term, "title"),
      description: get_string(term, "description"),
      content: get_string(term, "content"),
      category: get_string(term, "category"),
      domain: get_string(term, "domain"),
      complexity: get_string(term, "complexity"),
      stability: get_string(term, "stability"),
      tags: get_list(term, "tags"),
      related_terms: get_list(term, "related_terms"),
      weight: get_value(term, "weight", 50),
      date_created: get_string(term, "date_created"),
      date_updated: get_string(term, "date_updated"),
      beam_related: get_value(term, "beam_related", false),
      security_relevant: get_value(term, "security_relevant", false),
      content_length: get_value(term, "content_length", 0),
      indexed_at: get_string(term, "indexed_at")
    }
  end

  defp get_string(map, key) do
    Map.get(map, key) || Map.get(map, String.to_existing_atom(key), "")
  rescue
    ArgumentError -> Map.get(map, key, "")
  end

  defp get_list(map, key) do
    val = Map.get(map, key) || Map.get(map, String.to_existing_atom(key), [])

    if is_list(val), do: val, else: []
  rescue
    ArgumentError ->
      val = Map.get(map, key, [])
      if is_list(val), do: val, else: []
  end

  defp get_value(map, key, default) do
    Map.get(map, key) || Map.get(map, String.to_existing_atom(key), default)
  rescue
    ArgumentError -> Map.get(map, key, default)
  end
end
