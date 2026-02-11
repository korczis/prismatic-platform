defmodule PrismaticWeb.GlossaryController do
  @moduledoc """
  REST API controller for glossary terms.

  This is the existing API that Academy will compose to create learning content.
  NO Learn-specific endpoints - pure glossary operations only.

  ## Architecture Compliance

  - Standard Phoenix controller pattern
  - Pure data operations (no Learn logic)
  - Foundation for Academy content composition
  - OpenAPI 3.0 compatible for Prismatic API integration
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Contexts.GlossaryContext

  action_fallback(PrismaticWeb.FallbackController)

  @doc """
  List all glossary terms with optional filtering.

  ## Parameters

  - `domain` (optional): Filter by domain (e.g., "risk_analysis")
  - `complexity_level` (optional): Filter by complexity ("beginner", "intermediate", "advanced", "expert")
  - `has_academy` (optional): Filter by Academy availability (true/false)
  - `has_labs` (optional): Filter by Labs availability (true/false)
  - `search` (optional): Text search in title, definition, or tags

  ## Examples

      GET /api/glossary
      GET /api/glossary?domain=risk_analysis
      GET /api/glossary?has_academy=true
      GET /api/glossary?search=risk
  """
  def index(conn, params) do
    # Handle search separately for performance
    terms =
      case params["search"] do
        search_text when is_binary(search_text) and search_text != "" ->
          GlossaryContext.search_glossary_terms(search_text)

        _ ->
          filter_opts =
            params
            |> Map.take(["domain", "complexity_level", "has_academy", "has_labs"])
            |> Enum.map(fn {k, v} -> {safe_filter_key(k), parse_filter_value(k, v)} end)
            |> Enum.filter(fn {_k, v} -> v != nil end)

          GlossaryContext.list_glossary_terms(filter_opts)
      end

    render(conn, :index, terms: terms)
  end

  @doc """
  Get a single glossary term by slug.

  ## Parameters

  - `slug`: Unique identifier for the term (e.g., "bifurcation", "risk_scoring")

  ## Examples

      GET /api/glossary/bifurcation
      GET /api/glossary/risk_scoring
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

  @doc """
  Get related terms for a given term.

  ## Examples

      GET /api/glossary/bifurcation/related
  """
  def related(conn, %{"slug" => slug}) do
    related_terms = GlossaryContext.get_related_terms(slug)
    render(conn, :index, terms: related_terms)
  end

  @doc """
  Get terms by domain.

  ## Examples

      GET /api/glossary/domain/risk_analysis
  """
  def by_domain(conn, %{"domain" => domain}) do
    terms = GlossaryContext.get_terms_by_domain(domain)
    render(conn, :index, terms: terms)
  end

  @doc """
  Get terms with Academy content.

  ## Examples

      GET /api/glossary/academy
  """
  def academy_terms(conn, _params) do
    terms = GlossaryContext.get_terms_with_academy()
    render(conn, :index, terms: terms)
  end

  @doc """
  Get terms with Labs integration.

  ## Examples

      GET /api/glossary/labs
  """
  def labs_terms(conn, _params) do
    terms = GlossaryContext.get_terms_with_labs()
    render(conn, :index, terms: terms)
  end

  @valid_filter_keys %{
    "domain" => :domain,
    "complexity_level" => :complexity_level,
    "has_academy" => :has_academy,
    "has_labs" => :has_labs
  }

  defp safe_filter_key(key) when is_binary(key) do
    Map.get(@valid_filter_keys, key, String.to_existing_atom(key))
  rescue
    ArgumentError -> :unknown_filter
  end

  # Parse filter values to proper types
  defp parse_filter_value("has_academy", value), do: parse_boolean(value)
  defp parse_filter_value("has_labs", value), do: parse_boolean(value)
  defp parse_filter_value(_key, value), do: value

  # Parse boolean strings
  defp parse_boolean("true"), do: true
  defp parse_boolean("false"), do: false
  defp parse_boolean(true), do: true
  defp parse_boolean(false), do: false
  defp parse_boolean(_), do: nil
end
