defmodule PrismaticWeb.GlossaryHoverController do
  @moduledoc """
  REST API controller for glossary hover cards.

  Provides HTTP endpoints for external applications to access
  glossary hover card data, enabling integration with:
  - Static site generators
  - Content management systems
  - Third-party applications
  - Mobile applications

  ## Endpoints

  - `GET /api/v1/glossary/hover/:slug` - Get hover card data for a term
  - `POST /api/v1/glossary/hover/bulk` - Get hover card data for multiple terms

  ## Response Format

  ```json
  {
    "title": "Actor Model",
    "description": "A computational model for concurrent computation",
    "domain": "architecture",
    "complexity": "advanced",
    "slug": "actor-model"
  }
  ```

  ## Caching

  Responses are cached for 1 hour using the same ContentCache system
  as the LiveView component for consistency.

  ## Rate Limiting

  - 1000 requests per hour per IP for individual terms
  - 100 requests per hour per IP for bulk requests
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Contexts.GlossaryContext

  require Logger

  action_fallback PrismaticWeb.FallbackController

  @doc """
  Get hover card data for a single glossary term.

  ## Parameters

  - `slug` - The glossary term slug (e.g., "actor-model")

  ## Query Parameters

  - `format` - Response format: "json" (default), "minimal"

  ## Examples

      GET /api/v1/glossary/hover/actor-model
      GET /api/v1/glossary/hover/actor-model?format=minimal
  """
  def show(conn, %{"slug" => slug} = params) do
    Logger.debug("[GlossaryHoverAPI] Fetching hover card", slug: slug)

    case GlossaryContext.get_hover_card_data(slug) do
      {:ok, card_data} ->
        formatted_data = format_hover_card(card_data, params["format"])

        conn
        # 1 hour cache
        |> put_resp_header("cache-control", "public, max-age=3600")
        |> put_resp_header("x-cache-source", "server")
        |> json(formatted_data)

      {:error, :not_found} ->
        Logger.debug("[GlossaryHoverAPI] Term not found", slug: slug)

        conn
        |> put_status(:not_found)
        |> json(%{
          error: "not_found",
          message: "Glossary term not found",
          slug: slug
        })

      {:error, reason} ->
        Logger.warning("[GlossaryHoverAPI] Error fetching term", slug: slug, error: reason)

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: "fetch_error",
          message: "Unable to fetch glossary term",
          slug: slug
        })
    end
  end

  @doc """
  Get hover card data for multiple glossary terms in a single request.

  ## Request Body

  ```json
  {
    "slugs": ["actor-model", "genserver", "otp"],
    "format": "json"
  }
  ```

  ## Response

  ```json
  {
    "results": [
      {
        "slug": "actor-model",
        "status": "success",
        "data": { "title": "Actor Model", ... }
      },
      {
        "slug": "nonexistent",
        "status": "not_found",
        "error": "Term not found"
      }
    ],
    "summary": {
      "total": 2,
      "success": 1,
      "not_found": 1,
      "errors": 0
    }
  }
  ```
  """
  def bulk(conn, %{"slugs" => slugs} = params) when is_list(slugs) do
    slug_count = Enum.count(slugs)
    Logger.debug("[GlossaryHoverAPI] Bulk fetching hover cards", count: slug_count)

    # Limit bulk requests to prevent abuse
    if slug_count > 50 do
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: "too_many_terms",
        message: "Maximum 50 terms allowed per bulk request",
        limit: 50,
        requested: slug_count
      })
    else
      results = GlossaryContext.get_bulk_hover_card_data(slugs)
      formatted_results = format_bulk_results(results, params["format"])
      summary = calculate_summary(formatted_results)

      conn
      # 30 min cache for bulk
      |> put_resp_header("cache-control", "public, max-age=1800")
      |> put_resp_header("x-cache-source", "server")
      |> json(%{
        results: formatted_results,
        summary: summary
      })
    end
  end

  def bulk(conn, %{"slugs" => _invalid}) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      error: "invalid_slugs",
      message: "slugs must be an array of strings"
    })
  end

  def bulk(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      error: "missing_slugs",
      message: "Request body must include 'slugs' array"
    })
  end

  @doc """
  Health check for hover card API.

  Returns API status and cache statistics.
  """
  def health(conn, _params) do
    cache_stats = PrismaticWeb.SEO.ContentCache.stats()

    indexer_status =
      case Prismatic.Glossary.GlossaryIndexer.health_check() do
        :ok -> "healthy"
        {:error, _} -> "degraded"
      end

    json(conn, %{
      status: "ok",
      timestamp: DateTime.utc_now(),
      cache_stats: %{
        total_entries: cache_stats.total_entries,
        active_entries: cache_stats.active_entries,
        memory_mb: cache_stats.memory_mb
      },
      indexer_status: indexer_status,
      version: "1.0.0"
    })
  end

  # ---------------------------------------------------------------------------
  # Private: Response formatting
  # ---------------------------------------------------------------------------

  @spec format_hover_card(map(), String.t() | nil) :: map()
  defp format_hover_card(card_data, format) do
    base_data = %{
      title: card_data.title,
      description: card_data.description,
      domain: card_data.domain,
      complexity: card_data.complexity,
      slug: card_data.slug
    }

    case format do
      "minimal" ->
        Map.take(base_data, [:title, :description, :slug])

      _ ->
        base_data
    end
  end

  @spec format_bulk_results([{String.t(), {:ok, map()} | {:error, atom()}}], String.t() | nil) :: [map()]
  defp format_bulk_results(results, format) do
    Enum.map(results, fn {slug, result} ->
      case result do
        {:ok, card_data} ->
          %{
            slug: slug,
            status: "success",
            data: format_hover_card(card_data, format)
          }

        {:error, :not_found} ->
          %{
            slug: slug,
            status: "not_found",
            error: "Term not found"
          }

        {:error, reason} ->
          %{
            slug: slug,
            status: "error",
            error: "Unable to fetch term: #{reason}"
          }
      end
    end)
  end

  @spec calculate_summary([map()]) :: map()
  defp calculate_summary(results) do
    counts =
      Enum.reduce(results, %{success: 0, not_found: 0, errors: 0}, fn result, acc ->
        case result.status do
          "success" -> %{acc | success: acc.success + 1}
          "not_found" -> %{acc | not_found: acc.not_found + 1}
          "error" -> %{acc | errors: acc.errors + 1}
        end
      end)

    Map.put(counts, :total, Enum.count(results))
  end
end
