defmodule PrismaticWeb.ErrorHTMLTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.ConnTest

  @template_dir Path.expand("../../../lib/prismatic_web/controllers/error_html", __DIR__)

  describe "404.html.heex template" do
    test "renders 404 page with correct content", %{conn: conn} do
      conn = get(conn, "/nonexistent-page")

      response = html_response(conn, 404)
      assert response =~ "Page Not Found"
      assert response =~ "Error 404"
    end

    test "includes quick links in 404 page", %{conn: conn} do
      conn = get(conn, "/test-404-links")

      response = html_response(conn, 404)
      assert response =~ "Quick Links"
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

    test "uses dark theme with bg-gray-950 equivalent", %{conn: conn} do
      conn = get(conn, "/test-404-dark")

      response = html_response(conn, 404)
      assert response =~ "#030712"
    end
  end

  describe "500.html.heex template" do
    test "template file exists and contains expected content" do
      template_path = Path.join(@template_dir, "500.html.heex")
      assert File.exists?(template_path)

      content = File.read!(template_path)
      assert content =~ "Internal Server Error"
      assert content =~ "Error 500"
      assert content =~ "Go to Home"
      assert content =~ "Try Again"
    end

    test "uses dark theme with bg-gray-950 equivalent" do
      template_path = Path.join(@template_dir, "500.html.heex")
      content = File.read!(template_path)
      assert content =~ "#030712"
    end
  end

  describe "error template structure" do
    test "both error templates exist and are not empty" do
      for file <- ["404.html.heex", "500.html.heex"] do
        path = Path.join(@template_dir, file)
        assert File.exists?(path), "Template #{file} should exist"
        content = File.read!(path)
        assert content != "", "Template #{file} should not be empty"
      end
    end

    test "error templates are standalone HTML documents" do
      for file <- ["404.html.heex", "500.html.heex"] do
        path = Path.join(@template_dir, file)
        content = File.read!(path)
        assert content =~ "<!DOCTYPE html>"
        assert content =~ "<html"
        assert content =~ "</html>"
      end
    end
  end
end
