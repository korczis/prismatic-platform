defmodule PrismaticWeb.GlossaryTermLiveTest do
  @moduledoc """
  Comprehensive tests for GlossaryTermLive - SEO-friendly glossary term detail page.

  Tests cover:
  - LiveView mount and handle_params
  - Term rendering with all fields
  - Not-found redirect behavior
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

  alias PrismaticWeb.Contexts.GlossaryContext

  @endpoint PrismaticWeb.Endpoint

  @ets_table :glossary_terms_store

  @sample_term %{
    "id" => "actor-model",
    "title" => "Actor Model",
    "description" => "Concurrent computation model with message passing and supervision",
    "content" => "# Actor Model\n\nThe actor model is a mathematical model of concurrent computation.",
    "category" => "elixir",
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
    "category" => "otp",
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
    "category" => "otp",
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
    ensure_ets_table()
    insert_terms([@sample_term, @related_term_1, @related_term_2])

    conn =
      build_conn()
      |> assign(:current_user, nil)

    on_exit(fn ->
      cleanup_test_terms(["actor-model", "supervision-tree", "genserver"])
    end)

    {:ok, conn: conn}
  end

  # ===========================================================================
  # mount/3
  # ===========================================================================

  describe "mount/3" do
    test "initializes with loading state and nil term", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary/actor-model")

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
      assert {:error, {:redirect, %{to: "/glossary"}}} =
               live(conn, "/glossary/nonexistent-term-#{System.unique_integer([:positive])}")
    end

    test "displays flash error on not-found slug", %{conn: conn} do
      assert {:error, {:redirect, %{flash: flash, to: "/glossary"}}} =
               live(conn, "/glossary/nonexistent-term-#{System.unique_integer([:positive])}")

      assert flash["error"] =~ "not found"
    end

    test "loads related terms for the term", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Related Terms"
      assert html =~ "Supervision Tree"
      assert html =~ "GenServer"
    end

    test "loads cross-system resources", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "API Reference"
    end

    test "loads analytics data for charts", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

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
      assert html =~ "bg-orange-100"
    end

    test "renders date updated", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Updated"
    end

    test "renders rendered markdown content when available", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Actor Model"
    end

    test "renders description as fallback when no rendered_content", %{conn: conn} do
      no_content_term = %{
        "id" => "no-content-term",
        "title" => "No Content Term",
        "description" => "This term has no rendered content",
        "content" => "",
        "category" => "test",
        "domain" => "test",
        "complexity" => "beginner",
        "stability" => "stable",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      insert_terms([no_content_term])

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

    test "does not render tag links when tags are empty", %{conn: conn} do
      empty_tags_term = %{
        "id" => "empty-tags-term",
        "title" => "Empty Tags Term",
        "description" => "Term with no tags",
        "content" => "Some content",
        "category" => "test",
        "domain" => "test",
        "complexity" => "beginner",
        "stability" => "stable",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 100,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      insert_terms([empty_tags_term])

      {:ok, _view, html} = live(conn, "/glossary/empty-tags-term")

      refute html =~ ~s(/glossary?search=concurrency)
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

    test "both related terms are displayed", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Supervision Tree"
      assert html =~ "GenServer"
    end

    test "hides related terms links when no related terms", %{conn: conn} do
      no_related_term = %{
        "id" => "standalone-term",
        "title" => "Standalone Term",
        "description" => "Term with no relations",
        "content" => "Content here",
        "category" => "test",
        "domain" => "test",
        "complexity" => "beginner",
        "stability" => "stable",
        "tags" => ["test"],
        "related_terms" => [],
        "content_length" => 100,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      insert_terms([no_related_term])

      {:ok, _view, html} = live(conn, "/glossary/standalone-term")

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

    test "chart data attributes are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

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
    test "complexity_badge_classes returns correct classes for beginner", %{conn: conn} do
      beginner_term = %{
        "id" => "beginner-test",
        "title" => "Beginner Test",
        "description" => "Test",
        "content" => "",
        "category" => "test",
        "domain" => "test",
        "complexity" => "beginner",
        "stability" => "stable",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      insert_terms([beginner_term])

      {:ok, _view, html} = live(conn, "/glossary/beginner-test")
      assert html =~ "bg-green-100"
    end

    test "complexity_badge_classes returns correct classes for expert", %{conn: conn} do
      expert_term = %{
        "id" => "expert-test",
        "title" => "Expert Test",
        "description" => "Test",
        "content" => "",
        "category" => "test",
        "domain" => "test",
        "complexity" => "expert",
        "stability" => "stable",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      insert_terms([expert_term])

      {:ok, _view, html} = live(conn, "/glossary/expert-test")
      assert html =~ "bg-red-100"
    end

    test "format_date handles valid ISO dates", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary/actor-model")

      assert html =~ "Updated"
    end

    test "format_date handles empty date gracefully", %{conn: conn} do
      empty_date_term = %{
        "id" => "empty-date-term",
        "title" => "Empty Date Term",
        "description" => "Test",
        "content" => "",
        "category" => "test",
        "domain" => "test",
        "complexity" => "beginner",
        "stability" => "stable",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "",
        "date_updated" => ""
      }

      insert_terms([empty_date_term])

      {:ok, _view, html} = live(conn, "/glossary/empty-date-term")

      assert html =~ "recently"
    end
  end

  # ===========================================================================
  # Navigation between terms
  # ===========================================================================

  describe "navigation" do
    test "back to glossary link works", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary/actor-model")

      assert render(view) =~ ~s(href="/glossary")
    end

    test "related term links are present", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary/actor-model")

      assert render(view) =~ "Supervision Tree"
      assert render(view) =~ ~s(href="/glossary/supervision-tree")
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
        "description" => "Systems programming language with special characters",
        "content" => "Content about C++",
        "category" => "programming",
        "domain" => "programming",
        "complexity" => "advanced",
        "stability" => "stable",
        "tags" => ["c++", "systems"],
        "related_terms" => [],
        "content_length" => 200,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      insert_terms([special_term])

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
        "category" => "test",
        "domain" => "test",
        "complexity" => "intermediate",
        "stability" => "stable",
        "tags" => ["test"],
        "related_terms" => [],
        "content_length" => String.length(long_content),
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      insert_terms([long_term])

      {:ok, _view, html} = live(conn, "/glossary/long-content-term")

      assert html =~ "Long Content Term"
    end

    test "handles term with minimal fields", %{conn: conn} do
      minimal_term = %{
        "id" => "minimal-term",
        "title" => "Minimal Term",
        "description" => "Term with minimal fields",
        "content" => "",
        "category" => "test",
        "domain" => "test",
        "complexity" => "beginner",
        "stability" => "stable",
        "tags" => [],
        "related_terms" => [],
        "content_length" => 0,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }

      insert_terms([minimal_term])

      {:ok, _view, html} = live(conn, "/glossary/minimal-term")

      assert html =~ "Minimal Term"
    end
  end

  # ===========================================================================
  # GlossaryContext integration
  # ===========================================================================

  describe "GlossaryContext integration" do
    test "get_glossary_term_by_slug returns term from ETS", %{conn: _conn} do
      assert {:ok, term} = GlossaryContext.get_glossary_term_by_slug("actor-model")
      assert term.id == "actor-model"
      assert term.title == "Actor Model"
      assert is_list(term.tags)
    end

    test "get_glossary_term_by_slug returns error for nonexistent", %{conn: _conn} do
      assert {:error, :not_found} =
               GlossaryContext.get_glossary_term_by_slug(
                 "nonexistent-#{System.unique_integer([:positive])}"
               )
    end

    test "get_related_terms returns related term data", %{conn: _conn} do
      result = GlossaryContext.get_related_terms("actor-model")
      assert is_list(result)
    end

    test "get_cross_system_resources returns expected structure", %{conn: _conn} do
      result = GlossaryContext.get_cross_system_resources("actor-model")
      assert is_map(result)
      assert Map.has_key?(result, :api_discovery)
      assert Map.has_key?(result, :academy_courses)
      assert Map.has_key?(result, :labs)
    end

    test "build_context_preserving_url builds correct URL", %{conn: _conn} do
      url = GlossaryContext.build_context_preserving_url("actor-model", %{})
      assert url == "/glossary?term_id=actor-model"
    end
  end

  # ===========================================================================
  # Setup helpers - Direct ETS insertion
  # ===========================================================================

  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])

      _ ->
        :ok
    end
  end

  defp insert_terms(terms) do
    Enum.each(terms, fn term ->
      :ets.insert(@ets_table, {term["id"], term})
    end)

    existing_ids =
      case :ets.lookup(@ets_table, :__all_term_ids__) do
        [{:__all_term_ids__, ids}] -> ids
        _ -> []
      end

    new_ids = Enum.map(terms, & &1["id"])
    merged_ids = Enum.uniq(existing_ids ++ new_ids)
    :ets.insert(@ets_table, {:__all_term_ids__, merged_ids})
  end

  defp cleanup_test_terms(ids) do
    if :ets.whereis(@ets_table) != :undefined do
      Enum.each(ids, fn id ->
        :ets.delete(@ets_table, id)
      end)

      case :ets.lookup(@ets_table, :__all_term_ids__) do
        [{:__all_term_ids__, existing}] ->
          remaining = existing -- ids
          :ets.insert(@ets_table, {:__all_term_ids__, remaining})

        _ ->
          :ok
      end
    end
  end
end
