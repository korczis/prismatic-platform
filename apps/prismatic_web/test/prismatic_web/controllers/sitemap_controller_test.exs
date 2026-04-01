defmodule PrismaticWeb.SitemapControllerTest do
  use PrismaticWeb.ConnCase, async: true

  describe "GET /sitemap.xml" do
    test "returns XML sitemap", %{conn: conn} do
      conn = get(conn, "/sitemap.xml")
      assert response_content_type(conn, :xml)
      assert conn.status == 200
      assert conn.resp_body =~ "urlset"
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
