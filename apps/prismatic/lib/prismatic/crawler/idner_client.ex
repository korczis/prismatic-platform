defmodule Prismatic.Crawler.IdnerClient do
  @moduledoc """
  HTTP client for crawling idner.cz website.

  Extracts articles and places from idner.cz using Req for HTTP and Floki for HTML parsing.
  """

  require Logger

  alias Prismatic.Crawler.Schema.{Article, Place}
  alias Prismatic.Repo

  @base_url "https://www.idner.cz"
  @user_agent "Mozilla/5.0 (compatible; Prismatic/1.0; +https://prismatic.com)"

  @doc """
  Fetch and parse the homepage to get article links.

  Returns {:ok, article_urls} or {:error, reason}
  """
  def fetch_article_links do
    Logger.info("[IdnerClient] Fetching article links from homepage")

    case Req.get(@base_url, headers: [{"user-agent", @user_agent}]) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        urls = extract_article_urls(body)
        Logger.info("[IdnerClient] Found #{length(urls)} article links")
        {:ok, urls}

      {:ok, %Req.Response{status: status}} ->
        Logger.error("[IdnerClient] Unexpected status #{status}")
        {:error, "HTTP #{status}"}

      {:error, reason} ->
        Logger.error("[IdnerClient] HTTP request failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Fetch and parse an article page.

  Returns {:ok, %{article: article_data, places: [place_data]}} or {:error, reason}
  """
  def fetch_article(url) do
    Logger.info("[IdnerClient] Fetching article: #{url}")

    case Req.get(url, headers: [{"user-agent", @user_agent}]) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        article_data = extract_article_data(body, url)
        places_data = extract_places_data(body, url)

        {:ok, %{article: article_data, places: places_data}}

      {:ok, %Req.Response{status: status}} ->
        Logger.error("[IdnerClient] Article fetch failed with status #{status}")
        {:error, "HTTP #{status}"}

      {:error, reason} ->
        Logger.error("[IdnerClient] Article fetch failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Crawl and save multiple articles with rate limiting.

  Returns {:ok, stats} with crawl statistics.
  """
  def crawl_articles(article_urls, delay_ms \\ 2000) do
    stats = %{
      total: length(article_urls),
      success: 0,
      failed: 0,
      skipped: 0
    }

    result =
      Enum.reduce(article_urls, stats, fn url, acc_stats ->
        case fetch_and_save_article(url) do
          {:ok, :saved} ->
            Logger.info("[IdnerClient] ✓ Saved article: #{url}")
            # Rate limiting
            Process.sleep(delay_ms)
            %{acc_stats | success: acc_stats.success + 1}

          {:ok, :skipped} ->
            Logger.info("[IdnerClient] ⊘ Skipped (duplicate): #{url}")
            %{acc_stats | skipped: acc_stats.skipped + 1}

          {:error, reason} ->
            Logger.error("[IdnerClient] ✗ Failed article: #{url} - #{inspect(reason)}")
            %{acc_stats | failed: acc_stats.failed + 1}
        end
      end)

    {:ok, result}
  end

  # Private Functions

  defp fetch_and_save_article(url) do
    case fetch_article(url) do
      {:ok, %{article: article_data, places: places_data}} ->
        save_article_with_places(article_data, places_data)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp save_article_with_places(article_data, places_data) do
    # Check if article already exists (deduplication)
    case Repo.get_by(Article, source_url: article_data.source_url) do
      nil ->
        # Create new article
        changeset = Article.changeset(%Article{}, article_data)

        case Repo.insert(changeset) do
          {:ok, article} ->
            # Save associated places
            Enum.each(places_data, fn place_data ->
              save_place_for_article(article, place_data)
            end)

            {:ok, :saved}

          {:error, changeset} ->
            {:error, changeset}
        end

      _existing ->
        {:ok, :skipped}
    end
  end

  defp save_place_for_article(article, place_data) do
    # Check if place already exists
    case Repo.get_by(Place, source_url: place_data[:source_url]) do
      nil ->
        # Create new place
        changeset = Place.changeset(%Place{}, place_data)

        case Repo.insert(changeset) do
          {:ok, place} ->
            # Associate with article
            article
            |> Repo.preload(:places)
            |> Ecto.Changeset.change()
            |> Ecto.Changeset.put_assoc(:places, [place | article.places])
            |> Repo.update()

          {:error, _changeset} ->
            :error
        end

      existing_place ->
        # Associate existing place with article
        article
        |> Repo.preload(:places)
        |> Ecto.Changeset.change()
        |> Ecto.Changeset.put_assoc(:places, [existing_place | article.places])
        |> Repo.update()
    end
  end

  defp extract_article_urls(html) do
    html
    |> Floki.parse_document!()
    # Adjust selector based on actual site structure
    |> Floki.find("a[href*='/clanek/']")
    |> Enum.map(fn element ->
      case Floki.attribute(element, "href") do
        [href | _] -> make_absolute_url(href)
        [] -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp extract_article_data(html, url) do
    doc = Floki.parse_document!(html)

    %{
      title: extract_title(doc),
      content: extract_content(doc),
      summary: extract_summary(doc),
      author: extract_author(doc),
      published_at: extract_published_date(doc),
      source_url: url,
      image_url: extract_image_url(doc),
      category: extract_category(doc),
      tags: extract_tags(doc),
      metadata: %{
        crawled_at: DateTime.utc_now(),
        source: "idner.cz"
      }
    }
  end

  defp extract_places_data(html, article_url) do
    doc = Floki.parse_document!(html)

    # Extract place mentions from article
    # This is a placeholder - adjust selectors based on actual site structure
    doc
    # Adjust selector
    |> Floki.find(".place, .location, [data-place]")
    |> Enum.map(fn element ->
      %{
        name: Floki.text(element) |> String.trim(),
        source_url: "#{article_url}#place",
        metadata: %{
          extracted_from: article_url,
          crawled_at: DateTime.utc_now()
        }
      }
    end)
    |> Enum.reject(fn place -> place.name == "" end)
  end

  defp extract_title(doc) do
    doc
    |> Floki.find("h1, .article-title, .entry-title")
    |> Floki.text()
    |> String.trim()
    |> case do
      "" -> "Untitled"
      title -> title
    end
  end

  defp extract_content(doc) do
    doc
    |> Floki.find(".article-content, .entry-content, article")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_summary(doc) do
    doc
    |> Floki.find(".excerpt, .summary, meta[name='description']")
    |> case do
      [] -> nil
      elements -> Floki.text(elements) |> String.trim()
    end
  end

  defp extract_author(doc) do
    doc
    |> Floki.find(".author, .by-author, meta[name='author']")
    |> case do
      [] -> nil
      elements -> Floki.text(elements) |> String.trim()
    end
  end

  defp extract_published_date(_doc) do
    # Placeholder - parse date from HTML
    # Would need to find the actual date element and parse it
    DateTime.utc_now()
  end

  defp extract_image_url(doc) do
    doc
    |> Floki.find("meta[property='og:image'], .article-image img")
    |> case do
      [] ->
        nil

      elements ->
        case Floki.attribute(elements, "content") ++ Floki.attribute(elements, "src") do
          [url | _] -> make_absolute_url(url)
          [] -> nil
        end
    end
  end

  defp extract_category(doc) do
    doc
    |> Floki.find(".category, .tag, meta[property='article:section']")
    |> case do
      [] -> nil
      elements -> Floki.text(elements) |> String.trim()
    end
  end

  defp extract_tags(doc) do
    doc
    |> Floki.find(".tag, .tags a")
    |> Enum.map(&Floki.text/1)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp make_absolute_url(url) do
    cond do
      String.starts_with?(url, "http") -> url
      String.starts_with?(url, "//") -> "https:#{url}"
      String.starts_with?(url, "/") -> "#{@base_url}#{url}"
      true -> "#{@base_url}/#{url}"
    end
  end
end
