defmodule PrismaticWeb.GlossaryControllerTest do
  @moduledoc """
  Comprehensive tests for Glossary API controller.

  Tests ALL endpoints and functionality including:
  - Index with filtering and search
  - Show individual terms
  - Related terms lookup
  - Domain-based filtering
  - Academy and Labs term listing
  - Error handling for missing terms
  - Parameter validation
  - JSON response format validation
  """

  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Contexts.GlossaryContext
  alias PrismaticWeb.Schemas.GlossaryTerm

  setup do
    # Clean and seed test data
    Enum.each(GlossaryTerm.seed_data(), fn term_attrs ->
      case GlossaryContext.get_glossary_term_by_slug(term_attrs.slug) do
        {:error, :not_found} ->
          {:ok, _} = GlossaryContext.create_glossary_term(term_attrs)

        {:ok, existing_term} ->
          {:ok, _} = GlossaryContext.update_glossary_term(existing_term, term_attrs)
      end
    end)

    :ok
  end

  describe "GET /api/glossary" do
    test "returns all glossary terms", %{conn: conn} do
      conn = get(conn, "/api/glossary")

      assert %{"terms" => terms, "count" => count} = json_response(conn, 200)
      assert is_list(terms)
      assert is_integer(count)
      assert count > 0

      # Verify term structure
      term = hd(terms)
      assert Map.has_key?(term, "id")
      assert Map.has_key?(term, "slug")
      assert Map.has_key?(term, "title")
      assert Map.has_key?(term, "ui_config")
      assert Map.has_key?(term, "tags")
    end

    test "filters by domain", %{conn: conn} do
      conn = get(conn, "/api/glossary?domain=risk_analysis")

      assert %{"terms" => terms, "count" => count} = json_response(conn, 200)
      assert count >= 0

      # All terms should be from risk_analysis domain
      Enum.each(terms, fn term ->
        assert term["domain"] == "risk_analysis"
      end)
    end

    test "filters by complexity level", %{conn: conn} do
      conn = get(conn, "/api/glossary?complexity_level=intermediate")

      assert %{"terms" => terms} = json_response(conn, 200)

      Enum.each(terms, fn term ->
        assert term["complexity_level"] == "intermediate"
      end)
    end

    test "filters by academy availability", %{conn: conn} do
      conn = get(conn, "/api/glossary?has_academy=true")

      assert %{"terms" => terms} = json_response(conn, 200)

      Enum.each(terms, fn term ->
        assert term["ui_config"]["has_academy"] == true
      end)
    end

    test "filters by labs availability", %{conn: conn} do
      conn = get(conn, "/api/glossary?has_labs=true")

      assert %{"terms" => terms} = json_response(conn, 200)

      Enum.each(terms, fn term ->
        assert term["ui_config"]["has_labs"] == true
      end)
    end

    test "searches by text", %{conn: conn} do
      conn = get(conn, "/api/glossary?search=risk")

      assert %{"terms" => terms, "count" => count} = json_response(conn, 200)
      assert count >= 0

      # All terms should contain "risk" in title, definition, or tags
      if count > 0 do
        term = hd(terms)

        assert String.contains?(String.downcase(term["title"] || ""), "risk") ||
                 String.contains?(String.downcase(term["slug"] || ""), "risk") ||
                 Enum.any?(term["tags"] || [], fn tag ->
                   String.contains?(String.downcase(tag), "risk")
                 end)
      end
    end

    test "handles empty search gracefully", %{conn: conn} do
      conn = get(conn, "/api/glossary?search=")

      assert %{"terms" => terms} = json_response(conn, 200)
      assert is_list(terms)
    end

    test "combines multiple filters", %{conn: conn} do
      conn =
        get(conn, "/api/glossary?domain=risk_analysis&complexity_level=intermediate&has_labs=true")

      assert %{"terms" => terms} = json_response(conn, 200)

      Enum.each(terms, fn term ->
        assert term["domain"] == "risk_analysis"
        assert term["complexity_level"] == "intermediate"
        assert term["ui_config"]["has_labs"] == true
      end)
    end

    test "handles invalid filter values gracefully", %{conn: conn} do
      conn = get(conn, "/api/glossary?has_academy=invalid&complexity_level=unknown")

      assert %{"terms" => terms} = json_response(conn, 200)
      assert is_list(terms)
    end
  end

  describe "GET /api/glossary/:slug" do
    test "returns specific term by slug", %{conn: conn} do
      conn = get(conn, "/api/glossary/bifurcation")

      assert %{"term" => term} = json_response(conn, 200)
      assert term["slug"] == "bifurcation"
      assert term["title"] == "Bifurcation"
      assert Map.has_key?(term, "definition")
      assert Map.has_key?(term, "academy_available")
      assert Map.has_key?(term, "labs_available")
      assert Map.has_key?(term, "labs_api_endpoint")
      assert Map.has_key?(term, "related_terms")
    end

    test "returns 404 for nonexistent term", %{conn: conn} do
      conn = get(conn, "/api/glossary/nonexistent")

      assert %{"error" => error, "slug" => "nonexistent"} = json_response(conn, 404)
      assert error =~ "not found"
    end

    test "includes full term details", %{conn: conn} do
      conn = get(conn, "/api/glossary/risk_scoring")

      assert %{"term" => term} = json_response(conn, 200)

      # Verify all expected fields are present
      required_fields = [
        "id",
        "slug",
        "title",
        "definition",
        "domain",
        "complexity_level",
        "ui_config",
        "tags",
        "related_terms",
        "academy_available",
        "labs_available",
        "inserted_at",
        "updated_at"
      ]

      Enum.each(required_fields, fn field ->
        assert Map.has_key?(term, field), "Missing field: #{field}"
      end)
    end
  end

  describe "GET /api/glossary/:slug/related" do
    test "returns related terms", %{conn: conn} do
      conn = get(conn, "/api/glossary/bifurcation/related")

      assert %{"terms" => terms} = json_response(conn, 200)
      assert is_list(terms)

      # Related terms should be valid glossary terms
      Enum.each(terms, fn term ->
        assert Map.has_key?(term, "slug")
        assert Map.has_key?(term, "title")
      end)
    end

    test "returns empty list for term without relations", %{conn: conn} do
      # Create a term without related terms for testing
      {:ok, isolated_term} =
        GlossaryContext.create_glossary_term(%{
          slug: "isolated_term",
          title: "Isolated Term",
          definition: "A term with no relations",
          related_terms: []
        })

      conn = get(conn, "/api/glossary/isolated_term/related")

      assert %{"terms" => terms, "count" => 0} = json_response(conn, 200)
      assert terms == []

      # Cleanup
      GlossaryContext.delete_glossary_term(isolated_term)
    end

    test "handles nonexistent slug gracefully", %{conn: conn} do
      conn = get(conn, "/api/glossary/nonexistent/related")

      assert %{"terms" => terms, "count" => 0} = json_response(conn, 200)
      assert terms == []
    end
  end

  describe "GET /api/glossary/domain/:domain" do
    test "returns terms for specific domain", %{conn: conn} do
      conn = get(conn, "/api/glossary/domain/risk_analysis")

      assert %{"terms" => terms} = json_response(conn, 200)

      Enum.each(terms, fn term ->
        assert term["domain"] == "risk_analysis"
      end)
    end

    test "returns empty list for nonexistent domain", %{conn: conn} do
      conn = get(conn, "/api/glossary/domain/nonexistent_domain")

      assert %{"terms" => terms, "count" => 0} = json_response(conn, 200)
      assert terms == []
    end

    test "sorts terms by complexity and title", %{conn: conn} do
      conn = get(conn, "/api/glossary/domain/detection_engine")

      assert %{"terms" => terms} = json_response(conn, 200)

      if length(terms) > 1 do
        # Verify sorting: beginner before intermediate, alphabetical within complexity
        complexity_order = ["beginner", "intermediate", "advanced", "expert"]

        sorted_terms =
          Enum.sort_by(terms, fn term ->
            complexity_index =
              Enum.find_index(complexity_order, &(&1 == term["complexity_level"])) || 999

            {complexity_index, term["title"]}
          end)

        assert terms == sorted_terms
      end
    end
  end

  describe "GET /api/glossary/academy" do
    test "returns only terms with academy content", %{conn: conn} do
      conn = get(conn, "/api/glossary/academy")

      assert %{"terms" => terms} = json_response(conn, 200)

      Enum.each(terms, fn term ->
        assert term["ui_config"]["has_academy"] == true
      end)
    end

    test "excludes terms without academy content", %{conn: conn} do
      # Create a term without academy content
      {:ok, no_academy_term} =
        GlossaryContext.create_glossary_term(%{
          slug: "no_academy_term",
          title: "No Academy Term",
          definition: "A term without academy content",
          ui_config: %{"has_academy" => false}
        })

      conn = get(conn, "/api/glossary/academy")

      assert %{"terms" => terms} = json_response(conn, 200)

      # Should not include the no-academy term
      refute Enum.any?(terms, fn term -> term["slug"] == "no_academy_term" end)

      # Cleanup
      GlossaryContext.delete_glossary_term(no_academy_term)
    end
  end

  describe "GET /api/glossary/labs" do
    test "returns only terms with labs integration", %{conn: conn} do
      conn = get(conn, "/api/glossary/labs")

      assert %{"terms" => terms} = json_response(conn, 200)

      Enum.each(terms, fn term ->
        assert term["ui_config"]["has_labs"] == true
      end)
    end

    test "excludes terms without labs integration", %{conn: conn} do
      # Create a term without labs content
      {:ok, no_labs_term} =
        GlossaryContext.create_glossary_term(%{
          slug: "no_labs_term",
          title: "No Labs Term",
          definition: "A term without labs content",
          ui_config: %{"has_academy" => true, "has_labs" => false}
        })

      conn = get(conn, "/api/glossary/labs")

      assert %{"terms" => terms} = json_response(conn, 200)

      # Should not include the no-labs term
      refute Enum.any?(terms, fn term -> term["slug"] == "no_labs_term" end)

      # Cleanup
      GlossaryContext.delete_glossary_term(no_labs_term)
    end
  end

  describe "response format validation" do
    test "index response follows expected schema", %{conn: conn} do
      conn = get(conn, "/api/glossary")
      response = json_response(conn, 200)

      # Root level
      assert Map.has_key?(response, "terms")
      assert Map.has_key?(response, "count")
      assert is_list(response["terms"])
      assert is_integer(response["count"])

      # Term summary format
      if length(response["terms"]) > 0 do
        term = hd(response["terms"])

        summary_fields = [
          "id",
          "slug",
          "title",
          "domain",
          "complexity_level",
          "ui_config",
          "tags",
          "inserted_at",
          "updated_at"
        ]

        Enum.each(summary_fields, fn field ->
          assert Map.has_key?(term, field), "Missing summary field: #{field}"
        end)

        # Should NOT include full definition in summary
        refute Map.has_key?(term, "definition")
      end
    end

    test "show response follows expected schema", %{conn: conn} do
      conn = get(conn, "/api/glossary/bifurcation")
      response = json_response(conn, 200)

      # Root level
      assert Map.has_key?(response, "term")
      term = response["term"]

      # Full term detail format
      detail_fields = [
        "id",
        "slug",
        "title",
        "definition",
        "domain",
        "complexity_level",
        "ui_config",
        "tags",
        "related_terms",
        "academy_available",
        "labs_available",
        "labs_api_endpoint",
        "inserted_at",
        "updated_at"
      ]

      Enum.each(detail_fields, fn field ->
        assert Map.has_key?(term, field), "Missing detail field: #{field}"
      end)

      # Verify computed fields
      assert is_boolean(term["academy_available"])
      assert is_boolean(term["labs_available"])
      # labs_api_endpoint can be string or null
    end

    test "error response follows expected schema", %{conn: conn} do
      conn = get(conn, "/api/glossary/nonexistent")
      response = json_response(conn, 404)

      assert Map.has_key?(response, "error")
      assert Map.has_key?(response, "slug")
      assert is_binary(response["error"])
      assert response["slug"] == "nonexistent"
    end
  end

  describe "performance and edge cases" do
    test "handles large result sets efficiently", %{conn: conn} do
      # Create many test terms for performance testing
      terms_to_create =
        for i <- 1..100 do
          %{
            slug: "perf_test_#{i}",
            title: "Performance Test #{i}",
            definition: "Test term for performance testing",
            domain: "testing",
            complexity_level: "beginner",
            ui_config: %{"has_academy" => rem(i, 2) == 0}
          }
        end

      created_terms =
        Enum.map(terms_to_create, fn attrs ->
          {:ok, term} = GlossaryContext.create_glossary_term(attrs)
          term
        end)

      # Test performance
      start_time = System.monotonic_time(:microsecond)
      conn = get(conn, "/api/glossary?domain=testing")
      end_time = System.monotonic_time(:microsecond)

      duration = end_time - start_time
      # Should complete within 1 second
      assert duration < 1_000_000

      assert %{"terms" => terms, "count" => count} = json_response(conn, 200)
      assert count == 100
      assert length(terms) == 100

      # Cleanup
      Enum.each(created_terms, &GlossaryContext.delete_glossary_term/1)
    end

    test "handles special characters in search", %{conn: conn} do
      special_searches = [
        "risk%20scoring",
        "risk+scoring",
        "risk&scoring",
        "risk#scoring",
        "risk@scoring"
      ]

      Enum.each(special_searches, fn search ->
        conn = get(conn, "/api/glossary?search=#{URI.encode(search)}")
        assert %{"terms" => terms} = json_response(conn, 200)
        assert is_list(terms)
      end)
    end

    test "handles concurrent requests", %{conn: conn} do
      # Test concurrent API calls
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            test_conn = get(conn, "/api/glossary")
            json_response(test_conn, 200)
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert length(results) == 10

      # All should succeed
      Enum.each(results, fn response ->
        assert Map.has_key?(response, "terms")
        assert Map.has_key?(response, "count")
      end)
    end
  end

  describe "parameter validation" do
    test "validates boolean parameters", %{conn: conn} do
      # Test valid boolean values
      valid_booleans = ["true", "false"]

      Enum.each(valid_booleans, fn bool_val ->
        conn = get(conn, "/api/glossary?has_academy=#{bool_val}")
        assert %{"terms" => terms} = json_response(conn, 200)
        assert is_list(terms)
      end)
    end

    test "handles invalid boolean parameters", %{conn: conn} do
      # Invalid boolean values should be ignored (treated as nil)
      invalid_booleans = ["yes", "no", "1", "0", "invalid"]

      Enum.each(invalid_booleans, fn bool_val ->
        conn = get(conn, "/api/glossary?has_academy=#{bool_val}")
        assert %{"terms" => terms} = json_response(conn, 200)
        assert is_list(terms)
      end)
    end

    test "validates complexity level values", %{conn: conn} do
      valid_levels = ["beginner", "intermediate", "advanced", "expert"]

      Enum.each(valid_levels, fn level ->
        conn = get(conn, "/api/glossary?complexity_level=#{level}")
        assert %{"terms" => terms} = json_response(conn, 200)
        assert is_list(terms)
      end)
    end
  end
end
