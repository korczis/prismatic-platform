defmodule PrismaticWeb.Contexts.GlossaryContextTest do
  @moduledoc """
  Comprehensive tests for the Meilisearch-backed GlossaryContext.

  Tests all public functions:
  - list_glossary_terms/1 (with domain/complexity filters)
  - get_glossary_term!/1
  - get_glossary_term_by_slug/1
  - search_glossary_terms/1
  - get_related_terms/1
  - get_terms_by_domain/1
  - seed_glossary_terms/0
  - term_count/0

  These tests exercise the context layer which delegates to
  Prismatic.Glossary.GlossaryIndexer (Meilisearch). Tests handle
  the case where Meilisearch may not be running.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.GlossaryContext

  # ---------------------------------------------------------------------------
  # list_glossary_terms/1
  # ---------------------------------------------------------------------------

  describe "list_glossary_terms/1" do
    test "returns a list with no options" do
      result = GlossaryContext.list_glossary_terms()

      assert is_list(result)
    end

    test "returns a list with domain filter" do
      result = GlossaryContext.list_glossary_terms(domain: "security")

      assert is_list(result)

      Enum.each(result, fn term ->
        assert is_map(term)
        assert Map.has_key?(term, :id)
        assert Map.has_key?(term, :title)
      end)
    end

    test "returns a list with complexity filter" do
      result = GlossaryContext.list_glossary_terms(complexity: "intermediate")

      assert is_list(result)
    end

    test "returns a list with combined filters" do
      result = GlossaryContext.list_glossary_terms(domain: "elixir", complexity: "beginner")

      assert is_list(result)
    end

    test "returns empty list when no terms match filters" do
      result = GlossaryContext.list_glossary_terms(domain: "nonexistent_domain_#{System.unique_integer([:positive])}")

      assert result == []
    end

    test "all returned terms have atom keys" do
      terms = GlossaryContext.list_glossary_terms()

      Enum.each(terms, fn term ->
        assert is_map(term)

        if map_size(term) > 0 do
          assert Map.has_key?(term, :id)
          assert Map.has_key?(term, :title)
          assert Map.has_key?(term, :description)
          assert Map.has_key?(term, :domain)
          assert Map.has_key?(term, :complexity)
          assert Map.has_key?(term, :tags)
          assert Map.has_key?(term, :related_terms)
          assert Map.has_key?(term, :beam_related)
          assert Map.has_key?(term, :security_relevant)
          assert Map.has_key?(term, :content_length)
        end
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # get_glossary_term!/1
  # ---------------------------------------------------------------------------

  describe "get_glossary_term!/1" do
    test "raises for nonexistent id" do
      assert_raise RuntimeError, ~r/Glossary term not found/, fn ->
        GlossaryContext.get_glossary_term!("nonexistent-id-#{System.unique_integer([:positive])}")
      end
    end

    test "returns a term map for existing id (if terms are indexed)" do
      terms = GlossaryContext.list_glossary_terms()

      if length(terms) > 0 do
        first = hd(terms)
        result = GlossaryContext.get_glossary_term!(first.id)

        assert is_map(result)
        assert result.id == first.id
        assert Map.has_key?(result, :title)
        assert Map.has_key?(result, :description)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # get_glossary_term_by_slug/1
  # ---------------------------------------------------------------------------

  describe "get_glossary_term_by_slug/1" do
    test "returns {:error, :not_found} for nonexistent slug" do
      assert {:error, :not_found} =
               GlossaryContext.get_glossary_term_by_slug(
                 "nonexistent-slug-#{System.unique_integer([:positive])}"
               )
    end

    test "returns {:ok, term} for existing slug (if terms are indexed)" do
      terms = GlossaryContext.list_glossary_terms()

      if length(terms) > 0 do
        first = hd(terms)

        assert {:ok, term} = GlossaryContext.get_glossary_term_by_slug(first.id)
        assert term.id == first.id
        assert Map.has_key?(term, :title)
      end
    end

    test "returned term has atom keys" do
      terms = GlossaryContext.list_glossary_terms()

      if length(terms) > 0 do
        {:ok, term} = GlossaryContext.get_glossary_term_by_slug(hd(terms).id)

        assert Map.has_key?(term, :id)
        assert Map.has_key?(term, :title)
        assert Map.has_key?(term, :description)
        assert Map.has_key?(term, :content)
        assert Map.has_key?(term, :category)
        assert Map.has_key?(term, :domain)
        assert Map.has_key?(term, :complexity)
        assert Map.has_key?(term, :stability)
        assert Map.has_key?(term, :tags)
        assert Map.has_key?(term, :related_terms)
        assert Map.has_key?(term, :weight)
        assert Map.has_key?(term, :date_created)
        assert Map.has_key?(term, :date_updated)
        assert Map.has_key?(term, :beam_related)
        assert Map.has_key?(term, :security_relevant)
        assert Map.has_key?(term, :content_length)
        assert Map.has_key?(term, :indexed_at)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # search_glossary_terms/1
  # ---------------------------------------------------------------------------

  describe "search_glossary_terms/1" do
    test "returns a list for valid search text" do
      result = GlossaryContext.search_glossary_terms("test")

      assert is_list(result)
    end

    test "returns empty list for empty string" do
      result = GlossaryContext.search_glossary_terms("")

      assert result == []
    end

    test "returns empty list for nil" do
      result = GlossaryContext.search_glossary_terms(nil)

      assert result == []
    end

    test "returns empty list for non-string input" do
      result = GlossaryContext.search_glossary_terms(123)

      assert result == []
    end

    test "handles special characters gracefully" do
      special_searches = ["risk@analysis", "data-mining", "test+search", "query&param"]

      Enum.each(special_searches, fn search ->
        result = GlossaryContext.search_glossary_terms(search)
        assert is_list(result)
      end)
    end

    test "search results have atom keys" do
      results = GlossaryContext.search_glossary_terms("model")

      Enum.each(results, fn term ->
        assert is_map(term)

        if map_size(term) > 0 do
          assert Map.has_key?(term, :id)
          assert Map.has_key?(term, :title)
        end
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # get_related_terms/1
  # ---------------------------------------------------------------------------

  describe "get_related_terms/1" do
    test "returns empty list for nonexistent term" do
      result = GlossaryContext.get_related_terms("nonexistent-#{System.unique_integer([:positive])}")

      assert result == []
    end

    test "returns a list for existing term (if indexed)" do
      terms = GlossaryContext.list_glossary_terms()

      if length(terms) > 0 do
        first = hd(terms)
        result = GlossaryContext.get_related_terms(first.id)

        assert is_list(result)
      end
    end

    test "returned related terms have atom keys" do
      terms = GlossaryContext.list_glossary_terms()

      term_with_relations =
        Enum.find(terms, fn t ->
          is_list(t.related_terms) and length(t.related_terms) > 0
        end)

      if term_with_relations do
        related = GlossaryContext.get_related_terms(term_with_relations.id)

        Enum.each(related, fn term ->
          assert Map.has_key?(term, :id)
          assert Map.has_key?(term, :title)
        end)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # get_terms_by_domain/1
  # ---------------------------------------------------------------------------

  describe "get_terms_by_domain/1" do
    test "returns a list for valid domain" do
      result = GlossaryContext.get_terms_by_domain("security")

      assert is_list(result)
    end

    test "returns empty list for nonexistent domain" do
      result = GlossaryContext.get_terms_by_domain("nonexistent_domain_#{System.unique_integer([:positive])}")

      assert result == []
    end

    test "all returned terms belong to requested domain (if any)" do
      terms = GlossaryContext.list_glossary_terms()

      # Find a domain that has terms
      domains =
        terms
        |> Enum.map(& &1.domain)
        |> Enum.reject(&(&1 == "" or is_nil(&1)))
        |> Enum.uniq()

      if length(domains) > 0 do
        test_domain = hd(domains)
        result = GlossaryContext.get_terms_by_domain(test_domain)

        Enum.each(result, fn term ->
          assert term.domain == test_domain
        end)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # seed_glossary_terms/0
  # ---------------------------------------------------------------------------

  describe "seed_glossary_terms/0" do
    @tag :meilisearch
    test "returns :ok" do
      result = GlossaryContext.seed_glossary_terms()

      assert result == :ok
    end
  end

  # ---------------------------------------------------------------------------
  # term_count/0
  # ---------------------------------------------------------------------------

  describe "term_count/0" do
    test "returns a non-negative integer" do
      count = GlossaryContext.term_count()

      assert is_integer(count)
      assert count >= 0
    end
  end
end
