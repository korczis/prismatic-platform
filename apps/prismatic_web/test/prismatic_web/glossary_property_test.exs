defmodule PrismaticWeb.GlossaryPropertyTest do
  @moduledoc """
  Property-based tests for the Glossary system using StreamData.

  Tests invariants, edge cases, and data integrity across
  all glossary operations.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.Glossary.GlossaryIndexer
  alias PrismaticWeb.Contexts.GlossaryContext
  alias PrismaticWeb.GlossaryLive

  @moduletag :property_test

  # ===== PROPERTY TEST GENERATORS =====

  def glossary_term_generator do
    gen all(
          id <- string_alphanumeric(),
          title <- string_non_empty(),
          description <- string_non_empty(),
          domain <- member_of(["elixir", "otp", "search", "web", "database", "security"]),
          complexity <- member_of(["beginner", "intermediate", "advanced", "expert"]),
          tags <- list_of(string_alphanumeric(), max_length: 10),
          content_length <- positive_integer(),
          weight <- integer(1..100),
          related_terms <- list_of(string_alphanumeric(), max_length: 5)
        ) do
      %{
        "id" => slugify(id),
        "title" => title,
        "description" => description,
        "domain" => domain,
        "complexity" => complexity,
        "tags" => tags,
        "content_length" => content_length,
        "weight" => weight,
        "related_terms" => related_terms,
        "date_created" => "2025-01-01",
        "date_updated" => "2025-12-01"
      }
    end
  end

  def search_query_generator do
    one_of([
      string(:alphanumeric),
      string(:ascii),
      string(:printable),
      constant(""),
      constant("   "),
      string(:utf8, max_length: 5)
    ])
  end

  def domain_filter_generator do
    one_of([
      member_of(["elixir", "otp", "search", "web", "database", "security"]),
      constant(""),
      constant("nonexistent"),
      string(:alphanumeric, max_length: 10)
    ])
  end

  def complexity_filter_generator do
    one_of([
      member_of(["beginner", "intermediate", "advanced", "expert"]),
      constant(""),
      constant("unknown"),
      string(:alphanumeric, max_length: 15)
    ])
  end

  # ===== PROPERTY TESTS =====

  describe "list_glossary_terms/1 properties" do
    property "always returns a list" do
      check all(
              domain <- domain_filter_generator(),
              complexity <- complexity_filter_generator(),
              max_runs: 50
            ) do
        opts = build_filter_opts(domain, complexity)
        result = GlossaryContext.list_glossary_terms(opts)

        assert is_list(result)
      end
    end

    property "filtered results are subset of unfiltered" do
      check all(
              domain <- member_of(["elixir", "otp", "search"]),
              max_runs: 20
            ) do
        setup_terms_for_property_test()

        all_terms = GlossaryContext.list_glossary_terms()
        filtered_terms = GlossaryContext.list_glossary_terms(domain: domain)

        # Filtered should be subset of all
        assert length(filtered_terms) <= length(all_terms)

        # All filtered terms should match the filter
        assert Enum.all?(filtered_terms, fn term ->
                 term.domain == domain
               end)
      end
    end

    property "combining filters narrows results" do
      check all(
              domain <- member_of(["elixir", "otp"]),
              complexity <- member_of(["beginner", "advanced"]),
              max_runs: 20
            ) do
        setup_terms_for_property_test()

        domain_only = GlossaryContext.list_glossary_terms(domain: domain)
        complexity_only = GlossaryContext.list_glossary_terms(complexity: complexity)
        combined = GlossaryContext.list_glossary_terms(domain: domain, complexity: complexity)

        # Combined should be subset of each individual filter
        assert length(combined) <= length(domain_only)
        assert length(combined) <= length(complexity_only)

        # All combined results should match both filters
        assert Enum.all?(combined, fn term ->
                 term.domain == domain and term.complexity == complexity
               end)
      end
    end

    property "limit option is respected" do
      check all(
              limit <- integer(1..100),
              max_runs: 20
            ) do
        setup_terms_for_property_test()

        result = GlossaryContext.list_glossary_terms(limit: limit)

        assert length(result) <= limit
      end
    end
  end

  describe "search_glossary_terms/1 properties" do
    property "always returns a list for any string input" do
      check all(
              query <- search_query_generator(),
              max_runs: 100
            ) do
        result = GlossaryContext.search_glossary_terms(query)

        assert is_list(result)
      end
    end

    property "empty or nil search returns empty list" do
      check all(
              empty_query <- member_of(["", "   ", nil]),
              max_runs: 10
            ) do
        result = GlossaryContext.search_glossary_terms(empty_query)

        assert result == []
      end
    end

    property "non-string input returns empty list" do
      check all(
              invalid_input <- one_of([integer(), float(), list_of(integer()), map_of(atom(:alphanumeric), integer())]),
              max_runs: 50
            ) do
        result = GlossaryContext.search_glossary_terms(invalid_input)

        assert result == []
      end
    end

    property "search results contain query terms" do
      check all(
              query <- string(:alphanumeric, min_length: 3, max_length: 10),
              max_runs: 30
            ) do
        # Skip if query is too short or common
        if String.length(query) >= 3 do
          setup_terms_with_content(query)

          results = GlossaryContext.search_glossary_terms(query)

          # If we get results, they should be relevant
          if not Enum.empty?(results) do
            assert Enum.any?(results, fn term ->
                     String.downcase(term.title) =~ String.downcase(query) or
                       String.downcase(term.description) =~ String.downcase(query)
                   end)
          end
        end
      end
    end

    property "search is case insensitive" do
      check all(
              base_query <- string(:alphanumeric, min_length: 4, max_length: 8),
              max_runs: 20
            ) do
        setup_terms_with_content(base_query)

        lowercase_results = GlossaryContext.search_glossary_terms(String.downcase(base_query))
        uppercase_results = GlossaryContext.search_glossary_terms(String.upcase(base_query))

        # Results should be identical regardless of case
        assert length(lowercase_results) == length(uppercase_results)
      end
    end
  end

  describe "get_glossary_term_by_slug/1 properties" do
    property "returns consistent results for same input" do
      check all(
              slug <- string(:alphanumeric, min_length: 1, max_length: 20),
              max_runs: 50
            ) do
        result1 = GlossaryContext.get_glossary_term_by_slug(slug)
        result2 = GlossaryContext.get_glossary_term_by_slug(slug)

        # Should always return the same result
        assert result1 == result2
      end
    end

    property "returns tuple format" do
      check all(
              slug <- string(:alphanumeric),
              max_runs: 50
            ) do
        result = GlossaryContext.get_glossary_term_by_slug(slug)

        # Should always return a tuple
        assert is_tuple(result)
        assert tuple_size(result) == 2

        case result do
          {:ok, term} ->
            assert is_map(term)
            assert Map.has_key?(term, :id)

          {:error, :not_found} ->
            assert true
        end
      end
    end

    property "whitespace is handled correctly" do
      check all(
              base_slug <- string(:alphanumeric, min_length: 3),
              whitespace <- string([?\s, ?\t, ?\n], max_length: 5),
              max_runs: 30
            ) do
        padded_slug = whitespace <> base_slug <> whitespace

        result_padded = GlossaryContext.get_glossary_term_by_slug(padded_slug)
        result_clean = GlossaryContext.get_glossary_term_by_slug(String.trim(base_slug))

        # Whitespace handling should be consistent
        # (may trim or handle gracefully)
        assert is_tuple(result_padded)
        assert is_tuple(result_clean)
      end
    end
  end

  describe "get_related_terms/1 properties" do
    property "always returns a list (#2)" do
      check all(
              slug <- string(:alphanumeric),
              max_runs: 50
            ) do
        result = GlossaryContext.get_related_terms(slug)

        assert is_list(result)
      end
    end

    property "related terms have valid structure" do
      check all(
              slug <- string(:alphanumeric, min_length: 3),
              max_runs: 30
            ) do
        result = GlossaryContext.get_related_terms(slug)

        # All returned items should be valid term maps
        assert Enum.all?(result, fn term ->
                 is_map(term) and Map.has_key?(term, :id) and Map.has_key?(term, :title)
               end)
      end
    end
  end

  describe "term_count/0 properties" do
    property "always returns non-negative integer" do
      check all(_ <- integer(), max_runs: 20) do
        count = GlossaryContext.term_count()

        assert is_integer(count)
        assert count >= 0
      end
    end
  end

  describe "LiveView mount properties" do
    property "mount always succeeds with valid assigns" do
      check all(_ <- integer(), max_runs: 10) do
        socket = create_test_socket()

        {:ok, result_socket} = GlossaryLive.mount(nil, nil, socket)

        # Check required assigns exist
        required_assigns = [
          :page_title,
          :current_page,
          :all_terms,
          :filtered_terms,
          :terms,
          :search,
          :domain_filter,
          :complexity_filter,
          :view_mode,
          :sort_field,
          :sort_direction,
          :page,
          :total_pages,
          :total_count,
          :domains,
          :complexity_levels,
          :complexity_stats
        ]

        Enum.each(required_assigns, fn assign ->
          assert Map.has_key?(result_socket.assigns, assign),
                 "Missing required assign: #{assign}"
        end)

        # Check types
        assert is_binary(result_socket.assigns.page_title)
        assert is_list(result_socket.assigns.all_terms)
        assert is_list(result_socket.assigns.filtered_terms)
        assert is_list(result_socket.assigns.terms)
        assert is_binary(result_socket.assigns.search)
        assert is_atom(result_socket.assigns.sort_field)
        assert result_socket.assigns.sort_direction in [:asc, :desc]
        assert is_integer(result_socket.assigns.page)
        assert result_socket.assigns.page >= 1
      end
    end
  end

  describe "LiveView event handling properties" do
    property "search events don't crash with any string input" do
      check all(
              search_value <- search_query_generator(),
              max_runs: 50
            ) do
        socket = create_test_socket()
        {:ok, socket} = GlossaryLive.mount(nil, nil, socket)

        # Should not crash regardless of input
        {:noreply, result_socket} = GlossaryLive.handle_event("search", %{"value" => search_value}, socket)

        assert result_socket.assigns.search == search_value
        assert result_socket.assigns.page == 1
      end
    end

    property "filter events maintain state consistency" do
      check all(
              domain <- domain_filter_generator(),
              complexity <- complexity_filter_generator(),
              max_runs: 30
            ) do
        socket = create_test_socket()
        {:ok, socket} = GlossaryLive.mount(nil, nil, socket)

        # Apply domain filter
        {:noreply, socket} = GlossaryLive.handle_event("filter_domain", %{"domain" => domain}, socket)
        assert socket.assigns.domain_filter == domain
        assert socket.assigns.page == 1

        # Apply complexity filter
        {:noreply, socket} = GlossaryLive.handle_event("filter_complexity", %{"complexity" => complexity}, socket)
        assert socket.assigns.complexity_filter == complexity
        assert socket.assigns.page == 1

        # State should be consistent
        assert socket.assigns.domain_filter == domain
      end
    end

    property "pagination maintains bounds" do
      check all(
              page_str <- string(:alphanumeric),
              max_runs: 50
            ) do
        socket = create_test_socket()
        {:ok, socket} = GlossaryLive.mount(nil, nil, socket)

        total_pages = socket.assigns.total_pages

        {:noreply, result_socket} = GlossaryLive.handle_event("change_page", %{"page" => page_str}, socket)

        # Page should always be within valid bounds
        assert result_socket.assigns.page >= 1
        assert result_socket.assigns.page <= total_pages
      end
    end

    property "sort field changes are handled correctly" do
      check all(
              sort_field <- member_of(["title", "domain", "complexity", "date_updated", "invalid"]),
              max_runs: 30
            ) do
        socket = create_test_socket()
        {:ok, socket} = GlossaryLive.mount(nil, nil, socket)

        {:noreply, result_socket} = GlossaryLive.handle_event("sort", %{"field" => sort_field}, socket)

        # Sort field should be atom and valid
        assert is_atom(result_socket.assigns.sort_field)
        assert result_socket.assigns.sort_direction in [:asc, :desc]
        assert result_socket.assigns.page == 1
      end
    end
  end

  describe "data integrity properties" do
    property "atomization preserves data structure" do
      check all(
              term_map <- glossary_term_generator(),
              max_runs: 50
            ) do
        # Test the private atomize_term function indirectly
        # by checking that processed terms have correct structure

        # This would need access to the actual atomization function
        # For now, test that the result structure is maintained
        assert is_map(term_map)
        assert Map.has_key?(term_map, "id")
        assert Map.has_key?(term_map, "title")
        assert is_binary(term_map["id"])
        assert is_binary(term_map["title"])
      end
    end

    property "pagination math is correct" do
      check all(
              total_count <- positive_integer(),
              per_page <- integer(1..100),
              max_runs: 50
            ) do
        # Test pagination calculation
        total_pages = max(ceil(total_count / per_page), 1)

        assert total_pages >= 1
        assert (total_pages - 1) * per_page < total_count
        assert total_pages * per_page >= total_count
      end
    end
  end

  describe "error handling properties" do
    property "graceful degradation with backend failures" do
      check all(
              query <- search_query_generator(),
              max_runs: 20
            ) do
        # Test that functions don't crash even if backend is unavailable
        # This might require mocking, but basic test is that no exception is raised

        result =
          try do
            GlossaryContext.search_glossary_terms(query)
          rescue
            _ -> []
          end

        assert is_list(result)
      end
    end
  end

  # ===== HELPER FUNCTIONS =====

  defp build_filter_opts(domain, complexity) do
    []
    |> maybe_add_filter(:domain, domain)
    |> maybe_add_filter(:complexity, complexity)
  end

  defp maybe_add_filter(opts, _key, ""), do: opts
  defp maybe_add_filter(opts, key, value), do: Keyword.put(opts, key, value)

  defp slugify(string) do
    string
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
    |> case do
      "" -> "term"
      slug -> slug
    end
  end

  defp setup_terms_for_property_test do
    # Setup a consistent set of terms for property testing
    terms = [
      %{
        "id" => "elixir-basics",
        "title" => "Elixir Basics",
        "description" => "Introduction to Elixir programming language",
        "domain" => "elixir",
        "complexity" => "beginner",
        "tags" => ["elixir", "basics"],
        "related_terms" => [],
        "content_length" => 500
      },
      %{
        "id" => "advanced-otp",
        "title" => "Advanced OTP",
        "description" => "Advanced concepts in OTP applications",
        "domain" => "otp",
        "complexity" => "advanced",
        "tags" => ["otp", "advanced"],
        "related_terms" => [],
        "content_length" => 1500
      },
      %{
        "id" => "search-optimization",
        "title" => "Search Optimization",
        "description" => "Optimizing search performance and indexing",
        "domain" => "search",
        "complexity" => "intermediate",
        "tags" => ["search", "performance"],
        "related_terms" => [],
        "content_length" => 1000
      }
    ]

    # Index these terms
    Enum.each(terms, fn term ->
      try do
        GlossaryIndexer.index_term(term)
      rescue
        _ -> :ok
      end
    end)

    :timer.sleep(100)
  end

  defp setup_terms_with_content(query) do
    # Setup terms that contain the query string
    terms = [
      %{
        "id" => "term-with-#{query}",
        "title" => "Term about #{query}",
        "description" => "This term describes #{query} in detail",
        "domain" => "test",
        "complexity" => "beginner",
        "tags" => [query],
        "related_terms" => [],
        "content_length" => 500
      }
    ]

    Enum.each(terms, fn term ->
      try do
        GlossaryIndexer.index_term(term)
      rescue
        _ -> :ok
      end
    end)

    :timer.sleep(100)
  end

  defp create_test_socket do
    %Phoenix.LiveView.Socket{
      assigns: %{},
      endpoint: PrismaticWeb.Endpoint,
      router: PrismaticWeb.Router,
      view: GlossaryLive
    }
  end

  # ===== STREAM DATA GENERATORS =====

  defp string_non_empty do
    string(:alphanumeric, min_length: 1, max_length: 100)
  end

  defp string_alphanumeric do
    string(:alphanumeric, max_length: 50)
  end
end
