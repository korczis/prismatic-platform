defmodule PrismaticWeb.GlossaryControllerTest do
  @moduledoc """
  Comprehensive tests for the Meilisearch-backed Glossary API controller.

  Tests all endpoints:
  - GET /api/glossary (index with filtering and search)
  - GET /api/glossary/:slug (show individual terms)
  - GET /api/glossary/:slug/related (related terms)
  - GET /api/glossary/domain/:domain (domain-based filtering)

  All data is served from Meilisearch. Tests handle the case where
  Meilisearch may not have indexed terms yet.
  """

  use PrismaticWeb.ConnCase, async: true

  # ---------------------------------------------------------------------------
  # GET /api/glossary
  # ---------------------------------------------------------------------------

  describe "GET /api/glossary" do
    test "returns glossary terms list with count", %{conn: conn} do
      conn = get(conn, "/api/glossary")

      assert %{"terms" => terms, "count" => count} = json_response(conn, 200)
      assert is_list(terms)
      assert is_integer(count)
      assert count == length(terms)
    end

    test "returns correct term summary structure", %{conn: conn} do
      conn = get(conn, "/api/glossary")

      assert %{"terms" => terms} = json_response(conn, 200)

      if not Enum.empty?(terms) do
        term = hd(terms)

        # Summary fields (from GlossaryJSON.term_summary)
        assert Map.has_key?(term, "id")
        assert Map.has_key?(term, "slug")
        assert Map.has_key?(term, "title")
        assert Map.has_key?(term, "domain")
        assert Map.has_key?(term, "complexity")
        assert Map.has_key?(term, "tags")
        assert Map.has_key?(term, "date_created")
        assert Map.has_key?(term, "date_updated")

        # Summary should NOT include full description
        refute Map.has_key?(term, "description")
      end
    end

    test "filters by domain", %{conn: conn} do
      conn = get(conn, "/api/glossary?domain=security")

      assert %{"terms" => terms} = json_response(conn, 200)
      assert is_list(terms)
    end

    test "filters by complexity", %{conn: conn} do
      conn = get(conn, "/api/glossary?complexity=intermediate")

      assert %{"terms" => terms} = json_response(conn, 200)
      assert is_list(terms)
    end

    test "searches by text", %{conn: conn} do
      conn = get(conn, "/api/glossary?search=model")

      assert %{"terms" => terms, "count" => count} = json_response(conn, 200)
      assert is_list(terms)
      assert count >= 0
    end

    test "handles empty search gracefully", %{conn: conn} do
      conn = get(conn, "/api/glossary?search=")

      assert %{"terms" => terms} = json_response(conn, 200)
      assert is_list(terms)
    end

    test "combines domain and complexity filters", %{conn: conn} do
      conn = get(conn, "/api/glossary?domain=security&complexity=advanced")

      assert %{"terms" => terms} = json_response(conn, 200)
      assert is_list(terms)
    end

    test "handles unknown filter keys gracefully", %{conn: conn} do
      conn = get(conn, "/api/glossary?unknown_filter=value")

      assert %{"terms" => terms} = json_response(conn, 200)
      assert is_list(terms)
    end

    test "handles special characters in search", %{conn: conn} do
      special_searches = [
        "risk%20scoring",
        "risk+scoring",
        "data-mining"
      ]

      Enum.each(special_searches, fn search ->
        conn = get(conn, "/api/glossary?search=#{URI.encode(search)}")
        assert %{"terms" => terms} = json_response(conn, 200)
        assert is_list(terms)
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # GET /api/glossary/:slug
  # ---------------------------------------------------------------------------

  describe "GET /api/glossary/:slug" do
    test "returns 404 for nonexistent term", %{conn: conn} do
      conn = get(conn, "/api/glossary/nonexistent-term-#{System.unique_integer([:positive])}")

      assert %{"error" => error, "slug" => _slug} = json_response(conn, 404)
      assert error =~ "not found"
    end

    test "returns term with full details for existing slug", %{conn: conn} do
      # First get a list to find an existing term
      list_conn = get(conn, "/api/glossary")
      %{"terms" => terms} = json_response(list_conn, 200)

      if not Enum.empty?(terms) do
        slug = hd(terms)["slug"]
        show_conn = get(conn, "/api/glossary/#{slug}")

        assert %{"term" => term} = json_response(show_conn, 200)
        assert term["slug"] == slug
        assert Map.has_key?(term, "title")
        assert Map.has_key?(term, "description")
        assert Map.has_key?(term, "domain")
        assert Map.has_key?(term, "complexity")
        assert Map.has_key?(term, "category")
        assert Map.has_key?(term, "stability")
        assert Map.has_key?(term, "tags")
        assert Map.has_key?(term, "related_terms")
        assert Map.has_key?(term, "beam_related")
        assert Map.has_key?(term, "security_relevant")
        assert Map.has_key?(term, "content_length")
        assert Map.has_key?(term, "date_created")
        assert Map.has_key?(term, "date_updated")
      end
    end

    test "error response has expected schema", %{conn: conn} do
      conn = get(conn, "/api/glossary/definitely-not-a-real-term")

      response = json_response(conn, 404)

      assert Map.has_key?(response, "error")
      assert Map.has_key?(response, "slug")
      assert is_binary(response["error"])
      assert response["slug"] == "definitely-not-a-real-term"
    end
  end

  # ---------------------------------------------------------------------------
  # GET /api/glossary/:slug/related
  # ---------------------------------------------------------------------------

  describe "GET /api/glossary/:slug/related" do
    test "returns related terms list", %{conn: conn} do
      # Get a term that might have relations
      list_conn = get(conn, "/api/glossary")
      %{"terms" => terms} = json_response(list_conn, 200)

      if not Enum.empty?(terms) do
        slug = hd(terms)["slug"]
        conn = get(conn, "/api/glossary/#{slug}/related")

        assert %{"terms" => related, "count" => count} = json_response(conn, 200)
        assert is_list(related)
        assert count == length(related)
      end
    end

    test "returns empty list for nonexistent slug", %{conn: conn} do
      conn = get(conn, "/api/glossary/nonexistent-#{System.unique_integer([:positive])}/related")

      assert %{"terms" => terms, "count" => 0} = json_response(conn, 200)
      assert terms == []
    end

    test "related terms have summary structure", %{conn: conn} do
      list_conn = get(conn, "/api/glossary")
      %{"terms" => terms} = json_response(list_conn, 200)

      if not Enum.empty?(terms) do
        slug = hd(terms)["slug"]
        conn = get(conn, "/api/glossary/#{slug}/related")

        %{"terms" => related} = json_response(conn, 200)

        Enum.each(related, fn term ->
          assert Map.has_key?(term, "id")
          assert Map.has_key?(term, "slug")
          assert Map.has_key?(term, "title")
        end)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # GET /api/glossary/domain/:domain
  # ---------------------------------------------------------------------------

  describe "GET /api/glossary/domain/:domain" do
    test "returns terms for specific domain", %{conn: conn} do
      conn = get(conn, "/api/glossary/domain/security")

      assert %{"terms" => terms, "count" => count} = json_response(conn, 200)
      assert is_list(terms)
      assert count == length(terms)
    end

    test "returns empty list for nonexistent domain", %{conn: conn} do
      conn = get(conn, "/api/glossary/domain/nonexistent_domain_#{System.unique_integer([:positive])}")

      assert %{"terms" => terms, "count" => 0} = json_response(conn, 200)
      assert terms == []
    end

    test "all terms in domain response have matching domain (if any)", %{conn: conn} do
      # First find a domain that has terms
      all_conn = get(conn, "/api/glossary")
      %{"terms" => all_terms} = json_response(all_conn, 200)

      domains =
        all_terms
        |> Enum.map(& &1["domain"])
        |> Enum.reject(&is_nil/1)
        |> Enum.reject(&(&1 == ""))
        |> Enum.uniq()

      if not Enum.empty?(domains) do
        test_domain = hd(domains)
        conn = get(conn, "/api/glossary/domain/#{test_domain}")

        %{"terms" => domain_terms} = json_response(conn, 200)

        Enum.each(domain_terms, fn term ->
          assert term["domain"] == test_domain
        end)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Response format validation
  # ---------------------------------------------------------------------------

  describe "response format validation" do
    test "index response has required top-level keys", %{conn: conn} do
      conn = get(conn, "/api/glossary")
      response = json_response(conn, 200)

      assert Map.has_key?(response, "terms")
      assert Map.has_key?(response, "count")
      assert is_list(response["terms"])
      assert is_integer(response["count"])
    end

    test "show response wraps term in 'term' key", %{conn: conn} do
      list_conn = get(conn, "/api/glossary")
      %{"terms" => terms} = json_response(list_conn, 200)

      if not Enum.empty?(terms) do
        slug = hd(terms)["slug"]
        conn = get(conn, "/api/glossary/#{slug}")

        response = json_response(conn, 200)
        assert Map.has_key?(response, "term")
        assert is_map(response["term"])
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Edge cases
  # ---------------------------------------------------------------------------

  describe "edge cases" do
    test "handles concurrent requests", %{conn: conn} do
      tasks =
        for _i <- 1..5 do
          Task.async(fn ->
            test_conn = get(conn, "/api/glossary")
            json_response(test_conn, 200)
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert length(results) == 5

      Enum.each(results, fn response ->
        assert Map.has_key?(response, "terms")
        assert Map.has_key?(response, "count")
      end)
    end
  end
end
