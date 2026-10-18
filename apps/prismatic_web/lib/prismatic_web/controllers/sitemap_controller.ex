defmodule PrismaticWeb.SitemapController do
  @moduledoc """
  XML Sitemap Controller - Dynamic sitemap generation for SEO optimization.

  **SEO ENHANCEMENT**: Generates comprehensive XML sitemaps including all OSINT tools,
  categories, and major platform pages for improved search engine discoverability.

  **Key Features:**
  - Dynamic sitemap generation from ToolRegistry
  - Category-based URL structure optimization
  - Priority weighting based on tool importance
  - Caching with TTL for performance (OSINT sitemap, `PrismaticWeb.SEO.ContentCache`)
  - Gzip compression of the OSINT sitemap when the client accepts it
  - Mobile-friendly annotations

  **Routes:**
  - `/sitemap.xml` - Main platform sitemap index
  - `/osint-sitemap.xml` - OSINT tools sitemap
  - `/sitemap/category/:category` - Category-specific sitemaps

  **Dormant ToolRegistry (GitLab #2009):** `prismatic_osint_core` starts its
  children only when auto-start is enabled, so `PrismaticOsintCore.ToolRegistry`
  may not be running. Every sitemap then degrades to its platform-only URLs and
  answers 200. A degraded OSINT sitemap is not cached, so the full one is served
  as soon as the registry runs.
  """

  use PrismaticWeb, :controller

  alias PrismaticOsintCore.ToolRegistry
  alias PrismaticWeb.Contexts.GlossaryContext
  alias PrismaticWeb.SEO.ContentCache

  require Logger

  @compile {:no_warn_undefined, [ToolRegistry]}

  @base_url "https://prismatic-platform.com"
  # 30 minutes cache
  @cache_ttl to_timeout(minute: 30)
  # Key of the complete OSINT sitemap in PrismaticWeb.SEO.ContentCache.
  @osint_cache_key {:sitemap, :osint}

  # Main sitemap index
  def index(conn, _params) do
    sitemap_content = build_main_sitemap()

    conn
    |> put_resp_content_type("application/xml")
    |> put_resp_header("cache-control", "public, max-age=#{div(@cache_ttl, 1000)}")
    |> send_resp(200, sitemap_content)
  end

  # OSINT tools comprehensive sitemap.
  #
  # GitLab #2009: this used to read and write a :sitemap_cache ETS table that
  # nothing created (init_cache/0 had no caller), so every request raised
  # ArgumentError and answered 500 before the registry guard was ever reached.
  # The cache now lives in PrismaticWeb.SEO.ContentCache, a supervised owner.
  def osint(conn, _params) do
    {conn, body} = maybe_compress_response(conn, cached_osint_sitemap())

    conn
    |> put_resp_content_type("application/xml")
    |> put_resp_header("cache-control", "public, max-age=#{div(@cache_ttl, 1000)}")
    |> put_resp_header("vary", "accept-encoding")
    |> send_resp(200, body)
  end

  # Category-specific sitemaps
  def category(conn, %{"category" => category_str}) do
    category = String.to_existing_atom(category_str)
    sitemap_content = build_category_sitemap(category)

    conn
    |> put_resp_content_type("application/xml")
    |> put_resp_header("cache-control", "public, max-age=#{div(@cache_ttl, 1000)}")
    |> send_resp(200, sitemap_content)
  rescue
    ArgumentError ->
      conn
      |> put_status(404)
      |> json(%{error: "Category not found"})
  end

  @doc """
  Glossary terms sitemap for SEO discoverability.
  """
  @spec glossary(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def glossary(conn, _params) do
    terms = GlossaryContext.list_glossary_terms([])

    urls =
      [url_entry("#{@base_url}/glossary", Date.to_string(Date.utc_today()), "weekly", "0.8")] ++
        Enum.map(terms, fn term ->
          lastmod = Map.get(term, :date_updated) || Date.to_string(Date.utc_today())
          url_entry("#{@base_url}/glossary/#{term.id}", "#{lastmod}", "monthly", "0.7")
        end)

    content = build_xml_sitemap(urls)

    conn
    |> put_resp_content_type("application/xml")
    |> put_resp_header("cache-control", "public, max-age=#{div(@cache_ttl, 1000)}")
    |> send_resp(200, content)
  end

  ## Private Functions

  # PrismaticOsintCore is optionally auto-started (see
  # PrismaticOsintCore.Application) and stays dormant unless
  # START_PRISMATIC_OSINT_CORE=true / :prismatic_osint_core, :auto_start.
  # Sitemap generation must degrade to platform-only URLs rather than 500
  # when ToolRegistry isn't running.
  defp tool_registry_available? do
    Process.whereis(ToolRegistry) != nil
  end

  # Serves the cached complete sitemap, or builds one and caches it only when it
  # is complete: a running registry that lists at least one tool. Without a
  # running ContentCache (it is a child of every startup mode, so only a partial
  # boot lacks it) the sitemap is built uncached.
  @spec cached_osint_sitemap() :: String.t()
  defp cached_osint_sitemap do
    cache_running? = Process.whereis(ContentCache) != nil

    case cache_running? && ContentCache.get(@osint_cache_key) do
      {:ok, content} ->
        content

      _miss ->
        {completeness, content} = build_osint_sitemap()

        if cache_running? and completeness == :complete do
          ContentCache.put(@osint_cache_key, content, div(@cache_ttl, 1000))
        end

        content
    end
  end

  # Queries the registry, or returns {:error, reason} when it is not running.
  # Process.whereis/1 and the GenServer.call are not atomic: a registry that
  # stops in between makes the call exit, which is a degradation too, not a 500.
  @spec query_registry((-> {:ok, term()})) :: {:ok, term()} | {:error, term()}
  defp query_registry(fun) do
    if tool_registry_available?() do
      try do
        fun.()
      catch
        # ZERO:CATCH_EXIT_OK - a registry that stops between whereis/1 and the call
        # degrades the sitemap to platform-only URLs instead of answering 500.
        :exit, reason -> {:error, {:tool_registry_exited, reason}}
      end
    else
      {:error, :tool_registry_not_running}
    end
  end

  @spec fetch_categories() :: {:ok, [atom()]} | {:error, term()}
  defp fetch_categories, do: query_registry(&ToolRegistry.get_categories/0)

  @spec fetch_tools(map()) :: {:ok, [{module(), map()}]} | {:error, term()}
  defp fetch_tools(opts \\ %{}), do: query_registry(fn -> ToolRegistry.list_tools(opts) end)

  # Unwraps a registry answer for one sitemap, logging why it is degraded.
  @spec registry_items({:ok, list()} | {:error, term()}, String.t()) ::
          {:complete | :degraded, list()}
  defp registry_items({:ok, items}, _sitemap) when is_list(items), do: {:complete, items}

  defp registry_items({:error, reason}, sitemap) do
    Logger.info("[SitemapController] #{sitemap} sitemap degraded: #{inspect(reason)}")
    {:degraded, []}
  end

  defp build_main_sitemap do
    {_completeness, categories} = registry_items(fetch_categories(), "main")

    urls =
      List.flatten([
        url_entry("#{@base_url}/", "2026-02-23", "daily", "1.0"),
        url_entry("#{@base_url}/osint/tools", "2026-02-23", "daily", "0.9"),
        Enum.map(categories, fn category ->
          url_entry("#{@base_url}/osint/tools/#{category}", "2026-02-23", "weekly", "0.8")
        end)
      ])

    # Main platform pages

    # Category pages
    build_xml_sitemap(urls)
  end

  @spec build_osint_sitemap() :: {:complete | :degraded, String.t()}
  defp build_osint_sitemap do
    {tools_completeness, tools} = registry_items(fetch_tools(), "osint")
    {categories_completeness, categories} = registry_items(fetch_categories(), "osint")

    completeness = osint_completeness(tools_completeness, categories_completeness, tools)

    # Main OSINT pages
    main_urls = [
      url_entry("#{@base_url}/osint/tools", "2026-02-23", "daily", "0.9"),
      # Legacy redirect
      url_entry("#{@base_url}/osint/toolbox", "2026-02-23", "yearly", "0.1")
    ]

    # Category pages
    category_urls =
      Enum.map(categories, fn category ->
        url_entry(
          "#{@base_url}/osint/tools/#{category}",
          "2026-02-23",
          "weekly",
          "0.8"
        )
      end)

    # Individual tool pages
    tool_urls =
      Enum.map(tools, fn {_module, config} ->
        priority = calculate_tool_priority(config)

        url_entry(
          "#{@base_url}/osint/tools/#{config.category}/#{config.slug}",
          "2026-02-23",
          "monthly",
          priority,
          config.name
        )
      end)

    all_urls = main_urls ++ category_urls ++ tool_urls
    {completeness, build_xml_sitemap(all_urls)}
  end

  # A running registry that lists no tools has not discovered them yet
  # (ToolRegistry retries discovery a few seconds after boot), so its sitemap is
  # degraded too: caching it would hide every tool URL for the cache TTL.
  @spec osint_completeness(atom(), atom(), list()) :: :complete | :degraded
  defp osint_completeness(:complete, :complete, [_ | _]), do: :complete

  defp osint_completeness(:complete, :complete, []) do
    Logger.info("[SitemapController] osint sitemap degraded: ToolRegistry lists no tools")
    :degraded
  end

  defp osint_completeness(_tools, _categories, _items), do: :degraded

  defp build_category_sitemap(category) do
    {_completeness, tools} = registry_items(fetch_tools(%{category: category}), "category")

    # Category main page
    category_url = [
      url_entry(
        "#{@base_url}/osint/tools/#{category}",
        "2026-02-23",
        "weekly",
        "0.8"
      )
    ]

    # Tools in category
    tool_urls =
      Enum.map(tools, fn {_module, config} ->
        priority = calculate_tool_priority(config)

        url_entry(
          "#{@base_url}/osint/tools/#{config.category}/#{config.slug}",
          "2026-02-23",
          "monthly",
          priority,
          config.name
        )
      end)

    all_urls = category_url ++ tool_urls
    build_xml_sitemap(all_urls)
  end

  defp calculate_tool_priority(config) do
    base_priority = 0.6

    # Boost priority for popular categories
    category_boost =
      case config.category do
        # Popular in Czech Republic
        :czech -> 0.1
        # Most popular category
        :global -> 0.15
        # Important but niche
        :sanctions -> 0.05
        _ -> 0.0
      end

    # Boost for free tools (more accessible)
    auth_boost = if Map.get(config, :requires_auth, false), do: 0.0, else: 0.05

    # Boost for tools with good descriptions
    description_boost =
      config
      |> Map.get(:description, "")
      |> String.length()
      |> case do
        len when len > 50 -> 0.05
        len when len > 20 -> 0.02
        _ -> 0.0
      end

    total_priority = base_priority + category_boost + auth_boost + description_boost

    # Ensure priority stays within valid range (0.0 - 1.0)
    Float.round(min(total_priority, 1.0), 1)
  end

  defp url_entry(loc, lastmod, changefreq, priority, title \\ nil) do
    %{
      loc: loc,
      lastmod: lastmod,
      changefreq: changefreq,
      priority: to_string(priority),
      title: title
    }
  end

  defp build_xml_sitemap(urls) do
    """
    <?xml version="1.0" encoding="UTF-8"?>
    <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"
            xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
            xsi:schemaLocation="http://www.sitemaps.org/schemas/sitemap/0.9
                                http://www.sitemaps.org/schemas/sitemap/0.9/sitemap.xsd">
    #{Enum.map_join(urls, "", &format_url_entry/1)}
    </urlset>
    """
  end

  defp format_url_entry(%{loc: loc, lastmod: lastmod, changefreq: changefreq, priority: priority} = entry) do
    title_comment = if Map.get(entry, :title), do: "    <!-- #{entry.title} -->\n", else: ""

    """
    #{title_comment}    <url>
        <loc>#{loc}</loc>
        <lastmod>#{lastmod}</lastmod>
        <changefreq>#{changefreq}</changefreq>
        <priority>#{priority}</priority>
    </url>
    """
  end

  # Gzips the body when the client accepts gzip. The header used to be set
  # while the body went out uncompressed (GitLab #2009), which every
  # gzip-accepting client (all crawlers) would read as a corrupt response.
  @spec maybe_compress_response(Plug.Conn.t(), String.t()) :: {Plug.Conn.t(), binary()}
  defp maybe_compress_response(conn, body) do
    if accepts_gzip?(conn) do
      {put_resp_header(conn, "content-encoding", "gzip"), :zlib.gzip(body)}
    else
      {conn, body}
    end
  end

  defp accepts_gzip?(conn) do
    conn
    |> get_req_header("accept-encoding")
    |> Enum.flat_map(&String.split(&1, ","))
    |> Enum.any?(&gzip_coding_accepted?/1)
  end

  # "gzip", "gzip;q=0.8" accept; "gzip;q=0" refuses (RFC 9110 section 12.5.3).
  defp gzip_coding_accepted?(coding) do
    # String.split/2 always returns at least one element.
    [name | params] = coding |> String.split(";") |> Enum.map(&String.trim/1)
    String.downcase(name) == "gzip" and not Enum.any?(params, &zero_q?/1)
  end

  defp zero_q?(param), do: Regex.match?(~r/^q=0(\.0{0,3})?$/i, param)
end
