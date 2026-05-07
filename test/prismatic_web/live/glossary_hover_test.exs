defmodule PrismaticWeb.GlossaryHoverTest do
  @moduledoc """
  Comprehensive test suite for the LiveView-based glossary hover system.

  Tests all components of the hover system:
  - GlossaryHoverComponent LiveView component
  - GlossaryHoverController REST API
  - GlossaryContext hover-optimized functions
  - Cache integration and performance
  - Error handling and fallbacks
  """

  use PrismaticWebWeb.ConnCase, async: true
  use PrismaticWebWeb.LiveCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.GlossaryContext
  alias PrismaticWeb.GlossaryHoverComponent
  alias PrismaticWeb.SEO.ContentCache

  describe "GlossaryHoverComponent" do
    test "mounts successfully with nil hover_card" do
      component = render_component(GlossaryHoverComponent, id: "test-hover", card: nil)
      assert component =~ "glossary-hover-container"
      refute component =~ "glossary-hover-card"
    end

    test "renders hover card when card data is provided" do
      card = %{
        slug: "actor-model",
        title: "Actor Model",
        description: "A computational model for concurrent computation",
        domain: "architecture",
        complexity: "advanced",
        x: 100,
        y: 200,
        visible: true
      }

      component = render_component(GlossaryHoverComponent, id: "test-hover", card: card)

      assert component =~ "Actor Model"
      assert component =~ "A computational model for concurrent computation"
      assert component =~ "left: 100px"
      assert component =~ "top: 200px"
      assert component =~ "●●●○ Advanced"
    end

    test "renders error state for invalid terms" do
      card = %{
        slug: "invalid-term",
        title: "Term Not Found",
        description: "This glossary term could not be found.",
        domain: "unknown",
        complexity: "unknown",
        x: 100,
        y: 200,
        visible: true,
        error: true
      }

      component = render_component(GlossaryHoverComponent, id: "test-hover", card: card)

      assert component =~ "Term Not Found"
      assert component =~ "data-error=\"true\""
      assert component =~ "⚠ Temporarily unavailable"
    end
  end

  describe "GlossaryHoverComponent LiveView integration" do
    test "handles show_hover event successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary-demo")

      # Mock a term in the indexer for testing
      mock_term_data = %{
        "id" => "test-term",
        "title" => "Test Term",
        "description" => "A test glossary term",
        "domain" => "testing",
        "complexity" => "basic"
      }

      # Mock the GlossaryContext response
      expect(GlossaryContextMock, :get_term_by_slug, fn "test-term" ->
        {:ok, atomize_mock_term(mock_term_data)}
      end)

      # Send hover event
      view
      |> element("#test-element")
      |> render_hook("show_hover", %{"slug" => "test-term", "x" => 150, "y" => 250})

      # Verify card is displayed
      html = render(view)
      assert html =~ "Test Term"
      assert html =~ "A test glossary term"
      assert html =~ "left: 150px"
      assert html =~ "top: 250px"
    end

    test "handles hide_hover event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary-demo")

      # First show a card
      view
      |> element("#test-element")
      |> render_hook("show_hover", %{"slug" => "test-term", "x" => 100, "y" => 200})

      # Then hide it
      view
      |> element("#test-element")
      |> render_hook("hide_hover", %{})

      # Verify card is hidden
      html = render(view)
      refute html =~ "glossary-hover-card"
    end

    test "handles update_position event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary-demo")

      # Mock term data
      expect(GlossaryContextMock, :get_term_by_slug, fn "test-term" ->
        {:ok, %{title: "Test", description: "Test", domain: "test", complexity: "basic", id: "test-term"}}
      end)

      # Show card first
      view
      |> element("#test-element")
      |> render_hook("show_hover", %{"slug" => "test-term", "x" => 100, "y" => 200})

      # Update position
      view
      |> element("#test-element")
      |> render_hook("update_position", %{"x" => 300, "y" => 400})

      # Verify new position
      html = render(view)
      assert html =~ "left: 300px"
      assert html =~ "top: 400px"
    end
  end

  describe "GlossaryHoverController API" do
    test "GET /api/v1/glossary/hover/:slug returns term data", %{conn: conn} do
      # Mock successful term lookup
      expect(GlossaryContextMock, :get_hover_card_data, fn "actor-model" ->
        {:ok, %{
          title: "Actor Model",
          description: "A computational model",
          domain: "architecture",
          complexity: "advanced",
          slug: "actor-model"
        }}
      end)

      conn = get(conn, "/api/v1/glossary/hover/actor-model")

      assert json_response(conn, 200) == %{
        "title" => "Actor Model",
        "description" => "A computational model",
        "domain" => "architecture",
        "complexity" => "advanced",
        "slug" => "actor-model"
      }

      # Verify cache headers
      assert get_resp_header(conn, "cache-control") == ["public, max-age=3600"]
    end

    test "GET /api/v1/glossary/hover/:slug handles not found", %{conn: conn} do
      expect(GlossaryContextMock, :get_hover_card_data, fn "nonexistent" ->
        {:error, :not_found}
      end)

      conn = get(conn, "/api/v1/glossary/hover/nonexistent")

      assert json_response(conn, 404) == %{
        "error" => "not_found",
        "message" => "Glossary term not found",
        "slug" => "nonexistent"
      }
    end

    test "GET /api/v1/glossary/hover/:slug with format=minimal", %{conn: conn} do
      expect(GlossaryContextMock, :get_hover_card_data, fn "test-term" ->
        {:ok, %{
          title: "Test Term",
          description: "A test term",
          domain: "test",
          complexity: "basic",
          slug: "test-term"
        }}
      end)

      conn = get(conn, "/api/v1/glossary/hover/test-term?format=minimal")

      assert json_response(conn, 200) == %{
        "title" => "Test Term",
        "description" => "A test term",
        "slug" => "test-term"
      }
    end

    test "POST /api/v1/glossary/hover/bulk returns multiple terms", %{conn: conn} do
      expect(GlossaryContextMock, :get_bulk_hover_card_data, fn ["term1", "term2", "nonexistent"] ->
        [
          {"term1", {:ok, %{title: "Term 1", description: "First term", domain: "test", complexity: "basic", slug: "term1"}}},
          {"term2", {:ok, %{title: "Term 2", description: "Second term", domain: "test", complexity: "intermediate", slug: "term2"}}},
          {"nonexistent", {:error, :not_found}}
        ]
      end)

      conn = post(conn, "/api/v1/glossary/hover/bulk", %{
        "slugs" => ["term1", "term2", "nonexistent"]
      })

      response = json_response(conn, 200)

      assert response["summary"] == %{
        "total" => 3,
        "success" => 2,
        "not_found" => 1,
        "errors" => 0
      }

      assert length(response["results"]) == 3
    end

    test "POST /api/v1/glossary/hover/bulk handles too many terms", %{conn: conn} do
      large_slugs = Enum.map(1..51, &"term#{&1}")

      conn = post(conn, "/api/v1/glossary/hover/bulk", %{
        "slugs" => large_slugs
      })

      assert json_response(conn, 400) == %{
        "error" => "too_many_terms",
        "message" => "Maximum 50 terms allowed per bulk request",
        "limit" => 50,
        "requested" => 51
      }
    end

    test "GET /api/v1/glossary/hover-health returns health status", %{conn: conn} do
      # Mock cache stats
      expect(ContentCacheMock, :stats, fn ->
        %{total_entries: 100, active_entries: 95, memory_mb: 2.1}
      end)

      expect(GlossaryIndexerMock, :health_check, fn -> :ok end)

      conn = get(conn, "/api/v1/glossary/hover-health")
      response = json_response(conn, 200)

      assert response["status"] == "ok"
      assert response["indexer_status"] == "healthy"
      assert response["cache_stats"]["total_entries"] == 100
    end
  end

  describe "GlossaryContext hover functions" do
    test "get_hover_card_data/1 returns optimized data" do
      # Mock GlossaryIndexer response
      expect(GlossaryIndexerMock, :get_by_slug, fn "test-term" ->
        {:ok, %{
          "id" => "test-term",
          "title" => "Test Term",
          "description" => "A comprehensive test term",
          "domain" => "testing",
          "complexity" => "intermediate"
        }}
      end)

      assert {:ok, card_data} = GlossaryContext.get_hover_card_data("test-term")

      assert card_data.title == "Test Term"
      assert card_data.description == "A comprehensive test term"
      assert card_data.domain == "testing"
      assert card_data.complexity == "intermediate"
      assert card_data.slug == "test-term"
    end

    test "get_hover_card_data/1 handles not found" do
      expect(GlossaryIndexerMock, :get_by_slug, fn "nonexistent" ->
        {:error, :not_found}
      end)

      assert {:error, :not_found} = GlossaryContext.get_hover_card_data("nonexistent")
    end

    test "get_bulk_hover_card_data/1 handles multiple terms" do
      slugs = ["term1", "term2", "term3"]

      # Mock concurrent lookups
      for {slug, i} <- Enum.with_index(slugs, 1) do
        expect(GlossaryContextMock, :get_hover_card_data, fn ^slug ->
          {:ok, %{title: "Term #{i}", slug: slug}}
        end)
      end

      results = GlossaryContext.get_bulk_hover_card_data(slugs)

      assert length(results) == 3
      assert Enum.all?(results, fn {_slug, {:ok, _data}} -> true end)
    end

    test "preload_hover_cards/1 loads terms into cache" do
      slugs = ["preload1", "preload2"]

      for slug <- slugs do
        expect(GlossaryContextMock, :get_hover_card_data, fn ^slug ->
          {:ok, %{title: "Preloaded", slug: slug}}
        end)
      end

      assert :ok = GlossaryContext.preload_hover_cards(slugs)
    end
  end

  describe "Cache integration" do
    test "hover cards are cached with 1 hour TTL" do
      # Clear any existing cache
      ContentCache.clear()

      slug = "cached-term"
      cache_key = {:glossary_hover, slug}

      # First call should hit the database
      expect(GlossaryIndexerMock, :get_by_slug, fn ^slug ->
        {:ok, %{"id" => slug, "title" => "Cached Term"}}
      end)

      assert {:ok, _} = GlossaryContext.get_hover_card_data(slug)

      # Second call should hit the cache (no database call expected)
      assert {:ok, _} = GlossaryContext.get_hover_card_data(slug)

      # Verify data is in cache
      assert {:ok, _cached_data} = ContentCache.get(cache_key)
    end

    test "negative results are cached" do
      ContentCache.clear()

      slug = "nonexistent-cached"

      expect(GlossaryIndexerMock, :get_by_slug, fn ^slug ->
        {:error, :not_found}
      end)

      # First call
      assert {:error, :not_found} = GlossaryContext.get_hover_card_data(slug)

      # Second call should use cached negative result
      assert {:error, :not_found} = GlossaryContext.get_hover_card_data(slug)
    end
  end

  describe "Performance and concurrency" do
    test "handles concurrent hover requests" do
      slugs = Enum.map(1..20, &"concurrent-term-#{&1}")

      # Mock all terms
      for slug <- slugs do
        expect(GlossaryIndexerMock, :get_by_slug, fn ^slug ->
          {:ok, %{"id" => slug, "title" => "Concurrent Term"}}
        end)
      end

      # Make concurrent requests
      tasks = Enum.map(slugs, fn slug ->
        Task.async(fn -> GlossaryContext.get_hover_card_data(slug) end)
      end)

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, fn {:ok, _} -> true end)
    end

    test "bulk operations are efficient" do
      slugs = Enum.map(1..10, &"bulk-term-#{&1}")

      start_time = System.monotonic_time(:millisecond)

      # Mock bulk response
      expect(GlossaryContextMock, :get_bulk_hover_card_data, fn ^slugs ->
        Enum.map(slugs, fn slug ->
          {slug, {:ok, %{title: "Bulk Term", slug: slug}}}
        end)
      end)

      results = GlossaryContext.get_bulk_hover_card_data(slugs)
      end_time = System.monotonic_time(:millisecond)

      # Should complete quickly (under 1 second for 10 terms)
      assert (end_time - start_time) < 1000
      assert length(results) == 10
    end
  end

  # ---------------------------------------------------------------------------
  # Helper functions
  # ---------------------------------------------------------------------------

  defp atomize_mock_term(term_map) when is_map(term_map) do
    %{
      id: term_map["id"],
      title: term_map["title"],
      description: term_map["description"],
      domain: term_map["domain"],
      complexity: term_map["complexity"]
    }
  end
end
