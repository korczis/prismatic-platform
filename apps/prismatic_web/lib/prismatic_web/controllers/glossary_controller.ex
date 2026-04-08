defmodule PrismaticWeb.GlossaryController do
  @moduledoc """
  REST API controller for glossary terms backed by Meilisearch.

  Provides read-only API endpoints for browsing, searching, and filtering
  glossary terms indexed from the promo site's 600+ markdown files.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias PrismaticWeb.Contexts.GlossaryContext

  action_fallback(PrismaticWeb.FallbackController)

  tags(["Knowledge"])

  operation(:index,
    summary: "List glossary terms",
    description:
      "Returns all glossary terms with optional filtering by domain, complexity, or full-text search via Meilisearch.",
    tags: ["Knowledge"],
    parameters: [
      domain: [
        in: :query,
        type: :string,
        description: "Filter by domain (e.g. security, architecture)",
        required: false
      ],
      complexity: [
        in: :query,
        type: :string,
        description: "Filter by complexity level (beginner, intermediate, advanced, expert)",
        required: false
      ],
      search: [in: :query, type: :string, description: "Full-text search query via Meilisearch", required: false]
    ],
    responses: [
      ok:
        {"List of glossary terms", "application/json",
         %Schema{
           type: :object,
           properties: %{
             terms: %Schema{type: :array, items: %Schema{type: :object}}
           }
         }}
    ]
  )

  @doc """
  List all glossary terms with optional filtering.

  ## Parameters

  - `domain` (optional): Filter by domain
  - `complexity` (optional): Filter by complexity ("beginner", "intermediate", "advanced", "expert")
  - `search` (optional): Full-text search via Meilisearch

  ## Examples

      GET /api/glossary
      GET /api/glossary?domain=security
      GET /api/glossary?complexity=intermediate
      GET /api/glossary?search=actor+model
  """
  def index(conn, params) do
    terms =
      case params["search"] do
        search_text when is_binary(search_text) and search_text != "" ->
          GlossaryContext.search_glossary_terms(search_text)

        _ ->
          filter_opts =
            params
            |> Map.take(["domain", "complexity"])
            |> Enum.map(fn {k, v} -> {safe_filter_key(k), v} end)
            |> Enum.filter(fn {k, _v} -> k != :unknown_filter end)

          GlossaryContext.list_glossary_terms(filter_opts)
      end

    render(conn, :index, terms: terms)
  end

  operation(:show,
    summary: "Get glossary term",
    description: "Returns a single glossary term by its URL slug.",
    tags: ["Knowledge"],
    parameters: [
      slug: [in: :path, type: :string, description: "Term slug (e.g. actor-model, genserver)", required: true]
    ],
    responses: [
      ok:
        {"Glossary term details", "application/json",
         %Schema{type: :object, properties: %{term: %Schema{type: :object}}}},
      not_found:
        {"Term not found", "application/json",
         %Schema{type: :object, properties: %{error: %Schema{type: :string}, slug: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Get a single glossary term by slug.

  ## Examples

      GET /api/glossary/actor-model
      GET /api/glossary/genserver
  """
  def show(conn, %{"slug" => slug}) do
    case GlossaryContext.get_glossary_term_by_slug(slug) do
      {:ok, term} ->
        render(conn, :show, term: term)

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Glossary term not found", slug: slug})
    end
  end

  operation(:related,
    summary: "Get related glossary terms",
    description: "Returns glossary terms related to the given term by slug.",
    tags: ["Knowledge"],
    parameters: [
      slug: [in: :path, type: :string, description: "Term slug to find related terms for", required: true]
    ],
    responses: [
      ok:
        {"Related terms", "application/json",
         %Schema{
           type: :object,
           properties: %{
             terms: %Schema{type: :array, items: %Schema{type: :object}}
           }
         }}
    ]
  )

  @doc """
  Get related terms for a given term.

  ## Examples

      GET /api/glossary/actor-model/related
  """
  def related(conn, %{"slug" => slug}) do
    related_terms = GlossaryContext.get_related_terms(slug)
    render(conn, :index, terms: related_terms)
  end

  operation(:by_domain,
    summary: "Get glossary terms by domain",
    description: "Returns all glossary terms belonging to a specific domain.",
    tags: ["Knowledge"],
    parameters: [
      domain: [in: :path, type: :string, description: "Domain name (e.g. security, architecture, otp)", required: true]
    ],
    responses: [
      ok:
        {"Terms in domain", "application/json",
         %Schema{
           type: :object,
           properties: %{
             terms: %Schema{type: :array, items: %Schema{type: :object}}
           }
         }}
    ]
  )

  @doc """
  Get terms by domain.

  ## Examples

      GET /api/glossary/domain/security
  """
  def by_domain(conn, %{"domain" => domain}) do
    terms = GlossaryContext.get_terms_by_domain(domain)
    render(conn, :index, terms: terms)
  end

  @valid_filter_keys %{
    "domain" => :domain,
    "complexity" => :complexity
  }

  defp safe_filter_key(key) when is_binary(key) do
    Map.get(@valid_filter_keys, key, :unknown_filter)
  end
end
