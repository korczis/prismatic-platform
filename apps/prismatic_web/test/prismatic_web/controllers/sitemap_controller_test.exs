defmodule PrismaticWeb.SitemapControllerTest do
  # PrismaticOsintCore.ToolRegistry is not async-safe to whereis/kill across
  # concurrently-running tests, so this suite runs synchronously.
  use PrismaticWeb.ConnCase, async: false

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
      registry_pid = Process.whereis(PrismaticOsintCore.ToolRegistry)

      if registry_pid do
        Process.unregister(PrismaticOsintCore.ToolRegistry)
      end

      try do
        conn = get(conn, "/sitemap.xml")
        assert response_content_type(conn, :xml)
        assert conn.status == 200
        assert conn.resp_body =~ "urlset"
        # Platform pages still present; OSINT category pages absent since
        # ToolRegistry could not be queried.
        assert conn.resp_body =~ "/osint/tools</loc>"
        refute conn.resp_body =~ "/osint/tools/"
      after
        if registry_pid do
          Process.register(registry_pid, PrismaticOsintCore.ToolRegistry)
        end
      end
    end
  end

  describe "GET /glossary-sitemap.xml" do
    test "returns XML glossary sitemap", %{conn: conn} do
      conn = get(conn, "/glossary-sitemap.xml")
      assert response_content_type(conn, :xml)
      assert conn.status == 200
      assert conn.resp_body =~ "urlset"
      assert conn.resp_body =~ "/glossary"
    end
  end
end
