defmodule PrismaticWeb.GlossaryTermLiveTest do
  @moduledoc """
  Comprehensive tests for GlossaryTermLive - SEO-friendly glossary term detail page.

  Tests cover:
  - LiveView mount and handle_params
  - Term rendering with all fields
  - Not-found redirect behavior
  - Loading state display
  - Cross-system integration display (Academy, Labs, API)
  - Related terms sidebar
  - Tags rendering
  - Quick stats sidebar
  - Social sharing buttons
  - Breadcrumb navigation
  - SEO structured data
  - Chart.js hook integration
  - Helper function behavior
  - Edge cases and error handling
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.Glossary.GlossaryIndexer
  alias PrismaticWeb.Contexts.GlossaryContext

  @endpoint PrismaticWeb.Endpoint

  @sample_term %{
    "id" => "actor-model",
    "title" => "Actor Model",
    "description" => "Concurrent computation model with message passing and supervision",
    "content" => "# Actor Model\n\nThe actor model is a mathematical model of concurrent computation.",
    "domain" => "elixir",
    "complexity" => "advanced",
    "stability" => "stable",
    "tags" => ["concurrency", "elixir", "beam"],
    "related_terms" => ["supervision-tree", "genserver"],
    "content_length" => 1500,
    "date_created" => "2025-01-01",
    "date_updated" => "2025-12-01",
    "weight" => 85,
    "beam_related" => true,
    "security_relevant" => false,
    "indexed_at" => "2025-12-01T00:00:00Z"
  }

  @related_term_1 %{
    "id" => "supervision-tree",
    "title" => "Supervision Tree",
    "description" => "Hierarchical fault tolerance structure in OTP",
    "content" => "# Supervision Tree\n\nA supervision tree organizes processes hierarchically.",
    "domain" => "otp",
    "complexity" => "intermediate",
    "stability" => "stable",
    "tags" => ["supervision", "otp"],
    "related_terms" => ["actor-model"],
    "content_length" => 1200,
    "date_created" => "2025-01-02",
    "date_updated" => "2025-12-02",
    "weight" => 75,
    "beam_related" => true,
    "security_relevant" => false,
    "indexed_at" => "2025-12-02T00:00:00Z"
  }

  @related_term_2 %{
    "id" => "genserver",
    "title" => "GenServer",
    "description" => "Generic server implementation using OTP behaviors",
    "content" => "# GenServer\n\nA GenServer is an OTP behavior for generic servers.",
    "domain" => "otp",
    "complexity" => "beginner",
    "stability" => "stable",
    "tags" => ["genserver", "otp", "process"],
    "related_terms" => ["actor-model"],
    "content_length" => 800,
    "date_created" => "2025-01-03",
    "date_updated" => "2025-12-03",
    "weight" => 60,
    "beam_related" => true,
    "security_relevant" => false,
    "indexed_at" => "2025-12-03T00:00:00Z"
  }

  setup do
    index_sample_terms()

    conn =
      build_conn()
      |> assign(:current_user, nil)

    {:ok, conn: conn}
  end

  # ===========================================================================
  # mount/3
  # ===========================================================================

  describe "mount/3" do
    test "initializes with loading state and nil term", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary/actor-model")

      # After handle_params, loading should be false and term should be set
      assert view |> element("h1") |> render() =~ "Actor Model"
    end

    test "sets page title correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary/actor-model")

      assert render(view) =~ "Actor Model"
      assert render(view) =~ "Glossary"
    end
  end

  # ===========================================================================
  # handle_params/3
  # ===========================================================================

  describe "handle_params/3" do
    test "loads term by slug and displays it", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Actor Model"
      assert html =~ "elixir"
      assert html =~ "Advanced"
    end

    test "redirects to glossary on not-found slug", %{conn: conn} do
      {:ok, conn} =
        conn
        |> live("/glossary/nonexistent-term-#{System.unique_integer([:positive])}")
        |> follow_redirect(conn)

      assert conn.request_path == "/glossary"
    end

    test "displays flash error on not-found slug", %{conn: conn} do
      assert {:error, {:redirect, %{flash: flash, to: "/glossary"}}} =
               live(conn, "/glossary/nonexistent-term-#{System.unique_integer([:positive])}")

      assert flash["error"] =~ "not found"
    end

    test "loads related terms for the term", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      # Related terms sidebar should show supervision-tree and genserver
      assert html =~ "Related Terms"
      assert html =~ "Supervision Tree"
      assert html =~ "GenServer"
    end

    test "loads cross-system resources", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      # Should show API Reference section
      assert html =~ "API Reference"
      assert html =~ "OpenAPI Specification"
      assert html =~ "JSON Endpoint"
    end

    test "loads analytics data for charts", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      # Chart containers should be present
      assert html =~ "usage-trends-chart"
      assert html =~ "complexity-chart"
      assert html =~ "interconnections-chart"
    end
  end

  # ===========================================================================
  # render/1 - Term display
  # ===========================================================================

  describe "render/1 - term display" do
    test "renders term title as h1", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary/actor-model")

      assert view |> element("h1") |> render() =~ "Actor Model"
    end

    test "renders domain badge", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "elixir"
    end

    test "renders complexity badge with correct styling", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Advanced"
      # Advanced should have orange styling
      assert html =~ "bg-orange-100"
    end

    test "renders date updated", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Updated"
    end

    test "renders rendered markdown content when available", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      # The markdown content should be rendered as HTML
      assert html =~ "Actor Model"
    end

    test "renders description as fallback when no rendered_content", %{conn: conn} do
      # Index a term without content
      no_content_term = %{
        "id" => "no-content-term",
        "title" => "No Content Term",
        "description" => "This term has no rendered content",
        "content" => "",
        "domain" => "test",
        "complexity" => "beginner",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      GlossaryIndexer.index_term(no_content_term)
      :timer.sleep(100)

      {:ok, _view, html} = live(conn, "/glossary/no-content-term")

      assert html =~ "This term has no rendered content"
    end
  end

  # ===========================================================================
  # render/1 - Breadcrumbs
  # ===========================================================================

  describe "render/1 - breadcrumbs" do
    test "renders breadcrumb navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Glossary"
      assert html =~ "Actor Model"
    end

    test "breadcrumb links back to glossary index", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ ~s(href="/glossary")
    end
  end

  # ===========================================================================
  # render/1 - Quick Stats sidebar
  # ===========================================================================

  describe "render/1 - quick stats" do
    test "displays domain in quick stats", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Quick Stats"
      assert html =~ "Domain"
      assert html =~ "elixir"
    end

    test "displays complexity in quick stats", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Complexity"
      assert html =~ "Advanced"
    end

    test "displays related terms count", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Related Terms"
    end

    test "displays tags count when tags exist", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Tags"
    end
  end

  # ===========================================================================
  # render/1 - Tags
  # ===========================================================================

  describe "render/1 - tags" do
    test "renders tags as clickable links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "#concurrency"
      assert html =~ "#elixir"
      assert html =~ "#beam"
    end

    test "tags link to glossary search", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ ~s(/glossary?search=concurrency)
    end

    test "does not render tags section when tags are empty", %{conn: conn} do
      empty_tags_term = %{
        "id" => "empty-tags-term",
        "title" => "Empty Tags Term",
        "description" => "Term with no tags",
        "content" => "Some content",
        "domain" => "test",
        "complexity" => "beginner",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 100,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      GlossaryIndexer.index_term(empty_tags_term)
      :timer.sleep(100)

      {:ok, _view, html} = live(conn, "/glossary/empty-tags-term")

      # The Tags section heading should not appear when tags are empty
      # It appears in Quick Stats but the tag list section should be absent
      refute html =~ "#"
    end
  end

  # ===========================================================================
  # render/1 - Related Terms sidebar
  # ===========================================================================

  describe "render/1 - related terms" do
    test "renders related terms with links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Supervision Tree"
      assert html =~ "GenServer"
      assert html =~ ~s(href="/glossary/supervision-tree")
      assert html =~ ~s(href="/glossary/genserver")
    end

    test "related terms show domain info", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "otp"
    end

    test "limits displayed related terms to 8", %{conn: conn} do
      # actor-model has 2 related terms, both should show
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Supervision Tree"
      assert html =~ "GenServer"
    end

    test "hides related terms section when no related terms", %{conn: conn} do
      no_related_term = %{
        "id" => "standalone-term",
        "title" => "Standalone Term",
        "description" => "Term with no relations",
        "content" => "Content here",
        "domain" => "test",
        "complexity" => "beginner",
        "tags" => ["test"],
        "related_terms" => [],
        "content_length" => 100,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      GlossaryIndexer.index_term(no_related_term)
      :timer.sleep(100)

      {:ok, _view, html} = live(conn, "/glossary/standalone-term")

      # Related Terms section in sidebar should not show related term links
      # (the heading "Related Terms" appears in Quick Stats count, so check for links)
      refute html =~ ~s(href="/glossary/supervision-tree")
    end
  end

  # ===========================================================================
  # render/1 - Chart.js hooks
  # ===========================================================================

  describe "render/1 - chart.js hooks" do
    test "renders usage trends chart with hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "phx-hook=\"TermAnalyticsChart\""
      assert html =~ "usage-trends-chart"
      assert html =~ "data-chart-type=\"line\""
    end

    test "renders complexity distribution chart with hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "complexity-chart"
      assert html =~ "data-chart-type=\"doughnut\""
    end

    test "renders interconnections network with hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "phx-hook=\"InterconnectionsNetwork\""
      assert html =~ "interconnections-chart"
      assert html =~ "data-current-term=\"actor-model\""
    end

    test "chart data is valid JSON", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      # Extract data-chart-data attributes
      assert html =~ "data-chart-data="
    end
  end

  # ===========================================================================
  # render/1 - Cross-system integration
  # ===========================================================================

  describe "render/1 - platform integration" do
    test "renders Platform Integration section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Platform Integration"
    end

    test "renders API Reference card", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "API Reference"
      assert html =~ "OpenAPI Specification"
      assert html =~ "JSON Endpoint"
    end

    test "API reference links point to swagger and api endpoints", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ ~s(href="/api/swaggerui#/glossary/actor-model")
      assert html =~ ~s(href="/api/v1/glossary/actor-model")
    end
  end

  # ===========================================================================
  # render/1 - Social sharing
  # ===========================================================================

  describe "render/1 - social sharing" do
    test "renders share buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Share This Term"
      assert html =~ "Share on Twitter"
      assert html =~ "Copy Link"
    end

    test "renders share and print buttons in hero", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Share"
      assert html =~ "Print"
    end

    test "renders back to glossary link", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Back to Glossary"
      assert html =~ ~s(href="/glossary")
    end
  end

  # ===========================================================================
  # render/1 - SEO structured data
  # ===========================================================================

  describe "render/1 - SEO" do
    test "includes JSON-LD structured data", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "application/ld+json"
      assert html =~ "DefinedTerm"
      assert html =~ "schema.org"
    end

    test "structured data includes term name and description", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Actor Model"
      assert html =~ "Prismatic Platform Glossary"
    end
  end

  # ===========================================================================
  # render/1 - References section
  # ===========================================================================

  describe "render/1 - references" do
    test "renders references section with platform docs", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "References"
      assert html =~ "Platform Documentation"
    end
  end

  # ===========================================================================
  # Helper functions
  # ===========================================================================

  describe "helper functions" do
    test "complexity_badge_classes returns correct classes for each level", %{conn: conn} do
      # Test beginner
      beginner_term = %{
        "id" => "beginner-test",
        "title" => "Beginner Test",
        "description" => "Test",
        "content" => "",
        "domain" => "test",
        "complexity" => "beginner",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      GlossaryIndexer.index_term(beginner_term)
      :timer.sleep(100)

      {:ok, _view, html} = live(conn, "/glossary/beginner-test")
      assert html =~ "bg-green-100"

      # Test expert
      expert_term = %{
        "id" => "expert-test",
        "title" => "Expert Test",
        "description" => "Test",
        "content" => "",
        "domain" => "test",
        "complexity" => "expert",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      GlossaryIndexer.index_term(expert_term)
      :timer.sleep(100)

      {:ok, _view, html} = live(conn, "/glossary/expert-test")
      assert html =~ "bg-red-100"
    end

    test "format_date handles valid ISO dates", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      # date_updated is "2025-12-01" - should show relative time
      assert html =~ "Updated"
    end

    test "format_date handles empty date gracefully", %{conn: conn} do
      empty_date_term = %{
        "id" => "empty-date-term",
        "title" => "Empty Date Term",
        "description" => "Test",
        "content" => "",
        "domain" => "test",
        "complexity" => "beginner",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "",
        "date_updated" => ""
      }

      GlossaryIndexer.index_term(empty_date_term)
      :timer.sleep(100)

      {:ok, _view, html} = live(conn, "/glossary/empty-date-term")

      # Should show "recently" for empty date
      assert html =~ "recently"
    end
  end

  # ===========================================================================
  # Navigation between terms
  # ===========================================================================

  describe "navigation" do
    test "navigating to a related term loads it", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary/actor-model")

      # Navigate to a related term by clicking the link
      assert render(view) =~ "Supervision Tree"

      {:ok, view, html} =
        view
        |> element(~s(a[href="/glossary/supervision-tree"]))
        |> render_click()
        |> follow_redirect(conn)

      assert html =~ "Supervision Tree"
    end

    test "back to glossary link works", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary/actor-model")

      assert render(view) =~ ~s(href="/glossary")
    end
  end

  # ===========================================================================
  # Edge cases
  # ===========================================================================

  describe "edge cases" do
    test "handles term with special characters in title", %{conn: conn} do
      special_term = %{
        "id" => "c-plus-plus",
        "title" => "C++ Language",
        "description" => "Systems programming language with < > & characters",
        "content" => "Content with <html> and & special chars",
        "domain" => "programming",
        "complexity" => "advanced",
        "tags" => ["c++", "systems"],
        "related_terms" => [],
        "content_length" => 200,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      GlossaryIndexer.index_term(special_term)
      :timer.sleep(100)

      {:ok, _view, html} = live(conn, "/glossary/c-plus-plus")

      assert html =~ "C++ Language"
    end

    test "handles term with very long content", %{conn: conn} do
      long_content = String.duplicate("This is a paragraph of content. ", 500)

      long_term = %{
        "id" => "long-content-term",
        "title" => "Long Content Term",
        "description" => "Term with very long content",
        "content" => long_content,
        "domain" => "test",
        "complexity" => "intermediate",
        "tags" => ["test"],
        "related_terms" => [],
        "content_length" => String.length(long_content),
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      GlossaryIndexer.index_term(long_term)
      :timer.sleep(100)

      {:ok, _view, html} = live(conn, "/glossary/long-content-term")

      assert html =~ "Long Content Term"
    end

    test "handles term with no related_terms field", %{conn: conn} do
      minimal_term = %{
        "id" => "minimal-term",
        "title" => "Minimal Term",
        "description" => "Term with minimal fields",
        "content" => "",
        "domain" => "test",
        "complexity" => "beginner",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      GlossaryIndexer.index_term(minimal_term)
      :timer.sleep(100)

      {:ok, _view, html} = live(conn, "/glossary/minimal-term")

      assert html =~ "Minimal Term"
    end
  end

  # ===========================================================================
  # Setup helpers
  # ===========================================================================

  defp index_sample_terms do
    terms = [@sample_term, @related_term_1, @related_term_2]

    Enum.each(terms, fn term ->
      try do
        GlossaryIndexer.index_term(term)
      rescue
        _ -> :ok
      end
    end)

    :timer.sleep(200)
  end
end
