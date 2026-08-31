defmodule PrismaticWeb.Contexts.GlossaryContext do
  @moduledoc """
  Context module for glossary term operations backed by Meilisearch.

  Provides read-only operations for glossary terms indexed from
  the promo site's 600+ markdown files via `Prismatic.Glossary.GlossaryIndexer`.

  All data is served from Meilisearch with full-text search, typo tolerance,
  and faceted filtering. No PostgreSQL dependency.

  ## Domain Coverage

  Glossary covers domains including: decisionbridge, osint, dd, investigation,
  perimeter, intelligence, compliance, gdpr, academy, crawler, storage, mycelium.

  The `gdpr` domain is covered by `glossary/gdpr.md` (the regulation itself) and
  `glossary/gdpr-token-secret.md` (the signing credential behind Article 15/17/20
  data-subject-request tokens, implemented by
  `PrismaticVisitorIntelligence.GDPR.TokenSecret`).

  The `milestones` domain (`Prismatic.Milestones`, the milestone execution
  protocol: executable milestone specs, issue dependency DAGs, GitLab projection
  and autonomy verdicts) is covered by `glossary/milestone.md`.
  """

  alias Prismatic.Glossary.GlossaryIndexer
  alias PrismaticWeb.Bulk.Operations

  require Logger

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

  Returns interconnections based on related terms, shared domains, and cross-references.

  ## Examples

      iex> get_term_interconnections("actor-model")
      [
        %{
          target_id: "genserver",
          relationship_type: "related",
          strength: 0.9,
          direction: "bidirectional"
        }
      ]
  """
  @spec get_term_interconnections(String.t()) :: [map()]
  def get_term_interconnections(slug) do
    case get_term_by_slug(slug) do
      {:ok, term} ->
        interconnections = []

        # 1. Related terms interconnections
        related_interconnections =
          slug
          |> get_related_terms()
          |> Enum.map(fn related_term ->
            %{
              target_id: related_term.id,
              target_title: related_term.title,
              relationship_type: "related",
              strength: 0.8,
              direction: "bidirectional"
            }
          end)

        # 2. Domain-based interconnections (same domain terms)
        domain_interconnections =
          if term.domain do
            term.domain
            |> get_terms_by_domain()
            |> Enum.reject(fn t -> t.id == slug end)
            # Limit to prevent overcrowding
            |> Enum.take(5)
            |> Enum.map(fn domain_term ->
              %{
                target_id: domain_term.id,
                target_title: domain_term.title,
                relationship_type: "domain",
                strength: 0.5,
                direction: "bidirectional"
              }
            end)
          else
            []
          end

        # 3. Academy topic interconnections
        academy_interconnections =
          slug
          |> find_related_academy_topics()
          |> Enum.map(fn topic ->
            %{
              target_id: "academy:#{topic.slug}",
              target_title: "#{topic.title} (Academy)",
              relationship_type: "academy",
              strength: 0.6,
              direction: "unidirectional"
            }
          end)

        # Combine all interconnections and remove duplicates
        (interconnections ++ related_interconnections ++ domain_interconnections ++ academy_interconnections)
        |> Enum.uniq_by(& &1.target_id)
        # Limit total interconnections for performance
        |> Enum.take(20)

      {:error, :not_found} ->
        []
    end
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
  Get hover card data for a glossary term by slug.

  Optimized for hover cards with minimal payload and aggressive caching.
  Returns only fields needed for hover display: title, description, domain, complexity.

  ## Examples

      iex> get_hover_card_data("actor-model")
      {:ok, %{title: "Actor Model", description: "...", domain: "architecture", complexity: "advanced"}}

      iex> get_hover_card_data("nonexistent")
      {:error, :not_found}
  """
  @spec get_hover_card_data(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_hover_card_data(slug) when is_binary(slug) do
    # Use HierarchicalCache for optimal 3-level caching performance
    "glossary_hover"
    |> PrismaticWeb.Cache.HierarchicalCache.get_or_compute(
      slug,
      # 1 hour TTL
      3600,
      fn ->
        case GlossaryIndexer.get_by_slug(slug) do
          {:ok, term} ->
            # Extract minimal hover card data
            result = %{
              title: get_string(term, "title"),
              description: get_string(term, "description"),
              domain: get_string(term, "domain"),
              complexity: get_string(term, "complexity"),
              slug: get_string(term, "id")
            }

            {:ok, result}

          {:error, _} ->
            {:error, :not_found}
        end
      end
    )
    |> case do
      {:ok, data} -> {:ok, data}
      {:error, reason} -> {:error, reason}
      data when is_map(data) -> {:ok, data}
      _ -> {:error, :not_found}
    end
  end

  @doc """
  Bulk get hover card data for multiple terms.

  Efficiently retrieves hover card data for multiple terms at once,
  using the new BulkOperations utility for optimal performance.

  ## Examples

      iex> get_bulk_hover_card_data(["actor-model", "genserver", "otp"])
      [
        {"actor-model", {:ok, %{title: "Actor Model", ...}}},
        {"genserver", {:ok, %{title: "GenServer", ...}}},
        {"otp", {:error, :not_found}}
      ]
  """
  @spec get_bulk_hover_card_data([String.t()]) :: [{String.t(), {:ok, map()} | {:error, :not_found}}]
  def get_bulk_hover_card_data(slugs) when is_list(slugs) do
    # Use the new BulkOperations utility
    slugs
    |> Operations.process_concurrent(
      fn slug -> {slug, get_hover_card_data(slug)} end,
      max_concurrency: 10,
      timeout: 5_000
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:error, _} -> {nil, {:error, :processing_failed}}
    end)
    |> Enum.reject(fn {slug, _} -> is_nil(slug) end)
  end

  @doc """
  Preload hover card data into cache.

  Proactively loads hover card data for commonly accessed terms
  to improve hover response times using the new BulkOperations utility.

  ## Examples

      iex> preload_hover_cards(["actor-model", "genserver"])
      :ok
  """
  @spec preload_hover_cards([String.t()]) :: :ok
  def preload_hover_cards(slugs) when is_list(slugs) do
    Operations.preload_bulk(
      "glossary_hover",
      slugs,
      fn batch_slugs ->
        Enum.map(batch_slugs, &get_hover_card_data/1)
      end,
      cache_ttl: 3600,
      max_concurrency: 20
    )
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
        |> Enum.filter(fn
          {_module, config} when is_map(config) ->
            glossary_terms = Map.get(config[:interconnections] || config["interconnections"] || %{}, :glossary, [])
            term_slug in glossary_terms

          config when is_map(config) ->
            glossary_terms = Map.get(config[:interconnections] || config["interconnections"] || %{}, :glossary, [])
            term_slug in glossary_terms

          _ ->
            false
        end)
        |> Enum.map(fn
          {_module, config} when is_map(config) ->
            %{
              slug: config[:slug] || config["slug"],
              title: config[:title] || config["title"],
              category: config[:category] || config["category"],
              difficulty: config[:difficulty] || config["difficulty"],
              duration: config[:estimated_duration] || config["estimated_duration"],
              description: config[:description] || config["description"]
            }

          config when is_map(config) ->
            %{
              slug: config[:slug] || config["slug"],
              title: config[:title] || config["title"],
              category: config[:category] || config["category"],
              difficulty: config[:difficulty] || config["difficulty"],
              duration: config[:estimated_duration] || config["estimated_duration"],
              description: config[:description] || config["description"]
            }
        end)

      {:error, _} ->
        []
    end
  rescue
    e in [UndefinedFunctionError, ArgumentError, BadMapError, RuntimeError] ->
      Logger.warning("#{__MODULE__}.find_related_academy_topics/1 failed: #{Exception.message(e)}")
      []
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
        count: Enum.count(related_topics),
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

  # Renders markdown content to HTML using the new MarkdownRenderer utility.
  #
  # Uses the shared MarkdownRenderer for consistent performance and styling
  # across all platform markdown rendering.
  @spec render_markdown_content(String.t()) :: Phoenix.HTML.safe()
  defp render_markdown_content(content) when is_binary(content) and content != "" do
    PrismaticWeb.Content.MarkdownRenderer.render(content,
      theme: :dark,
      cache_ttl: 3600,
      anchor_links: true
    )
  end

  defp render_markdown_content(_), do: Phoenix.HTML.raw("")

  defp get_string(map, key) do
    Map.get(map, key) || Map.get(map, String.to_existing_atom(key), "")
  rescue
    e in [ArgumentError] ->
      Logger.warning("#{__MODULE__}.get_string/2 failed: #{Exception.message(e)}")
      Map.get(map, key, "")
  end

  defp get_list(map, key) do
    val = Map.get(map, key) || Map.get(map, String.to_existing_atom(key), [])

    if is_list(val), do: val, else: []
  rescue
    e in [ArgumentError] ->
      Logger.warning("#{__MODULE__}.get_list/2 failed: #{Exception.message(e)}")
      val = Map.get(map, key, [])
      if is_list(val), do: val, else: []
  end

  defp get_value(map, key, default) do
    Map.get(map, key) || Map.get(map, String.to_existing_atom(key), default)
  rescue
    e in [ArgumentError] ->
      Logger.warning("#{__MODULE__}.get_value/3 failed: #{Exception.message(e)}")
      Map.get(map, key, default)
  end
end
