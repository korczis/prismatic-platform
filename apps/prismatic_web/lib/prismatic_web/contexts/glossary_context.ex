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
  Gets a single glossary term by slug (simpler alias for get_glossary_term_by_slug/1).

  ## Examples

      iex> get_term_by_slug("actor-model")
      {:ok, %{id: "actor-model", ...}}

      iex> get_term_by_slug("nonexistent")
      {:error, :not_found}
  """
  @spec get_term_by_slug(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_term_by_slug(slug), do: get_glossary_term_by_slug(slug)

  @doc """
  Get interconnections for a given term.

  Currently returns empty list as interconnections system is not fully implemented.

  ## Examples

      iex> get_term_interconnections("actor-model")
      []
  """
  @spec get_term_interconnections(String.t()) :: [map()]
  def get_term_interconnections(_slug) do
    # TODO: Implement interconnections system
    # This would return a list of interconnected terms with relationship types
    []
  end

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
  Get related terms for a given term slug with options.

  Accepts options as second parameter for consistency with other functions,
  but currently delegates to get_related_terms/1.

  ## Examples

      iex> get_related_terms("actor-model", [])
      [%{id: "genserver", ...}, ...]

      iex> get_related_terms("actor-model", limit: 5)
      [%{id: "genserver", ...}, ...]
  """
  @spec get_related_terms(String.t(), keyword()) :: [map()]
  def get_related_terms(slug, _opts) do
    get_related_terms(slug)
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

  @doc """
  Find Academy topics related to a glossary term.

  Returns topics that mention this term in their interconnections.glossary configuration.

  ## Examples

      iex> find_related_academy_topics("actor-model")
      [%{slug: "osint-signal-synthesis", title: "...", ...}, ...]
  """
  @spec find_related_academy_topics(String.t()) :: [map()]
  def find_related_academy_topics(term_slug) when is_binary(term_slug) do
    case PrismaticAcademy.TopicRegistry.list_topics() do
      {:ok, topics} ->
        topics
        |> Enum.filter(fn topic ->
          glossary_terms = Map.get(topic.interconnections || %{}, :glossary, [])
          term_slug in glossary_terms
        end)
        |> Enum.map(fn topic ->
          %{
            slug: topic.slug,
            title: topic.title,
            category: topic.category,
            difficulty: topic.difficulty,
            duration: topic.estimated_duration,
            description: topic.description
          }
        end)

      {:error, _} ->
        []
    end
  rescue
    _ -> []
  end

  @doc """
  Generate cross-system resource links for a glossary term.

  Returns structured links to related resources across the platform.
  """
  @spec get_cross_system_resources(String.t()) :: map()
  def get_cross_system_resources(term_slug) when is_binary(term_slug) do
    domain = extract_term_domain(term_slug)
    related_topics = find_related_academy_topics(term_slug)

    %{
      api_discovery: %{
        url: "/api/swaggerui#/glossary",
        label: "API Reference",
        description: "Explore glossary API endpoints"
      },
      academy_courses: %{
        url: "/academy?domain=#{domain}",
        label: "Related Courses",
        description: "Learn courses using this term",
        count: length(related_topics),
        topics: related_topics
      },
      labs: %{
        url: "/labs?search=#{term_slug}",
        label: "Labs Exercises",
        description: "Interactive exercises related to this term"
      }
    }
  end

  @doc """
  Preserve filter context when navigating to a term.

  Creates URL parameters to maintain state across navigation.
  """
  @spec build_context_preserving_url(String.t(), map()) :: String.t()
  def build_context_preserving_url(term_slug, context_params) when is_map(context_params) do
    base_path = "/glossary?term_id=#{term_slug}"

    params =
      context_params
      |> Enum.filter(fn {_k, v} -> v != "" and v != nil end)
      |> Enum.map_join(fn {k, v} -> "&#{k}=#{URI.encode_www_form(to_string(v))}" end)

    base_path <> params
  end

  # ---------------------------------------------------------------------------
  # Private: Cross-system helper functions
  # ---------------------------------------------------------------------------

  @spec extract_term_domain(String.t()) :: String.t()
  defp extract_term_domain(term_slug) do
    # Extract domain from term slug based on common patterns
    cond do
      String.contains?(term_slug, ["security", "attack", "defense", "threat"]) -> "security"
      String.contains?(term_slug, ["intelligence", "osint", "investigation"]) -> "osint"
      String.contains?(term_slug, ["neural", "learning", "model"]) -> "ai"
      String.contains?(term_slug, ["network", "infrastructure", "system"]) -> "architecture"
      true -> "general"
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
    content = get_string(term, "content")
    rendered_content = render_markdown_content(content)

    %{
      id: get_string(term, "id"),
      title: get_string(term, "title"),
      description: get_string(term, "description"),
      content: content,
      rendered_content: rendered_content,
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

  # Renders markdown content to HTML using Earmark with high-performance caching.
  #
  # Uses content hash-based caching for expensive operations:
  # - Earmark markdown processing
  # - Anchor ID generation via AnchorHelpers
  # - Prose styling wrapper application
  #
  # Returns cached HTML when content hasn't changed, providing up to 2000%
  # performance improvement for repeated glossary term rendering.
  # Safe for Phoenix.HTML rendering via raw/1.
  @spec render_markdown_content(String.t()) :: Phoenix.HTML.safe()
  defp render_markdown_content(content) when is_binary(content) and content != "" do
    PrismaticWeb.SEO.ContentCache.get_or_compute(
      "markdown_with_anchors",
      content,
      # 1-hour TTL for glossary content
      to_timeout(hour: 1),
      fn ->
        content
        |> Earmark.as_html!(
          math: false,
          pure_html: true,
          breaks: true
        )
        |> PrismaticWeb.SEO.AnchorHelpers.add_heading_ids()
        |> wrap_prose_styling()
      end
    )
  end

  defp render_markdown_content(_), do: ""

  @spec wrap_prose_styling(String.t()) :: Phoenix.HTML.safe()
  defp wrap_prose_styling(html) do
    Phoenix.HTML.raw("""
    <div class="prose prose-invert prose-lg max-w-none prose-headings:text-white prose-headings:font-semibold prose-h2:text-2xl prose-h2:font-bold prose-h2:mt-10 prose-h2:mb-4 prose-h3:text-xl prose-h3:font-semibold prose-h3:mt-8 prose-h3:mb-3 prose-p:text-gray-300 prose-p:leading-relaxed prose-strong:text-white prose-code:text-pink-400 prose-code:bg-white/10 prose-code:px-1.5 prose-code:py-0.5 prose-code:rounded prose-code:text-sm prose-a:text-blue-400 prose-a:no-underline hover:prose-a:underline hover:prose-a:text-blue-300 prose-li:text-gray-300 prose-blockquote:border-blue-500 prose-blockquote:text-gray-400 prose-blockquote:bg-blue-500/5 prose-hr:border-white/10 prose-pre:bg-gray-900 prose-pre:border prose-pre:border-white/10 prose-pre:rounded-lg prose-th:bg-white/5 prose-th:px-4 prose-th:py-2 prose-th:text-left prose-th:text-gray-300 prose-th:border prose-th:border-white/10 prose-td:px-4 prose-td:py-2 prose-td:text-gray-400 prose-td:border prose-td:border-white/5">
      #{html}
    </div>
    """)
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
