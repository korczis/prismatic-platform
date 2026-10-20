defmodule PrismaticWeb.SitemapControllerTest do
  # PrismaticOsintCore.ToolRegistry is not async-safe to whereis/kill across
  # concurrently-running tests, and the OSINT sitemap is cached in the shared
  # PrismaticWeb.SEO.ContentCache, so this suite runs synchronously.
  use PrismaticWeb.ConnCase, async: false

  alias PrismaticOsintCore.ToolRegistry
  alias PrismaticWeb.SEO.ContentCache

  # Mirrors the controller's private cache key for the complete OSINT sitemap.
  @osint_cache_key {:sitemap, :osint}

  # Runs `fun` with `replacement` (or nothing) registered as the ToolRegistry,
  # then restores the real registry if one was running.
  defp with_tool_registry(replacement, fun) do
    original = Process.whereis(ToolRegistry)
    if original, do: Process.unregister(ToolRegistry)
    if replacement, do: Process.register(replacement, ToolRegistry)

    try do
      fun.()
    after
      if replacement do
        if Process.whereis(ToolRegistry) == replacement, do: Process.unregister(ToolRegistry)
        Process.exit(replacement, :kill)
      end

      if original && Process.alive?(original) do
        Process.register(original, ToolRegistry)
      end
    end
  end

  defp without_tool_registry(fun), do: with_tool_registry(nil, fun)

  # A registry that is registered when the controller checks Process.whereis/1
  # but stops while answering, which makes the GenServer.call exit.
  defp registry_that_stops_mid_call do
    spawn(fn ->
      receive do
        {:"$gen_call", _from, _request} -> exit(:registry_stopped)
      end
    end)
  end

  # A registry that answers list_tools/1 and get_categories/0 with `tools`.
  # It applies a `:category` option the way ToolRegistry does (map or keyword
  # opts) and reports every list_tools/1 opts it receives to `observer`.
  defp registry_listing(tools, observer \\ nil) do
    categories = tools |> Enum.map(fn {_module, config} -> config.category end) |> Enum.uniq()
    spawn(fn -> answer_registry_calls(tools, categories, observer) end)
  end

  defp answer_registry_calls(tools, categories, observer) do
    receive do
      {:"$gen_call", from, {:list_tools, opts}} ->
        if observer, do: send(observer, {:list_tools_opts, opts})
        GenServer.reply(from, {:ok, filter_by_category(tools, opts[:category])})

      {:"$gen_call", from, :get_categories} ->
        GenServer.reply(from, {:ok, categories})
    end

    answer_registry_calls(tools, categories, observer)
  end

  defp filter_by_category(tools, nil), do: tools

  defp filter_by_category(tools, category),
    do: Enum.filter(tools, fn {_module, config} -> config.category == category end)

  @sample_tool {__MODULE__, %{category: :czech, slug: "sitemap-test-tool", name: "Sitemap test tool"}}

  # GitLab #2133: every sitemap was sent with `public, max-age=1800`, including a
  # degraded one, so shared caches kept the tool-less sitemap for 30 minutes after the
  # registry came up. Only a complete sitemap may be cached now.
  @cacheable ["public, max-age=1800"]
  @not_cacheable ["no-store"]
  @other_tool {__MODULE__, %{category: :social, slug: "sitemap-other-tool", name: "Sitemap other tool"}}

  describe "GET /sitemap.xml" do
    test "returns XML sitemap", %{conn: conn} do
      conn = get(conn, "/sitemap.xml")
      assert response_content_type(conn, :xml)
      assert conn.status == 200
      assert conn.resp_body =~ "urlset"
    end

    test "degrades to platform-only URLs instead of 500 when ToolRegistry is not running", %{
      conn: conn
    } do
      # prismatic_osint_core is optionally auto-started (see
      # PrismaticOsintCore.Application / START_PRISMATIC_OSINT_CORE) and is
      # dormant by default in dev — regression test for the crash this caused
      # in PrismaticWeb.SitemapController.build_main_sitemap/0 when
      # ToolRegistry.get_categories/0 was called unconditionally.
      without_tool_registry(fn ->
        conn = get(conn, "/sitemap.xml")
        assert response_content_type(conn, :xml)
        assert conn.status == 200
        assert conn.resp_body =~ "urlset"
        # Platform pages still present; OSINT category pages absent since
        # ToolRegistry could not be queried.
        assert conn.resp_body =~ "/osint/tools</loc>"
        refute conn.resp_body =~ "/osint/tools/"
      end)
    end

    # Regression (GitLab #2009): the Process.whereis/1 guard and the
    # GenServer.call are not atomic, and the call's exit used to escape.
    test "degrades instead of 500 when ToolRegistry stops while answering", %{conn: conn} do
      with_tool_registry(registry_that_stops_mid_call(), fn ->
        conn = get(conn, "/sitemap.xml")
        assert conn.status == 200
        assert conn.resp_body =~ "/osint/tools</loc>"
        refute conn.resp_body =~ "/osint/tools/"
      end)
    end

    test "a degraded sitemap is not cacheable, a complete one is", %{conn: conn} do
      without_tool_registry(fn ->
        assert get_resp_header(get(conn, "/sitemap.xml"), "cache-control") == @not_cacheable
      end)

      with_tool_registry(registry_listing([]), fn ->
        assert get_resp_header(get(build_conn(), "/sitemap.xml"), "cache-control") ==
                 @not_cacheable
      end)

      with_tool_registry(registry_listing([@sample_tool]), fn ->
        complete = get(build_conn(), "/sitemap.xml")
        assert complete.resp_body =~ "/osint/tools/czech</loc>"
        assert get_resp_header(complete, "cache-control") == @cacheable
      end)
    end
  end

  # Regression (GitLab #2009): osint/2 read and wrote a :sitemap_cache ETS table
  # that nothing created, so every request raised ArgumentError and answered 500
  # before the ToolRegistry guard in build_osint_sitemap/0 was reached.
  describe "GET /osint-sitemap.xml" do
    setup do
      assert is_pid(Process.whereis(ContentCache)), "PrismaticWeb.SEO.ContentCache must run"
      ContentCache.delete(@osint_cache_key)

      on_exit(fn ->
        if Process.whereis(ContentCache), do: ContentCache.delete(@osint_cache_key)
      end)

      :ok
    end

    test "answers 200 with platform-only URLs when ToolRegistry is not running", %{conn: conn} do
      without_tool_registry(fn ->
        conn = get(conn, "/osint-sitemap.xml")
        assert response_content_type(conn, :xml)
        assert conn.status == 200
        assert conn.resp_body =~ "urlset"
        assert conn.resp_body =~ "/osint/tools</loc>"
        assert conn.resp_body =~ "/osint/toolbox</loc>"
        refute conn.resp_body =~ "/osint/tools/"
      end)
    end

    test "caches only a sitemap built from a running ToolRegistry", %{conn: conn} do
      without_tool_registry(fn ->
        assert get(conn, "/osint-sitemap.xml").status == 200
      end)

      # The degraded sitemap must not hide the full one for the cache TTL.
      assert ContentCache.get(@osint_cache_key) == {:error, :not_found}

      with_tool_registry(registry_listing([@sample_tool]), fn ->
        conn = get(build_conn(), "/osint-sitemap.xml")
        assert conn.status == 200
        assert conn.resp_body =~ "/osint/tools/czech/sitemap-test-tool</loc>"
        assert ContentCache.get(@osint_cache_key) == {:ok, conn.resp_body}

        # ContentCache TTLs are seconds; the controller's is 30 minutes.
        [{_key, _body, expires_at}] = :ets.lookup(:seo_content_cache, @osint_cache_key)
        assert (expires_at - System.system_time(:second)) in 1795..1800
      end)
    end

    # A registry that runs but has not discovered its tools yet (discovery is
    # retried after boot) must not pin a tool-less sitemap for the cache TTL.
    test "does not cache a sitemap from a running ToolRegistry that lists no tools", %{
      conn: conn
    } do
      with_tool_registry(registry_listing([]), fn ->
        conn = get(conn, "/osint-sitemap.xml")
        assert conn.status == 200
        refute conn.resp_body =~ "/osint/tools/"
      end)

      assert ContentCache.get(@osint_cache_key) == {:error, :not_found}
    end

    test "a degraded sitemap is not cacheable by shared caches", %{conn: conn} do
      without_tool_registry(fn ->
        assert get_resp_header(get(conn, "/osint-sitemap.xml"), "cache-control") ==
                 @not_cacheable
      end)

      with_tool_registry(registry_that_stops_mid_call(), fn ->
        assert get_resp_header(get(build_conn(), "/osint-sitemap.xml"), "cache-control") ==
                 @not_cacheable
      end)

      with_tool_registry(registry_listing([]), fn ->
        assert get_resp_header(get(build_conn(), "/osint-sitemap.xml"), "cache-control") ==
                 @not_cacheable
      end)
    end

    test "a complete sitemap is cacheable, built or served from the cache", %{conn: conn} do
      with_tool_registry(registry_listing([@sample_tool]), fn ->
        built = get(conn, "/osint-sitemap.xml")
        assert built.resp_body =~ "/osint/tools/czech/sitemap-test-tool</loc>"
        assert get_resp_header(built, "cache-control") == @cacheable
      end)

      # The registry is gone again; the answer comes from ContentCache and is complete.
      without_tool_registry(fn ->
        cached = get(build_conn(), "/osint-sitemap.xml")
        assert cached.resp_body =~ "/osint/tools/czech/sitemap-test-tool</loc>"
        assert get_resp_header(cached, "cache-control") == @cacheable
      end)
    end

    test "gzips the body when the client accepts gzip", %{conn: conn} do
      without_tool_registry(fn ->
        conn =
          conn
          |> put_req_header("accept-encoding", "deflate, gzip;q=0.8")
          |> get("/osint-sitemap.xml")

        assert conn.status == 200
        assert get_resp_header(conn, "content-encoding") == ["gzip"]
        assert get_resp_header(conn, "vary") == ["accept-encoding"]
        assert :zlib.gunzip(conn.resp_body) =~ "<urlset"
      end)
    end

    test "sends plain XML when the client does not accept gzip", %{conn: conn} do
      without_tool_registry(fn ->
        plain = get(conn, "/osint-sitemap.xml")
        assert get_resp_header(plain, "content-encoding") == []
        assert plain.resp_body =~ "<urlset"

        refused =
          build_conn()
          |> put_req_header("accept-encoding", "gzip;q=0, identity")
          |> get("/osint-sitemap.xml")

        assert get_resp_header(refused, "content-encoding") == []
        assert refused.resp_body =~ "<urlset"
      end)
    end
  end

  describe "GET /sitemap/category/:category" do
    test "answers 200 with the category page when ToolRegistry is not running", %{conn: conn} do
      without_tool_registry(fn ->
        conn = get(conn, "/sitemap/category/czech")
        assert response_content_type(conn, :xml)
        assert conn.status == 200
        assert conn.resp_body =~ "/osint/tools/czech</loc>"
        refute conn.resp_body =~ "/osint/tools/czech/"
      end)
    end

    # The category filter reaches ToolRegistry.list_tools/1, which reads opts
    # through opts_get/3 and so accepts a map as well as a keyword list.
    test "asks the registry for that category's tools only", %{conn: conn} do
      registry = registry_listing([@sample_tool, @other_tool], self())

      with_tool_registry(registry, fn ->
        conn = get(conn, "/sitemap/category/czech")
        assert conn.status == 200
        assert conn.resp_body =~ "/osint/tools/czech/sitemap-test-tool</loc>"
        refute conn.resp_body =~ "sitemap-other-tool"
      end)

      assert_received {:list_tools_opts, %{category: :czech}}
    end

    test "a degraded category sitemap is not cacheable, a complete one is", %{conn: conn} do
      without_tool_registry(fn ->
        assert get_resp_header(get(conn, "/sitemap/category/czech"), "cache-control") ==
                 @not_cacheable
      end)

      # The registry answers, but lists no tool in this category (yet).
      with_tool_registry(registry_listing([@other_tool]), fn ->
        assert get_resp_header(get(build_conn(), "/sitemap/category/czech"), "cache-control") ==
                 @not_cacheable
      end)

      with_tool_registry(registry_listing([@sample_tool]), fn ->
        assert get_resp_header(get(build_conn(), "/sitemap/category/czech"), "cache-control") ==
                 @cacheable
      end)
    end

    test "answers 404 for a category that does not exist", %{conn: conn} do
      conn = get(conn, "/sitemap/category/no_such_category_#{System.unique_integer([:positive])}")
      assert conn.status == 404
    end
  end

  describe "GET /glossary-sitemap.xml" do
    test "returns XML glossary sitemap", %{conn: conn} do
      conn = get(conn, "/glossary-sitemap.xml")
      assert response_content_type(conn, :xml)
      assert conn.status == 200
      assert conn.resp_body =~ "urlset"
      assert conn.resp_body =~ "/glossary"
      assert get_resp_header(conn, "cache-control") == @cacheable
    end
  end
end
