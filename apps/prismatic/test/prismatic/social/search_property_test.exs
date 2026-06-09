defmodule Prismatic.Social.SearchPropertyTest do
  use Prismatic.DataCase, async: true
  use ExUnitProperties

  alias Prismatic.Repo
  alias Prismatic.Social.Search
  alias Prismatic.Social.{Modality, Trait}

  # Setup: Load test data before each test
  setup do
    # Clear existing data
    Repo.delete_all(Trait)
    Repo.delete_all(Modality)

    # Seed test data for property tests
    traits = seed_traits()
    modalities = seed_modalities()

    %{traits: traits, modalities: modalities}
  end

  describe "search_traits/2 properties" do
    property "always returns {:ok, list}" do
      check all(query <- string(:alphanumeric, min_length: 1, max_length: 20)) do
        assert {:ok, results} = Search.search_traits(query)
        assert is_list(results)
      end
    end

    property "results are limited by :limit option" do
      check all(
              query <- string(:alphanumeric, min_length: 1, max_length: 10),
              limit <- integer(1..10)
            ) do
        {:ok, results} = Search.search_traits(query, limit: limit)
        assert length(results) <= limit
      end
    end

    property "pagination with offset skips correct number of results" do
      check all(offset <- integer(0..5)) do
        {:ok, all_results} = Search.search_traits("", limit: 100, offset: 0)

        if length(all_results) > offset do
          {:ok, offset_results} = Search.search_traits("", limit: 100, offset: offset)
          assert length(offset_results) == max(0, length(all_results) - offset)
        else
          {:ok, offset_results} = Search.search_traits("", limit: 100, offset: offset)
          assert Enum.empty?(offset_results)
        end
      end
    end

    property "fuzzy search returns superset or equal set of exact search" do
      check all(query <- string(:alphanumeric, min_length: 3, max_length: 10)) do
        {:ok, exact_results} = Search.search_traits(query, fuzzy: false, limit: 100)
        {:ok, fuzzy_results} = Search.search_traits(query, fuzzy: true, limit: 100)

        # Fuzzy should find at least as many results as exact
        assert length(fuzzy_results) >= length(exact_results)
      end
    end

    property "all results match the query term (case-insensitive)" do
      check all(query <- string(:alphanumeric, min_length: 2, max_length: 10)) do
        {:ok, results} = Search.search_traits(query, limit: 20)

        query_lower = String.downcase(query)

        Enum.each(results, fn trait ->
          name_lower = String.downcase(trait.name)
          category_lower = String.downcase(trait.category)
          description_lower = String.downcase(trait.description)

          # At least one field should contain the query
          assert String.contains?(name_lower, query_lower) or
                   String.contains?(category_lower, query_lower) or
                   String.contains?(description_lower, query_lower)
        end)
      end
    end

    property "filtering by category narrows results" do
      check all(
              category <-
                member_of([
                  "social_dynamics",
                  "cognitive_patterns",
                  "personality",
                  "communication"
                ])
            ) do
        {:ok, all_results} = Search.search_traits("", limit: 100)
        {:ok, filtered_results} = Search.search_traits("", category: category, limit: 100)

        # Filtered should be subset of all
        assert length(filtered_results) <= length(all_results)

        # All filtered results should have the category
        Enum.each(filtered_results, fn trait ->
          assert trait.category == category
        end)
      end
    end

    property "sorting by name produces alphabetical order" do
      check all(order <- member_of([:asc, :desc])) do
        {:ok, results} = Search.search_traits("", sort_by: :name, order: order, limit: 50)

        if length(results) > 1 do
          names = Enum.map(results, & &1.name)

          sorted_names =
            case order do
              :asc -> Enum.sort(names)
              :desc -> Enum.sort(names, :desc)
            end

          assert names == sorted_names
        end
      end
    end
  end

  describe "search_modalities/2 properties" do
    property "always returns {:ok, list} (#2)" do
      check all(query <- string(:alphanumeric, min_length: 1, max_length: 20)) do
        assert {:ok, results} = Search.search_modalities(query)
        assert is_list(results)
      end
    end

    property "results are limited by :limit option (#2)" do
      check all(
              query <- string(:alphanumeric, min_length: 1, max_length: 10),
              limit <- integer(1..10)
            ) do
        {:ok, results} = Search.search_modalities(query, limit: limit)
        assert length(results) <= limit
      end
    end

    property "fuzzy search returns superset or equal set of exact search (#2)" do
      check all(query <- string(:alphanumeric, min_length: 3, max_length: 10)) do
        {:ok, exact_results} = Search.search_modalities(query, fuzzy: false, limit: 100)
        {:ok, fuzzy_results} = Search.search_modalities(query, fuzzy: true, limit: 100)

        # Fuzzy should find at least as many results as exact
        assert length(fuzzy_results) >= length(exact_results)
      end
    end

    property "filtering by dimension narrows results" do
      check all(
              dimension <-
                member_of(["epistemic", "communicative", "organizational", "technical"])
            ) do
        {:ok, all_results} = Search.search_modalities("", limit: 100)
        {:ok, filtered_results} = Search.search_modalities("", dimension: dimension, limit: 100)

        # Filtered should be subset of all
        assert length(filtered_results) <= length(all_results)

        # All filtered results should have the dimension
        Enum.each(filtered_results, fn modality ->
          assert modality.dimension == dimension
        end)
      end
    end

    property "sorting by name produces alphabetical order (#2)" do
      check all(order <- member_of([:asc, :desc])) do
        {:ok, results} = Search.search_modalities("", sort_by: :name, order: order, limit: 50)

        if length(results) > 1 do
          names = Enum.map(results, & &1.name)

          sorted_names =
            case order do
              :asc -> Enum.sort(names)
              :desc -> Enum.sort(names, :desc)
            end

          assert names == sorted_names
        end
      end
    end
  end

  describe "trait_stats/0 properties" do
    property "total count equals sum of category counts" do
      check all(_iteration <- integer(1..5)) do
        {:ok, stats} = Search.trait_stats()

        category_sum =
          stats.by_category
          |> Map.values()
          |> Enum.sum()

        assert stats.total == category_sum
      end
    end

    property "all category counts are non-negative" do
      check all(_iteration <- integer(1..5)) do
        {:ok, stats} = Search.trait_stats()

        Enum.each(stats.by_category, fn {_category, count} ->
          assert count >= 0
        end)
      end
    end
  end

  describe "modality_stats/0 properties" do
    property "total count equals sum of dimension counts" do
      check all(_iteration <- integer(1..5)) do
        {:ok, stats} = Search.modality_stats()

        dimension_sum =
          stats.by_dimension
          |> Map.values()
          |> Enum.sum()

        assert stats.total == dimension_sum
      end
    end

    property "all dimension counts are non-negative" do
      check all(_iteration <- integer(1..5)) do
        {:ok, stats} = Search.modality_stats()

        Enum.each(stats.by_dimension, fn {_dimension, count} ->
          assert count >= 0
        end)
      end
    end
  end

  describe "search invariants" do
    property "searching for empty string returns all items (up to limit)" do
      check all(limit <- integer(10..100)) do
        {:ok, trait_results} = Search.search_traits("", limit: limit)
        {:ok, modality_results} = Search.search_modalities("", limit: limit)

        # Empty query should return results
        assert trait_results != [] or modality_results != []
      end
    end

    property "searching with limit 0 returns empty list" do
      check all(query <- string(:alphanumeric, min_length: 1, max_length: 10)) do
        {:ok, trait_results} = Search.search_traits(query, limit: 0)
        {:ok, modality_results} = Search.search_modalities(query, limit: 0)

        assert trait_results == []
        assert modality_results == []
      end
    end

    property "all returned items are valid structs" do
      check all(
              query <- string(:alphanumeric, min_length: 1, max_length: 10),
              limit <- integer(1..20)
            ) do
        {:ok, traits} = Search.search_traits(query, limit: limit)
        {:ok, modalities} = Search.search_modalities(query, limit: limit)

        Enum.each(traits, fn trait ->
          assert %Trait{} = trait
          assert trait.id != nil
          assert trait.code_id != nil
          assert trait.name != nil
        end)

        Enum.each(modalities, fn modality ->
          assert %Modality{} = modality
          assert modality.id != nil
          assert modality.code_id != nil
          assert modality.name != nil
        end)
      end
    end
  end

  # Helper functions

  defp seed_traits do
    categories = ["social_dynamics", "cognitive_patterns", "personality", "communication"]

    traits =
      for i <- 1..50 do
        %Trait{
          code_id: "test_trait_#{i}",
          name: "Test Trait #{i}",
          category: Enum.random(categories),
          description: "Test description for trait #{i} with searchable content",
          version: 1,
          changed_by: "test",
          use_cases: ["test case #{i}"],
          interactions: [],
          specification: %{}
        }
      end

    Enum.each(traits, &Repo.insert!/1)
    traits
  end

  defp seed_modalities do
    dimensions = ["epistemic", "communicative", "organizational", "technical"]

    modalities =
      for i <- 1..40 do
        %Modality{
          code_id: "test_modality_#{i}",
          name: "Test Modality #{i}",
          dimension: Enum.random(dimensions),
          sub_dimension: "test_sub_#{rem(i, 5)}",
          description: "Test description for modality #{i} with searchable content",
          version: 1,
          changed_by: "test",
          use_cases: ["test case #{i}"],
          related_modalities: []
        }
      end

    Enum.each(modalities, &Repo.insert!/1)
    modalities
  end
end
