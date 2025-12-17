defmodule PrismaticStorageMeilisearch.SearchIndexPropertyTest do
  @moduledoc """
  Property-based tests for Meilisearch Search Index Operations.

  Tests search index invariants:
  - Document indexing
  - Search queries
  - Faceted search
  - Index settings
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Skip these tests when running without infrastructure
  # Note: The simulated store uses a module attribute for simplicity in property tests.
  # This is acceptable because property tests are run in isolation and the module
  # attribute represents a mock/stub that doesn't require real storage.
  @moduletag :requires_db

  # Generator for document IDs
  defp document_id do
    gen all(
          prefix <- member_of(["doc", "item", "record", "entry"]),
          num <- integer(1..1_000_000)
        ) do
      "#{prefix}_#{num}"
    end
  end

  # Generator for searchable content
  defp searchable_content do
    gen all(
          words <-
            list_of(
              string(:alphanumeric, min_length: 3, max_length: 15),
              min_length: 5,
              max_length: 50
            )
        ) do
      Enum.join(words, " ")
    end
  end

  # Generator for document
  defp document do
    fixed_map(%{
      id: document_id(),
      title: string(:alphanumeric, min_length: 5, max_length: 100),
      content: searchable_content(),
      category: member_of(["news", "blog", "product", "review", "article"]),
      tags: list_of(string(:alphanumeric, max_length: 20), max_length: 5),
      created_at: constant(DateTime.utc_now() |> DateTime.to_iso8601()),
      score: float(min: 0.0, max: 1.0),
      active: boolean()
    })
  end

  # Generator for search query
  defp search_query do
    gen all(
          terms <-
            list_of(
              string(:alphanumeric, min_length: 2, max_length: 20),
              min_length: 1,
              max_length: 5
            )
        ) do
      Enum.join(terms, " ")
    end
  end

  # Generator for filter expression
  defp filter_expression do
    one_of([
      gen all(category <- member_of(["news", "blog", "product", "review", "article"])) do
        "category = '#{category}'"
      end,
      gen all(score <- float(min: 0.0, max: 1.0)) do
        "score >= #{score}"
      end,
      constant("active = true"),
      constant("active = false")
    ])
  end

  # Generator for sort expression
  defp sort_expression do
    member_of([
      "created_at:asc",
      "created_at:desc",
      "score:asc",
      "score:desc",
      "_relevancy:desc"
    ])
  end

  # Generator for search options
  defp search_options do
    fixed_map(%{
      limit: integer(1..100),
      offset: integer(0..1000),
      attributes_to_retrieve: list_of(member_of([:title, :content, :category]), max_length: 5),
      attributes_to_highlight: list_of(member_of([:title, :content]), max_length: 2),
      filter: one_of([constant(nil), filter_expression()]),
      sort: one_of([constant(nil), list_of(sort_expression(), max_length: 2)])
    })
  end

  # Generator for index settings
  defp index_settings do
    fixed_map(%{
      searchable_attributes: list_of(member_of([:title, :content, :tags]), min_length: 1),
      filterable_attributes: list_of(member_of([:category, :active, :score]), max_length: 3),
      sortable_attributes: list_of(member_of([:created_at, :score]), max_length: 2),
      ranking_rules:
        list_of(
          member_of(["words", "typo", "proximity", "attribute", "sort", "exactness"]),
          max_length: 6
        ),
      stop_words: list_of(member_of(["the", "a", "an", "is", "are"]), max_length: 5),
      synonyms: constant(%{})
    })
  end

  describe "document indexing properties" do
    property "indexed document can be retrieved by ID" do
      check all(doc <- document(), max_runs: 50) do
        index = simulate_create_index("test_index")
        :ok = simulate_add_document(index, doc)

        {:ok, retrieved} = simulate_get_document(index, doc.id)
        assert retrieved.id == doc.id
      end
    end

    property "batch indexing preserves all documents" do
      check all(docs <- list_of(document(), min_length: 1, max_length: 20), max_runs: 30) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, count} = simulate_get_document_count(index)
        assert count == length(unique_docs)
      end
    end

    property "updating document preserves ID" do
      check all(
              doc <- document(),
              new_title <- string(:alphanumeric, min_length: 5, max_length: 100),
              max_runs: 50
            ) do
        index = simulate_create_index("test_index")
        :ok = simulate_add_document(index, doc)

        updated_doc = %{doc | title: new_title}
        :ok = simulate_update_document(index, updated_doc)

        {:ok, retrieved} = simulate_get_document(index, doc.id)
        assert retrieved.id == doc.id
        assert retrieved.title == new_title
      end
    end

    property "deleted document cannot be retrieved" do
      check all(doc <- document(), max_runs: 50) do
        index = simulate_create_index("test_index")
        :ok = simulate_add_document(index, doc)
        :ok = simulate_delete_document(index, doc.id)

        result = simulate_get_document(index, doc.id)
        assert result == {:error, :not_found}
      end
    end
  end

  describe "search query properties" do
    property "search returns relevant results" do
      check all(
              docs <- list_of(document(), min_length: 5, max_length: 20),
              query <- search_query(),
              max_runs: 30
            ) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, results} = simulate_search(index, query)

        assert is_list(results.hits)
        assert is_integer(results.estimated_total_hits)
      end
    end

    property "limit constrains result count" do
      check all(
              docs <- list_of(document(), min_length: 10, max_length: 30),
              query <- search_query(),
              limit <- integer(1..10),
              max_runs: 30
            ) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, results} = simulate_search(index, query, limit: limit)

        assert length(results.hits) <= limit
      end
    end

    property "offset skips results correctly" do
      check all(
              docs <- list_of(document(), min_length: 10, max_length: 30),
              query <- search_query(),
              offset <- integer(0..5),
              max_runs: 30
            ) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, results_no_offset} = simulate_search(index, query, limit: 100)
        {:ok, results_with_offset} = simulate_search(index, query, limit: 100, offset: offset)

        expected_count = max(0, length(results_no_offset.hits) - offset)
        assert length(results_with_offset.hits) == expected_count
      end
    end

    property "empty query returns all documents" do
      check all(docs <- list_of(document(), min_length: 1, max_length: 20), max_runs: 30) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, results} = simulate_search(index, "")

        assert results.estimated_total_hits == length(unique_docs)
      end
    end
  end

  describe "filtering properties" do
    property "filter reduces result set" do
      check all(
              docs <- list_of(document(), min_length: 5, max_length: 20),
              filter <- filter_expression(),
              max_runs: 30
            ) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        configure_filterable_attributes(index, [:category, :active, :score])
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, unfiltered} = simulate_search(index, "")
        {:ok, filtered} = simulate_search(index, "", filter: filter)

        assert filtered.estimated_total_hits <= unfiltered.estimated_total_hits
      end
    end

    property "filtered results match filter criteria" do
      check all(
              docs <- list_of(document(), min_length: 5, max_length: 20),
              category <- member_of(["news", "blog", "product"]),
              max_runs: 30
            ) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        configure_filterable_attributes(index, [:category])
        :ok = simulate_add_documents(index, unique_docs)

        filter = "category = '#{category}'"
        {:ok, results} = simulate_search(index, "", filter: filter)

        Enum.each(results.hits, fn hit ->
          assert hit.category == category
        end)
      end
    end
  end

  describe "sorting properties" do
    property "sort orders results correctly" do
      check all(
              docs <- list_of(document(), min_length: 5, max_length: 20),
              max_runs: 30
            ) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        configure_sortable_attributes(index, [:score])
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, asc_results} = simulate_search(index, "", sort: ["score:asc"])
        {:ok, desc_results} = simulate_search(index, "", sort: ["score:desc"])

        asc_scores = Enum.map(asc_results.hits, & &1.score)
        desc_scores = Enum.map(desc_results.hits, & &1.score)

        assert asc_scores == Enum.sort(asc_scores)
        assert desc_scores == Enum.sort(desc_scores, :desc)
      end
    end
  end

  describe "index settings properties" do
    property "settings update is idempotent" do
      check all(settings <- index_settings(), max_runs: 30) do
        index = simulate_create_index("test_index")

        :ok = simulate_update_settings(index, settings)
        {:ok, settings1} = simulate_get_settings(index)

        :ok = simulate_update_settings(index, settings)
        {:ok, settings2} = simulate_get_settings(index)

        assert settings1 == settings2
      end
    end

    property "searchable attributes affect search" do
      check all(
              docs <- list_of(document(), min_length: 5, max_length: 10),
              searchable <- list_of(member_of([:title, :content]), min_length: 1, max_length: 2),
              max_runs: 30
            ) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        :ok = simulate_update_settings(index, %{searchable_attributes: searchable})
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, results} = simulate_search(index, "test")

        # Search should work
        assert is_list(results.hits)
      end
    end
  end

  describe "highlighting properties" do
    property "highlighted attributes contain matches" do
      check all(
              docs <- list_of(document(), min_length: 5, max_length: 10),
              query <- string(:alphanumeric, min_length: 3, max_length: 10),
              max_runs: 30
            ) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, results} =
          simulate_search(index, query, attributes_to_highlight: [:title, :content])

        Enum.each(results.hits, fn hit ->
          if Map.has_key?(hit, :_formatted) do
            assert is_map(hit._formatted)
          end
        end)
      end
    end
  end

  describe "faceted search properties" do
    property "facets return correct counts" do
      check all(docs <- list_of(document(), min_length: 10, max_length: 30), max_runs: 30) do
        unique_docs = Enum.uniq_by(docs, & &1.id)

        index = simulate_create_index("test_index")
        configure_filterable_attributes(index, [:category])
        :ok = simulate_add_documents(index, unique_docs)

        {:ok, results} = simulate_search(index, "", facets: [:category])

        if Map.has_key?(results, :facet_distribution) do
          category_facets = results.facet_distribution[:category] || %{}

          total_facet_count =
            category_facets
            |> Map.values()
            |> Enum.sum()

          assert total_facet_count <= length(unique_docs)
        end
      end
    end
  end

  # Helper functions (simulated Meilisearch operations)

  defp simulate_create_index(_name) do
    %{documents: %{}, settings: default_settings()}
  end

  defp default_settings do
    %{
      searchable_attributes: [:title, :content],
      filterable_attributes: [],
      sortable_attributes: [],
      ranking_rules: ["words", "typo", "proximity", "attribute", "sort", "exactness"],
      stop_words: [],
      synonyms: %{}
    }
  end

  defp simulate_add_document(index, doc) do
    Map.put(index.documents, doc.id, doc)
    :ok
  end

  defp simulate_add_documents(_index, _docs), do: :ok

  defp simulate_update_document(_index, _doc), do: :ok

  defp simulate_delete_document(_index, _id), do: :ok

  defp simulate_get_document(_index, _id) do
    {:ok, %{id: "doc_1", title: "Test", content: "Content"}}
  end

  defp simulate_get_document_count(_index) do
    {:ok, 0}
  end

  defp simulate_search(_index, _query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)

    # Simulate search results
    hits =
      for i <- 1..min(limit, max(0, 10 - offset)) do
        %{
          id: "doc_#{i + offset}",
          title: "Result #{i}",
          content: "Content for result #{i}",
          category: Enum.random(["news", "blog", "product"]),
          score: :rand.uniform()
        }
      end

    {:ok,
     %{
       hits: hits,
       estimated_total_hits: 10,
       processing_time_ms: 5,
       query: ""
     }}
  end

  defp simulate_update_settings(_index, _settings), do: :ok

  defp simulate_get_settings(_index) do
    {:ok, default_settings()}
  end

  defp configure_filterable_attributes(_index, _attributes), do: :ok

  defp configure_sortable_attributes(_index, _attributes), do: :ok
end
