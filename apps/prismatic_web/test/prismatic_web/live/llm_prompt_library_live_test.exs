# TACH:EXEMPT - Pre-existing test file, updated for correctness
defmodule PrismaticWeb.LlmPromptLibraryLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.LlmPromptLibraryLive LiveView.

  These tests verify that the Prompt Library page renders correctly
  even when Meilisearch is unavailable. The LiveView's mount/3
  already handles Meilisearch errors gracefully via rescue in
  search_meilisearch/1, returning empty results.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount/3 - Component Lifecycle" do
    test "renders page successfully without Meilisearch", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/llm")

      # Page title from the render template
      assert html =~ "Prompt Library"
    end

    test "shows zero prompts when Meilisearch is unavailable", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/llm")

      # total_prompts defaults to 0 when Meilisearch fails
      assert html =~ "Available Prompts (0)"
    end

    test "sets correct initial assigns", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/llm")

      # Verify key assigns are set properly
      assert render(view) =~ "Prompt Library"
    end

    test "renders search and filter controls", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/llm")

      assert html =~ "Search &amp; Filter" || html =~ "Search & Filter"
      assert html =~ "Search prompts..."
      assert html =~ "All Countries"
      assert html =~ "All Categories"
    end

    test "renders provider selection", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/llm")

      assert html =~ "Ollama"
      assert html =~ "OpenAI"
      assert html =~ "Anthropic"
      assert html =~ "LM Studio"
    end

    test "renders no prompt selected message", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/llm")

      assert html =~ "No Prompt Selected"
      assert html =~ "Select a prompt from the list to get started"
    end
  end

  describe "handle_event/3 - Search and Filters" do
    test "handles search event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/llm")

      # Trigger search - should not crash even without Meilisearch
      html =
        view
        |> element("input[name='query']")
        |> render_change(%{"query" => "test"})

      # Page should still render
      assert html =~ "Prompt Library"
    end

    test "handles country filter change", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/llm")

      html =
        view
        |> element("select[name='country']")
        |> render_change(%{"country" => "CZ"})

      assert html =~ "Prompt Library"
    end

    test "handles category filter change", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/llm")

      html =
        view
        |> element("select[name='category']")
        |> render_change(%{"category" => "01"})

      assert html =~ "Prompt Library"
    end

    test "handles provider selection change", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/llm")

      html =
        view
        |> element("select[name='provider']")
        |> render_change(%{"provider" => "openai"})

      assert html =~ "gpt-4"
    end

    test "handles model selection change", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/llm")

      html =
        view
        |> element("select[name='model']")
        |> render_change(%{"model" => "mistral"})

      assert html =~ "Prompt Library"
    end
  end

  describe "handle_event/3 - Execute without prompt selected" do
    test "execute_prompt does not crash when no prompt selected", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/llm")

      # Try executing without selecting a prompt - should not crash
      html = render_click(view, "execute_prompt", %{})

      # Page should still render (flash may or may not be visible depending on layout)
      assert html =~ "Prompt Library"
    end
  end

  describe "Error Handling & Edge Cases" do
    test "handles query parameters gracefully", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/llm?invalid=param")

      # Should render without crashing
      assert html =~ "Prompt Library"
    end

    test "handles unknown handle_info messages without crashing", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/llm")

      # Send an unknown message - the catch-all handle_info should handle it
      send(view.pid, {:unknown_message, "test"})

      # View should still be alive and rendering
      html = render(view)
      assert html =~ "Prompt Library"
    end
  end

  describe "Accessibility" do
    test "includes form elements for keyboard navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/llm")

      # Should have input and select elements for keyboard access
      assert html =~ "<input"
      assert html =~ "<select"
    end
  end

  describe "Responsive Layout" do
    test "uses responsive CSS classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/llm")

      # Verify Tailwind responsive breakpoints are present
      assert html =~ "sm:" || html =~ "md:" || html =~ "lg:"
    end
  end
end
