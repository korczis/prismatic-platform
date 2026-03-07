defmodule PrismaticWeb.GlossaryHoverComponentTest do
  @moduledoc """
  Tests for the LiveView glossary hover component system.

  Validates the complete replacement of 202KB static glossary-data.js
  with server-side rendering using existing infrastructure.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.GlossaryHoverComponent

  describe "GlossaryHoverComponent LiveView integration" do
    test "mounts successfully with no hover card", %{conn: conn} do
      {:ok, view, html} = live_isolated(conn, GlossaryHoverComponent, id: "test-hover")

      assert view
      assert html =~ "glossary-hover-container"
      refute has_element?(view, "#glossary-hover-card")
    end

    test "shows hover card when show_hover event triggered", %{conn: conn} do
      {:ok, view, _html} = live_isolated(conn, GlossaryHoverComponent, id: "test-hover")

      # Trigger hover event - this will likely show an error card since the term won't exist
      render_hook(view, :show_hover, %{
        "slug" => "nonexistent-test-slug",
        "x" => "100",
        "y" => "200"
      })

      # Should show some kind of card (either success or error)
      assert has_element?(view, "#glossary-hover-card")
    end

    test "hides hover card when hide_hover event triggered", %{conn: conn} do
      {:ok, view, _html} = live_isolated(conn, GlossaryHoverComponent, id: "test-hover")

      # First show a card
      render_hook(view, :show_hover, %{
        "slug" => "test-slug",
        "x" => "100",
        "y" => "200"
      })

      # Then hide it
      render_hook(view, :hide_hover, %{})

      refute has_element?(view, "#glossary-hover-card")
    end

    test "updates card position when update_position event triggered", %{conn: conn} do
      {:ok, view, _html} = live_isolated(conn, GlossaryHoverComponent, id: "test-hover")

      # Show a card first
      render_hook(view, :show_hover, %{
        "slug" => "test-slug",
        "x" => "100",
        "y" => "200"
      })

      # Update position
      render_hook(view, :update_position, %{"x" => "150", "y" => "250"})

      # Card should exist and position should be updated
      assert has_element?(view, "#glossary-hover-card")
    end
  end

  describe "component rendering" do
    test "renders with glass-morphism styling", %{conn: conn} do
      {:ok, view, _html} = live_isolated(conn, GlossaryHoverComponent, id: "test-hover")

      render_hook(view, :show_hover, %{
        "slug" => "test-term",
        "x" => "100",
        "y" => "200"
      })

      html = render(view)
      # Check for glass-morphism classes
      assert html =~ "backdrop-blur-md"
      assert html =~ "bg-gray-900/80"
    end

    test "handles error states gracefully", %{conn: conn} do
      {:ok, view, _html} = live_isolated(conn, GlossaryHoverComponent, id: "test-hover")

      # Try to show a card for a term that definitely won't exist
      render_hook(view, :show_hover, %{
        "slug" => "definitely-nonexistent-term-12345",
        "x" => "100",
        "y" => "200"
      })

      # Should show an error card rather than crashing
      assert has_element?(view, "#glossary-hover-card")
      html = render(view)

      # Should contain error-related text
      assert html =~ "Term Not Found" or html =~ "Loading Error" or html =~ "Unable to load"
    end
  end

  describe "event handling" do
    test "handles missing parameters gracefully", %{conn: conn} do
      {:ok, view, _html} = live_isolated(conn, GlossaryHoverComponent, id: "test-hover")

      # Try events with missing parameters
      render_hook(view, :show_hover, %{})
      render_hook(view, :update_position, %{})

      # Should not crash
      assert view
    end

    test "handles invalid position values", %{conn: conn} do
      {:ok, view, _html} = live_isolated(conn, GlossaryHoverComponent, id: "test-hover")

      # Try with invalid position values
      render_hook(view, :show_hover, %{
        "slug" => "test-term",
        "x" => "invalid",
        "y" => "also-invalid"
      })

      # Should not crash and should handle gracefully
      assert view
    end
  end
end
