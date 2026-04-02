defmodule PrismaticApi.Controllers.BlogController do
  @moduledoc """
  REST API controller for blog articles.

  Provides JSON API endpoints for listing, searching, filtering,
  and retrieving blog articles from the ETS-backed article registry.
  All responses follow the standard API envelope format.
  """

  use Phoenix.Controller, formats: [:json]

  alias PrismaticWeb.Blog.Articles

  @doc """
  Lists all blog articles sorted by published date (newest first).

  ## Query Parameters

    * `category` - Filter by category (optional)
    * `page` - Page number, 0-indexed (default: 0)
    * `per_page` - Articles per page (default: 12, max: 100)

  ## Response

      %{ok: true, data: %{articles: [...], total: 101, page: 0, per_page: 12}}
  """
  @spec list(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def list(conn, params) do
    page = parse_int(params["page"], 0)
    per_page = params["per_page"] |> parse_int(12) |> min(100)

    result =
      case params["category"] do
        nil ->
          Articles.list_paginated(page, per_page)

        category_str ->
          category = safe_to_existing_atom(category_str)

          if category do
            articles = Articles.list_by_category(category)
            paginated = articles |> Enum.drop(page * per_page) |> Enum.take(per_page)

            %{
              articles: paginated,
              total: Enum.count(articles),
              page: page,
              per_page: per_page
            }
          else
            %{articles: [], total: 0, page: page, per_page: per_page}
          end
      end

    json(conn, %{ok: true, data: result})
  end

  @doc """
  Returns a single article by slug.

  ## Path Parameters

    * `slug` - The article URL slug

  ## Response

      %{ok: true, data: %{article: %{...}, related: [...]}}
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"slug" => slug}) do
    case Articles.get_article(slug) do
      {:ok, article} ->
        related = Articles.related_articles(slug, 5)

        json(conn, %{
          ok: true,
          data: %{
            article: serialize_article(article),
            related: Enum.map(related, &serialize_article_summary/1)
          }
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{ok: false, error: "Article not found", slug: slug})
    end
  end

  @doc """
  Searches articles by query string against title, summary, and tags.

  ## Query Parameters

    * `q` - Search query (required)

  ## Response

      %{ok: true, data: %{articles: [...], query: "...", count: 5}}
  """
  @spec search(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def search(conn, %{"q" => query}) when byte_size(query) > 0 do
    results = Articles.search(query)

    json(conn, %{
      ok: true,
      data: %{
        articles: Enum.map(results, &serialize_article_summary/1),
        query: query,
        count: Enum.count(results)
      }
    })
  end

  def search(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{ok: false, error: "Missing required parameter: q"})
  end

  @doc """
  Returns blog metadata: categories, tags, and article count.

  ## Response

      %{ok: true, data: %{total: 101, categories: [...], tags: [...]}}
  """
  @spec meta(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def meta(conn, _params) do
    json(conn, %{
      ok: true,
      data: %{
        total: Articles.count(),
        categories:
          Enum.map(Articles.categories(), fn {cat, count} ->
            %{name: to_string(cat), count: count}
          end),
        tags: Articles.all_tags()
      }
    })
  end

  # -- Serialization --

  defp serialize_article(article) do
    %{
      slug: article.slug,
      title: article.title,
      subtitle: article.subtitle,
      author: article.author,
      published_at: Date.to_iso8601(article.published_at),
      category: to_string(article.category),
      tags: article.tags,
      reading_time_min: article.reading_time_min,
      summary: article.summary,
      content: article.content,
      related_glossary: article.related_glossary,
      related_academy: article.related_academy,
      related_labs: article.related_labs
    }
  end

  defp serialize_article_summary(article) do
    %{
      slug: article.slug,
      title: article.title,
      author: article.author,
      published_at: Date.to_iso8601(article.published_at),
      category: to_string(article.category),
      tags: article.tags,
      reading_time_min: article.reading_time_min,
      summary: article.summary
    }
  end

  # -- Helpers --

  defp parse_int(nil, default), do: default

  defp parse_int(val, default) when is_binary(val) do
    case Integer.parse(val) do
      {int, _} -> max(int, 0)
      :error -> default
    end
  end

  defp parse_int(val, _default) when is_integer(val), do: max(val, 0)
  defp parse_int(_, default), do: default

  defp safe_to_existing_atom(str) when is_binary(str) do
    String.to_existing_atom(str)
  rescue
    e in [ArgumentError] ->
      require Logger
      Logger.debug("Unknown category atom: #{str} - #{Exception.message(e)}")
      nil
  end
end
