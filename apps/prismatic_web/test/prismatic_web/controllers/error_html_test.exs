defmodule PrismaticWeb.ErrorHTMLTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.ConnTest

  @template_dir Path.expand("../../../lib/prismatic_web/controllers/error_html", __DIR__)

  describe "400.html.heex template" do
    test "template exists with correct content" do
      path = Path.join(@template_dir, "400.html.heex")
      assert File.exists?(path), "400.html.heex must exist"
      content = File.read!(path)
      assert content =~ "400"
      assert content =~ "Bad Request"
    end

    test "has home and back buttons" do
      content = File.read!(Path.join(@template_dir, "400.html.heex"))
      assert content =~ ~s(href="/")
      assert content =~ "Go to Home"
      assert content =~ "Go Back"
      assert content =~ "history.back()"
    end
  end

  describe "404.html.heex template" do
    test "renders 404 page with correct content", %{conn: conn} do
      conn = get(conn, "/nonexistent-page")
      response = html_response(conn, 404)
      assert response =~ "Page Not Found"
      assert response =~ "Error 404"
    end

    test "includes nav links in 404 page", %{conn: conn} do
      conn = get(conn, "/test-404-links")
      response = html_response(conn, 404)
      assert response =~ "Dashboard"
      assert response =~ "OSINT"
      assert response =~ "Perimeter"
      assert response =~ "MCP"
    end

    test "includes navigation buttons in 404 page", %{conn: conn} do
      conn = get(conn, "/test-404-buttons")
      response = html_response(conn, 404)
      assert response =~ "Go to Home"
      assert response =~ "Go Back"
    end

    test "nav links use /hub/ routing prefix" do
      content = File.read!(Path.join(@template_dir, "404.html.heex"))

      assert content =~ ~s(href="/hub/dashboard"),
             "Dashboard link must use /hub/dashboard"

      assert content =~ ~s(href="/hub/osint"),
             "OSINT link must use /hub/osint"

      assert content =~ ~s(href="/hub/perimeter"),
             "Perimeter link must use /hub/perimeter"

      assert content =~ ~s(href="/hub/mcp"),
             "MCP link must use /hub/mcp"
    end

    test "uses dark theme" do
      content = File.read!(Path.join(@template_dir, "404.html.heex"))
      assert content =~ "#030712"
    end
  end

  describe "500.html.heex template" do
    test "template exists with correct content" do
      content = File.read!(Path.join(@template_dir, "500.html.heex"))
      assert content =~ "Internal Server Error"
      assert content =~ "Error 500"
      assert content =~ "Go to Home"
      assert content =~ "Try Again"
    end

    test "has reload button" do
      content = File.read!(Path.join(@template_dir, "500.html.heex"))
      assert content =~ "location.reload()"
    end

    test "uses dark theme" do
      content = File.read!(Path.join(@template_dir, "500.html.heex"))
      assert content =~ "#030712"
    end
  end

  describe "error template structure" do
    test "all three error templates exist" do
      for file <- ["400.html.heex", "404.html.heex", "500.html.heex"] do
        path = Path.join(@template_dir, file)
        assert File.exists?(path), "Template #{file} must exist"
        content = File.read!(path)
        assert String.length(content) > 100, "#{file} must have content"
      end
    end

    test "all templates are standalone HTML (no app layout)" do
      for file <- ["400.html.heex", "404.html.heex", "500.html.heex"] do
        content = File.read!(Path.join(@template_dir, file))
        assert content =~ "<!DOCTYPE html>", "#{file} must be standalone"
        assert content =~ "<style>", "#{file} needs inline CSS"
        refute content =~ "data-phx-main", "#{file} must not use LiveView"
      end
    end

    test "all templates have home link to /" do
      for file <- ["400.html.heex", "404.html.heex", "500.html.heex"] do
        content = File.read!(Path.join(@template_dir, file))
        assert content =~ ~s(href="/"), "#{file} must link to home"
      end
    end
  end
end
