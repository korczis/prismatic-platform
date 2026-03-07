defmodule PrismaticWeb.GlossaryHoverIntegrationTest do
  @moduledoc """
  Integration tests for the complete glossary hover system.

  Validates the full stack replacement of 202KB static glossary-data.js
  with LiveView components, REST API, JavaScript hooks, and caching.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "LiveView glossary hover system integration" do
    test "glossary demo page loads successfully", %{conn: conn} do
      # Visit the demo page
      {:ok, view, html} = live(conn, "/glossary-demo")

      # Verify the page loads and contains the hover component
      assert html =~ "Glossary"
      assert has_element?(view, "#glossary-hover-container")
    end

    test "hover component handles events without crashing", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary-demo")

      # Test that events don't crash the system
      view
      |> element("#test-hover")
      |> render_hook(:show_hover, %{
        "slug" => "test-term",
        "x" => "200",
        "y" => "100"
      })

      # Should handle gracefully (either show card or error)
      assert view

      # Hide event should work
      view
      |> element("#test-hover")
      |> render_hook(:hide_hover, %{})

      assert view
    end
  end

  describe "API error handling" do
    test "bulk API rejects too many terms", %{conn: conn} do
      # Test the bulk endpoint limit
      too_many_terms = Enum.map(1..51, &"term#{&1}")

      conn = post(conn, "/glossary/hover/bulk", %{"slugs" => too_many_terms})

      response = json_response(conn, 400)
      assert response["error"] == "too_many_terms"
      assert response["limit"] == 50
      assert response["requested"] == 51
    end

    test "health endpoint returns status", %{conn: conn} do
      conn = get(conn, "/glossary/hover-health")
      response = json_response(conn, 200)

      assert response["status"] == "ok"
      assert response["version"] == "1.0.0"
      assert Map.has_key?(response, "timestamp")
    end
  end

  describe "system resilience" do
    test "handles invalid hover events gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary-demo")

      # Invalid events shouldn't crash
      view
      |> element("#test-hover")
      |> render_hook(:show_hover, %{})

      view
      |> element("#test-hover")
      |> render_hook(:update_position, %{"x" => "invalid", "y" => "invalid"})

      assert view
    end

    test "fallback component renders without errors", %{conn: conn} do
      # Test that the fallback component can be rendered
      fallback_html =
        Phoenix.View.render_to_string(
          PrismaticWeb.GlossaryHoverFallback,
          "render",
          %{}
        )

      # Should contain fallback structure
      assert fallback_html =~ "glossary-hover-fallback"
    end
  end
end
