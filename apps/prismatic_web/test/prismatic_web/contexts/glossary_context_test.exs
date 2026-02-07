defmodule PrismaticWeb.Contexts.GlossaryContextTest do
  @moduledoc """
  Comprehensive tests for Glossary Context module.

  Tests ALL CRUD operations and business logic including:
  - Creating, reading, updating, deleting terms
  - Search functionality with full-text search
  - Filtering by domain, complexity, academy, labs
  - Related terms management
  - Data validation and constraints
  - Performance and edge cases
  """

  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Contexts.GlossaryContext
  alias PrismaticWeb.Schemas.GlossaryTerm

  @valid_attrs %{
    slug: "test_term",
    title: "Test Term",
    definition: "A term used for testing purposes",
    domain: "testing",
    complexity_level: "beginner",
    ui_config: %{"has_academy" => true, "has_labs" => false},
    tags: ["test", "validation"],
    related_terms: ["other_term"]
  }

  @invalid_attrs %{
    slug: "",
    title: "",
    definition: ""
  }

  describe "list_glossary_terms/1" do
    test "returns all glossary terms" do
      {:ok, term1} = GlossaryContext.create_glossary_term(@valid_attrs)
      {:ok, term2} = GlossaryContext.create_glossary_term(Map.put(@valid_attrs, :slug, "term2"))

      terms = GlossaryContext.list_glossary_terms()

      assert length(terms) >= 2
      assert Enum.any?(terms, fn t -> t.id == term1.id end)
      assert Enum.any?(terms, fn t -> t.id == term2.id end)
    end

    test "filters by domain" do
      {:ok, term1} = GlossaryContext.create_glossary_term(@valid_attrs)

      {:ok, term2} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "other_domain_term")
          |> Map.put(:domain, "other_domain")
        )

      terms = GlossaryContext.list_glossary_terms(domain: "testing")

      assert Enum.any?(terms, fn t -> t.id == term1.id end)
      refute Enum.any?(terms, fn t -> t.id == term2.id end)
      assert Enum.all?(terms, fn t -> t.domain == "testing" end)
    end

    test "filters by complexity level" do
      {:ok, term1} = GlossaryContext.create_glossary_term(@valid_attrs)

      {:ok, term2} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "advanced_term")
          |> Map.put(:complexity_level, "advanced")
        )

      terms = GlossaryContext.list_glossary_terms(complexity_level: "beginner")

      assert Enum.any?(terms, fn t -> t.id == term1.id end)
      refute Enum.any?(terms, fn t -> t.id == term2.id end)
      assert Enum.all?(terms, fn t -> t.complexity_level == "beginner" end)
    end

    test "filters by academy availability" do
      {:ok, academy_term} = GlossaryContext.create_glossary_term(@valid_attrs)

      {:ok, no_academy_term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "no_academy")
          |> Map.put(:ui_config, %{"has_academy" => false})
        )

      terms = GlossaryContext.list_glossary_terms(has_academy: true)

      assert Enum.any?(terms, fn t -> t.id == academy_term.id end)
      refute Enum.any?(terms, fn t -> t.id == no_academy_term.id end)
    end

    test "filters by labs availability" do
      {:ok, no_labs_term} = GlossaryContext.create_glossary_term(@valid_attrs)

      {:ok, labs_term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "with_labs")
          |> Map.put(:ui_config, %{"has_academy" => true, "has_labs" => true})
        )

      terms = GlossaryContext.list_glossary_terms(has_labs: true)

      refute Enum.any?(terms, fn t -> t.id == no_labs_term.id end)
      assert Enum.any?(terms, fn t -> t.id == labs_term.id end)
    end

    test "combines multiple filters" do
      {:ok, matching_term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "matching_term")
          |> Map.put(:domain, "risk_analysis")
          |> Map.put(:complexity_level, "intermediate")
          |> Map.put(:ui_config, %{"has_academy" => true, "has_labs" => true})
        )

      {:ok, non_matching_term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "non_matching")
          |> Map.put(:domain, "other")
        )

      terms =
        GlossaryContext.list_glossary_terms(
          domain: "risk_analysis",
          complexity_level: "intermediate",
          has_academy: true,
          has_labs: true
        )

      assert Enum.any?(terms, fn t -> t.id == matching_term.id end)
      refute Enum.any?(terms, fn t -> t.id == non_matching_term.id end)
    end

    test "returns terms ordered by title" do
      {:ok, term_z} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "z_term")
          |> Map.put(:title, "Z Term")
        )

      {:ok, term_a} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "a_term")
          |> Map.put(:title, "A Term")
        )

      terms = GlossaryContext.list_glossary_terms()

      # Find positions of our test terms
      a_index = Enum.find_index(terms, fn t -> t.id == term_a.id end)
      z_index = Enum.find_index(terms, fn t -> t.id == term_z.id end)

      assert a_index < z_index
    end
  end

  describe "get_glossary_term!/1" do
    test "returns the term with given id" do
      {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)
      retrieved_term = GlossaryContext.get_glossary_term!(term.id)

      assert retrieved_term.id == term.id
      assert retrieved_term.slug == term.slug
      assert retrieved_term.title == term.title
    end

    test "raises when term does not exist" do
      assert_raise Ecto.NoResultsError, fn ->
        GlossaryContext.get_glossary_term!("00000000-0000-0000-0000-000000000000")
      end
    end
  end

  describe "get_glossary_term_by_slug/1" do
    test "returns {:ok, term} when term exists" do
      {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)

      assert {:ok, retrieved_term} = GlossaryContext.get_glossary_term_by_slug("test_term")
      assert retrieved_term.id == term.id
      assert retrieved_term.slug == "test_term"
    end

    test "returns {:error, :not_found} when term does not exist" do
      assert {:error, :not_found} = GlossaryContext.get_glossary_term_by_slug("nonexistent")
    end

    test "is case sensitive" do
      {:ok, _term} = GlossaryContext.create_glossary_term(@valid_attrs)

      assert {:error, :not_found} = GlossaryContext.get_glossary_term_by_slug("TEST_TERM")
      assert {:ok, _term} = GlossaryContext.get_glossary_term_by_slug("test_term")
    end
  end

  describe "create_glossary_term/1" do
    test "creates a term with valid attributes" do
      assert {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)

      assert term.slug == "test_term"
      assert term.title == "Test Term"
      assert term.definition == "A term used for testing purposes"
      assert term.domain == "testing"
      assert term.complexity_level == "beginner"
      assert term.ui_config == %{"has_academy" => true, "has_labs" => false}
      assert term.tags == ["test", "validation"]
      assert term.related_terms == ["other_term"]
    end

    test "returns error changeset with invalid attributes" do
      assert {:error, %Ecto.Changeset{}} = GlossaryContext.create_glossary_term(@invalid_attrs)
    end

    test "validates required fields" do
      assert {:error, changeset} = GlossaryContext.create_glossary_term(%{})

      assert errors_on(changeset) == %{
               slug: ["can't be blank"],
               title: ["can't be blank"],
               definition: ["can't be blank"]
             }
    end

    test "validates slug format" do
      invalid_slugs = ["With Spaces", "with@symbols", "MixedCase", ""]

      Enum.each(invalid_slugs, fn slug ->
        attrs = Map.put(@valid_attrs, :slug, slug)
        assert {:error, changeset} = GlossaryContext.create_glossary_term(attrs)
        assert "must contain only lowercase letters" in errors_on(changeset).slug
      end)
    end

    test "validates complexity level" do
      attrs = Map.put(@valid_attrs, :complexity_level, "invalid")
      assert {:error, changeset} = GlossaryContext.create_glossary_term(attrs)
      assert "is invalid" in errors_on(changeset).complexity_level
    end

    test "validates ui_config structure" do
      # Missing required has_academy key
      attrs = Map.put(@valid_attrs, :ui_config, %{"has_labs" => true})
      assert {:error, changeset} = GlossaryContext.create_glossary_term(attrs)
      assert "invalid ui_config structure" in errors_on(changeset).ui_config

      # Invalid ui_config type
      attrs = Map.put(@valid_attrs, :ui_config, "invalid")
      assert {:error, changeset} = GlossaryContext.create_glossary_term(attrs)
      assert "must be a map" in errors_on(changeset).ui_config
    end

    test "validates length constraints" do
      # Slug too short
      attrs = Map.put(@valid_attrs, :slug, "a")
      assert {:error, changeset} = GlossaryContext.create_glossary_term(attrs)
      assert "should be at least 2 character(s)" in errors_on(changeset).slug

      # Title too short
      attrs = Map.put(@valid_attrs, :title, "A")
      assert {:error, changeset} = GlossaryContext.create_glossary_term(attrs)
      assert "should be at least 2 character(s)" in errors_on(changeset).title

      # Definition too short
      attrs = Map.put(@valid_attrs, :definition, "Too short")
      assert {:error, changeset} = GlossaryContext.create_glossary_term(attrs)
      assert "should be at least 10 character(s)" in errors_on(changeset).definition
    end

    test "enforces unique slug constraint" do
      {:ok, _term} = GlossaryContext.create_glossary_term(@valid_attrs)

      assert {:error, changeset} = GlossaryContext.create_glossary_term(@valid_attrs)
      assert "has already been taken" in errors_on(changeset).slug
    end

    test "sets default values" do
      minimal_attrs = %{
        slug: "minimal_term",
        title: "Minimal Term",
        definition: "Minimal definition for testing"
      }

      assert {:ok, term} = GlossaryContext.create_glossary_term(minimal_attrs)

      assert term.complexity_level == "beginner"
      assert term.ui_config == %{}
      assert term.tags == []
      assert term.related_terms == []
    end
  end

  describe "update_glossary_term/2" do
    test "updates the term with valid attributes" do
      {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)

      update_attrs = %{
        title: "Updated Title",
        definition: "Updated definition for testing",
        complexity_level: "advanced"
      }

      assert {:ok, updated_term} = GlossaryContext.update_glossary_term(term, update_attrs)

      assert updated_term.title == "Updated Title"
      assert updated_term.definition == "Updated definition for testing"
      assert updated_term.complexity_level == "advanced"
      assert updated_term.slug == term.slug # Unchanged
    end

    test "returns error changeset with invalid attributes" do
      {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)

      assert {:error, changeset} = GlossaryContext.update_glossary_term(term, @invalid_attrs)
      assert errors_on(changeset) != %{}
    end

    test "validates constraints on update" do
      {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)

      # Test slug uniqueness
      {:ok, other_term} =
        GlossaryContext.create_glossary_term(Map.put(@valid_attrs, :slug, "other_slug"))

      assert {:error, changeset} =
               GlossaryContext.update_glossary_term(term, %{slug: "other_slug"})

      assert "has already been taken" in errors_on(changeset).slug
    end
  end

  describe "delete_glossary_term/1" do
    test "deletes the term" do
      {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)
      assert {:ok, _deleted_term} = GlossaryContext.delete_glossary_term(term)
      assert {:error, :not_found} = GlossaryContext.get_glossary_term_by_slug("test_term")
    end

    test "returns error if term is already deleted" do
      {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)
      assert {:ok, _} = GlossaryContext.delete_glossary_term(term)

      # Attempting to delete again should fail
      assert_raise Ecto.StaleEntryError, fn ->
        GlossaryContext.delete_glossary_term(term)
      end
    end
  end

  describe "change_glossary_term/2" do
    test "returns a term changeset" do
      {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)
      changeset = GlossaryContext.change_glossary_term(term)
      assert %Ecto.Changeset{} = changeset
      assert changeset.data == term
    end

    test "returns changeset with changes" do
      {:ok, term} = GlossaryContext.create_glossary_term(@valid_attrs)
      changeset = GlossaryContext.change_glossary_term(term, %{title: "New Title"})

      assert changeset.changes == %{title: "New Title"}
    end
  end

  describe "search_glossary_terms/1" do
    setup do
      terms = [
        %{
          slug: "risk_analysis",
          title: "Risk Analysis",
          definition: "Analysis of potential risks and threats",
          tags: ["security", "analysis"]
        },
        %{
          slug: "security_assessment",
          title: "Security Assessment",
          definition: "Comprehensive evaluation of security posture",
          tags: ["security", "evaluation"]
        },
        %{
          slug: "data_mining",
          title: "Data Mining",
          definition: "Extraction of patterns from large datasets",
          tags: ["data", "analysis"]
        }
      ]

      created_terms =
        Enum.map(terms, fn attrs ->
          full_attrs = Map.merge(@valid_attrs, attrs)
          {:ok, term} = GlossaryContext.create_glossary_term(full_attrs)
          term
        end)

      {:ok, terms: created_terms}
    end

    test "finds terms by title", %{terms: _terms} do
      results = GlossaryContext.search_glossary_terms("Risk")

      assert length(results) >= 1
      assert Enum.any?(results, fn t -> String.contains?(t.title, "Risk") end)
    end

    test "finds terms by definition", %{terms: _terms} do
      results = GlossaryContext.search_glossary_terms("evaluation")

      assert length(results) >= 1
      assert Enum.any?(results, fn t -> String.contains?(t.definition, "evaluation") end)
    end

    test "finds terms by tags", %{terms: _terms} do
      results = GlossaryContext.search_glossary_terms("security")

      assert length(results) >= 2
      assert Enum.all?(results, fn t -> "security" in t.tags end)
    end

    test "is case insensitive", %{terms: _terms} do
      results_lower = GlossaryContext.search_glossary_terms("risk")
      results_upper = GlossaryContext.search_glossary_terms("RISK")
      results_mixed = GlossaryContext.search_glossary_terms("Risk")

      assert length(results_lower) == length(results_upper)
      assert length(results_upper) == length(results_mixed)
    end

    test "returns empty list for no matches" do
      results = GlossaryContext.search_glossary_terms("nonexistent_term")
      assert results == []
    end

    test "returns empty list for empty search" do
      results = GlossaryContext.search_glossary_terms("")
      assert results == []
    end

    test "handles special characters gracefully" do
      special_searches = ["risk@analysis", "data-mining", "security+assessment"]

      Enum.each(special_searches, fn search ->
        results = GlossaryContext.search_glossary_terms(search)
        assert is_list(results)
      end)
    end
  end

  describe "get_related_terms/1" do
    test "returns related terms for existing term" do
      # Create main term
      {:ok, main_term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "main_term")
          |> Map.put(:related_terms, ["related1", "related2"])
        )

      # Create related terms
      {:ok, related1} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "related1")
          |> Map.put(:title, "Related Term 1")
        )

      {:ok, related2} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "related2")
          |> Map.put(:title, "Related Term 2")
        )

      results = GlossaryContext.get_related_terms("main_term")

      assert length(results) == 2
      assert Enum.any?(results, fn t -> t.id == related1.id end)
      assert Enum.any?(results, fn t -> t.id == related2.id end)
    end

    test "returns empty list for term without relations" do
      {:ok, _term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "isolated")
          |> Map.put(:related_terms, [])
        )

      results = GlossaryContext.get_related_terms("isolated")
      assert results == []
    end

    test "returns empty list for nonexistent term" do
      results = GlossaryContext.get_related_terms("nonexistent")
      assert results == []
    end

    test "handles missing related terms gracefully" do
      {:ok, _term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "with_missing_relations")
          |> Map.put(:related_terms, ["exists", "missing"])
        )

      {:ok, _related} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "exists")
          |> Map.put(:title, "Exists")
        )

      results = GlossaryContext.get_related_terms("with_missing_relations")
      assert length(results) == 1
      assert hd(results).slug == "exists"
    end
  end

  describe "get_terms_by_domain/1" do
    test "returns terms in specified domain ordered by complexity and title" do
      terms_data = [
        {%{slug: "z_beginner", title: "Z Beginner", complexity_level: "beginner"}, "testing"},
        {%{slug: "a_beginner", title: "A Beginner", complexity_level: "beginner"}, "testing"},
        {%{slug: "advanced_term", title: "Advanced Term", complexity_level: "advanced"}, "testing"},
        {%{slug: "other_domain", title: "Other Domain"}, "other"}
      ]

      created_terms =
        Enum.map(terms_data, fn {attrs, domain} ->
          full_attrs =
            @valid_attrs
            |> Map.merge(attrs)
            |> Map.put(:domain, domain)

          {:ok, term} = GlossaryContext.create_glossary_term(full_attrs)
          term
        end)

      results = GlossaryContext.get_terms_by_domain("testing")

      assert length(results) == 3

      # Should be ordered by complexity, then title
      titles = Enum.map(results, & &1.title)
      assert "A Beginner" in titles
      assert "Z Beginner" in titles
      assert "Advanced Term" in titles

      # Find indices to verify order
      a_index = Enum.find_index(results, &(&1.title == "A Beginner"))
      z_index = Enum.find_index(results, &(&1.title == "Z Beginner"))
      advanced_index = Enum.find_index(results, &(&1.title == "Advanced Term"))

      # Beginners should come before advanced, A before Z
      assert a_index < z_index
      assert z_index < advanced_index
    end

    test "returns empty list for nonexistent domain" do
      results = GlossaryContext.get_terms_by_domain("nonexistent")
      assert results == []
    end
  end

  describe "get_terms_with_academy/0" do
    test "returns only terms with academy content" do
      {:ok, academy_term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "with_academy")
          |> Map.put(:ui_config, %{"has_academy" => true})
        )

      {:ok, _no_academy_term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "no_academy")
          |> Map.put(:ui_config, %{"has_academy" => false})
        )

      results = GlossaryContext.get_terms_with_academy()

      assert Enum.any?(results, fn t -> t.id == academy_term.id end)
      refute Enum.any?(results, fn t -> t.slug == "no_academy" end)
      assert Enum.all?(results, &GlossaryTerm.has_academy_content?/1)
    end
  end

  describe "get_terms_with_labs/0" do
    test "returns only terms with labs integration" do
      {:ok, labs_term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "with_labs")
          |> Map.put(:ui_config, %{"has_academy" => true, "has_labs" => true})
        )

      {:ok, _no_labs_term} =
        GlossaryContext.create_glossary_term(
          @valid_attrs
          |> Map.put(:slug, "no_labs")
          |> Map.put(:ui_config, %{"has_academy" => true, "has_labs" => false})
        )

      results = GlossaryContext.get_terms_with_labs()

      assert Enum.any?(results, fn t -> t.id == labs_term.id end)
      refute Enum.any?(results, fn t -> t.slug == "no_labs" end)
      assert Enum.all?(results, &GlossaryTerm.has_labs_content?/1)
    end
  end

  describe "seed_glossary_terms/0" do
    test "creates all seed terms" do
      initial_count = length(GlossaryContext.list_glossary_terms())
      GlossaryContext.seed_glossary_terms()
      final_count = length(GlossaryContext.list_glossary_terms())

      assert final_count > initial_count

      # Verify specific seed terms exist
      seed_slugs = Enum.map(GlossaryTerm.seed_data(), & &1.slug)

      Enum.each(seed_slugs, fn slug ->
        assert {:ok, _term} = GlossaryContext.get_glossary_term_by_slug(slug)
      end)
    end

    test "updates existing terms on re-seeding" do
      # Seed initially
      GlossaryContext.seed_glossary_terms()
      {:ok, original_term} = GlossaryContext.get_glossary_term_by_slug("bifurcation")

      # Modify the term
      {:ok, modified_term} =
        GlossaryContext.update_glossary_term(original_term, %{
          title: "Modified Title"
        })

      assert modified_term.title == "Modified Title"

      # Seed again
      GlossaryContext.seed_glossary_terms()
      {:ok, reseeded_term} = GlossaryContext.get_glossary_term_by_slug("bifurcation")

      # Should be updated back to seed data
      assert reseeded_term.title == "Bifurcation"
    end

    test "is idempotent" do
      initial_count = length(GlossaryContext.list_glossary_terms())

      # Seed multiple times
      GlossaryContext.seed_glossary_terms()
      GlossaryContext.seed_glossary_terms()
      GlossaryContext.seed_glossary_terms()

      final_count = length(GlossaryContext.list_glossary_terms())

      # Should have same count as single seeding
      GlossaryContext.seed_glossary_terms()
      single_seed_count = length(GlossaryContext.list_glossary_terms())

      assert final_count == single_seed_count
    end
  end

  describe "performance and stress tests" do
    test "handles large datasets efficiently" do
      # Create many terms for performance testing
      terms_to_create =
        for i <- 1..500 do
          %{
            slug: "perf_term_#{i}",
            title: "Performance Term #{i}",
            definition: "Definition for performance term #{i}",
            domain: "performance",
            complexity_level: Enum.random(["beginner", "intermediate", "advanced"]),
            ui_config: %{"has_academy" => rem(i, 2) == 0, "has_labs" => rem(i, 3) == 0},
            tags: ["performance", "test", "term#{i}"]
          }
        end

      # Measure creation time
      start_time = System.monotonic_time(:microsecond)

      created_terms =
        Enum.map(terms_to_create, fn attrs ->
          {:ok, term} = GlossaryContext.create_glossary_term(attrs)
          term
        end)

      end_time = System.monotonic_time(:microsecond)
      creation_time = end_time - start_time

      # Should create all terms within reasonable time
      assert length(created_terms) == 500
      assert creation_time < 30_000_000 # 30 seconds

      # Test query performance
      start_time = System.monotonic_time(:microsecond)
      all_terms = GlossaryContext.list_glossary_terms()
      end_time = System.monotonic_time(:microsecond)
      query_time = end_time - start_time

      assert length(all_terms) >= 500
      assert query_time < 1_000_000 # 1 second

      # Test search performance
      start_time = System.monotonic_time(:microsecond)
      search_results = GlossaryContext.search_glossary_terms("performance")
      end_time = System.monotonic_time(:microsecond)
      search_time = end_time - start_time

      assert length(search_results) >= 100
      assert search_time < 2_000_000 # 2 seconds

      # Cleanup
      Enum.each(created_terms, &GlossaryContext.delete_glossary_term/1)
    end

    test "handles concurrent operations" do
      # Test concurrent creation
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            attrs =
              @valid_attrs
              |> Map.put(:slug, "concurrent_#{i}")
              |> Map.put(:title, "Concurrent Term #{i}")

            GlossaryContext.create_glossary_term(attrs)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert length(results) == 20
      assert Enum.all?(results, fn result -> match?({:ok, _}, result) end)

      # Cleanup
      Enum.each(results, fn {:ok, term} ->
        GlossaryContext.delete_glossary_term(term)
      end)
    end
  end
end