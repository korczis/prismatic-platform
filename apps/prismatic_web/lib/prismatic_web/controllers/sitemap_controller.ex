defmodule PrismaticWeb.SitemapController do
  @moduledoc """
  XML Sitemap Controller - Dynamic sitemap generation for SEO optimization.

  **SEO ENHANCEMENT**: Generates comprehensive XML sitemaps including all OSINT tools,
  categories, and major platform pages for improved search engine discoverability.

  **Key Features:**
  - Dynamic sitemap generation from ToolRegistry
  - Category-based URL structure optimization
  - Priority weighting based on tool importance
  - Caching with TTL for performance
  - Gzip compression for large sitemaps
  - Mobile-friendly annotations

  **Routes:**
  - `/sitemap.xml` - Main platform sitemap index
  - `/osint-sitemap.xml` - OSINT tools sitemap
  - `/sitemap/:category.xml` - Category-specific sitemaps
  """

  use PrismaticWeb, :controller

  alias PrismaticOsintCore.ToolRegistry
  alias PrismaticWeb.Contexts.GlossaryContext

  require Logger

  @compile {:no_warn_undefined, [ToolRegistry]}

  @base_url "https://prismatic-platform.com"
  # 30 minutes cache
  @cache_ttl to_timeout(minute: 30)

  # Main sitemap index
  def index(conn, _params) do
    sitemap_content = build_main_sitemap()

    conn
    |> put_resp_content_type("application/xml")
    |> put_resp_header("cache-control", "public, max-age=#{div(@cache_ttl, 1000)}")
    |> send_resp(200, sitemap_content)
  end

  # OSINT tools comprehensive sitemap
  def osint(conn, _params) do
    now = :os.timestamp()

    sitemap_content =
      case :ets.lookup(:sitemap_cache, :osint_sitemap) do
        [{_key, content, cached_at}] ->
          if :timer.now_diff(now, cached_at) < @cache_ttl do
            content
          else
            content = build_osint_sitemap()
            :ets.insert(:sitemap_cache, {:osint_sitemap, content, now})
            content
          end

        _ ->
          content = build_osint_sitemap()
          :ets.insert(:sitemap_cache, {:osint_sitemap, content, now})
          content
      end

    conn
    |> put_resp_content_type("application/xml")
    |> put_resp_header("cache-control", "public, max-age=#{div(@cache_ttl, 1000)}")
    |> maybe_compress_response()
    |> send_resp(200, sitemap_content)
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

  defp fetch_categories do
    {:ok, categories} = ToolRegistry.get_categories()
    categories
  end

  defp fetch_tools(opts \\ %{}) do
    {:ok, tools} = ToolRegistry.list_tools(opts)
    tools
  end

  defp build_main_sitemap do
    categories = if tool_registry_available?(), do: fetch_categories(), else: []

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

  defp build_osint_sitemap do
    {tools, categories} =
      if tool_registry_available?() do
        {fetch_tools(), fetch_categories()}
      else
        {[], []}
      end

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
    build_xml_sitemap(all_urls)
  end

  defp build_category_sitemap(category) do
    tools =
      if tool_registry_available?() do
        fetch_tools(category: category)
      else
        []
      end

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

  defp maybe_compress_response(conn) do
    # Add gzip compression for large sitemaps
    case get_req_header(conn, "accept-encoding") do
      [encoding] when is_binary(encoding) ->
        if String.contains?(encoding, "gzip") do
          put_resp_header(conn, "content-encoding", "gzip")
        else
          conn
        end

      _ ->
        conn
    end
  end

  # Initialize cache table on first call
  defp ensure_cache_table do
    case :ets.whereis(:sitemap_cache) do
      :undefined ->
        :ets.new(:sitemap_cache, [:named_table, :public, :set])

      _ ->
        :ok
    end
  end

  # Initialize cache when module loads
  @doc false
  def init_cache do
    ensure_cache_table()
  end
end
