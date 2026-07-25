defmodule Prismatic.Social.SearchTest do
  @moduledoc """
  Behavioural tests for `Prismatic.Social.Search`.

  Every public function here wraps a `Repo.all`/`Repo.aggregate` call and
  now carries a typed rescue clause (`Ecto.QueryError`, `Ecto.Query.CastError`,
  `DBConnection.ConnectionError`, `Postgrex.Error`, plus `Ecto.NoResultsError`/
  `Ecto.MultipleResultsError` for the aggregate stats functions). These
  tests exercise real, happy-path behaviour against a live `Prismatic.Repo`
  (Ecto SQL Sandbox via `Prismatic.DataCase`).

  See `search_property_test.exs` for property-based invariants over
  `search_traits/2` and `search_modalities/2`; this file focuses on the
  functions not covered there (`*_by_use_case/2`, `get_*_by_*/2`) plus a
  direct unit-level check of every public function.
  """

  use Prismatic.DataCase, async: true

  alias Prismatic.Repo
  alias Prismatic.Social.Search
  alias Prismatic.Social.{Modality, Trait}

  setup do
    Repo.delete_all(Trait)
    Repo.delete_all(Modality)

    traits = [
      insert_trait!(%{
        code_id: "leadership_orientation",
        name: "Leadership Orientation",
        category: "social_dynamics",
        description: "Tendency to take charge in group settings",
        use_cases: ["team building", "conflict resolution"]
      }),
      insert_trait!(%{
        code_id: "attention_span",
        name: "Attention Span",
        category: "cognitive_patterns",
        description: "Ability to maintain focus over time",
        use_cases: ["learning optimization"]
      })
    ]

    modalities = [
      insert_modality!(%{
        code_id: "deconstruct",
        name: "Deconstruct",
        dimension: "epistemic",
        description: "Breaking down complex ideas into components",
        use_cases: ["critical analysis"]
      }),
      insert_modality!(%{
        code_id: "translate",
        name: "Translate",
        dimension: "communicative",
        description: "Converting meaning across representations",
        use_cases: ["team building"]
      })
    ]

    %{traits: traits, modalities: modalities}
  end

  defp insert_trait!(attrs) do
    base = %{
      version: 1,
      changed_by: "test",
      interactions: [],
      specification: %{}
    }

    Repo.insert!(struct(Trait, Map.merge(base, attrs)))
  end

  defp insert_modality!(attrs) do
    base = %{
      version: 1,
      changed_by: "test",
      related_modalities: []
    }

    Repo.insert!(struct(Modality, Map.merge(base, attrs)))
  end

  describe "search_traits/2" do
    test "finds traits by name substring" do
      assert {:ok, results} = Search.search_traits("leadership")
      assert [%Trait{code_id: "leadership_orientation"}] = results
    end

    test "filters by category" do
      assert {:ok, results} =
               Search.search_traits("", category: "cognitive_patterns", limit: 10)

      assert Enum.all?(results, &(&1.category == "cognitive_patterns"))
      assert Enum.any?(results, &(&1.code_id == "attention_span"))
    end
  end

  describe "search_traits_by_use_case/2" do
    test "returns traits whose use_cases array contains the given use case" do
      assert {:ok, results} = Search.search_traits_by_use_case("team building")
      assert [%Trait{code_id: "leadership_orientation"}] = results
    end

    test "returns an empty list when no trait matches the use case" do
      assert {:ok, []} = Search.search_traits_by_use_case("does not exist anywhere")
    end
  end

  describe "get_traits_by_category/2" do
    test "returns all traits for the given category, ordered by name" do
      assert {:ok, results} = Search.get_traits_by_category("social_dynamics")
      assert [%Trait{code_id: "leadership_orientation"}] = results
    end

    test "returns an empty list for an unknown category" do
      assert {:ok, []} = Search.get_traits_by_category("no_such_category")
    end
  end

  describe "search_modalities/2" do
    test "finds modalities by name substring" do
      assert {:ok, results} = Search.search_modalities("translate")
      assert [%Modality{code_id: "translate"}] = results
    end

    test "filters by dimension" do
      assert {:ok, results} =
               Search.search_modalities("", dimension: "epistemic", limit: 10)

      assert Enum.all?(results, &(&1.dimension == "epistemic"))
      assert Enum.any?(results, &(&1.code_id == "deconstruct"))
    end
  end

  describe "search_modalities_by_use_case/2" do
    test "returns modalities whose use_cases array contains the given use case" do
      assert {:ok, results} = Search.search_modalities_by_use_case("team building")
      assert [%Modality{code_id: "translate"}] = results
    end

    test "returns an empty list when no modality matches the use case" do
      assert {:ok, []} = Search.search_modalities_by_use_case("does not exist anywhere")
    end
  end

  describe "get_modalities_by_dimension/2" do
    test "returns all modalities for the given dimension, ordered by name" do
      assert {:ok, results} = Search.get_modalities_by_dimension("communicative")
      assert [%Modality{code_id: "translate"}] = results
    end

    test "returns an empty list for an unknown dimension" do
      assert {:ok, []} = Search.get_modalities_by_dimension("no_such_dimension")
    end
  end

  describe "trait_stats/0" do
    test "returns total and per-category counts that sum to the total" do
      assert {:ok, stats} = Search.trait_stats()

      assert stats.total == 2
      assert stats.by_category["social_dynamics"] == 1
      assert stats.by_category["cognitive_patterns"] == 1
      assert Enum.sum(Map.values(stats.by_category)) == stats.total
    end
  end

  describe "modality_stats/0" do
    test "returns total and per-dimension counts that sum to the total" do
      assert {:ok, stats} = Search.modality_stats()

      assert stats.total == 2
      assert stats.by_dimension["epistemic"] == 1
      assert stats.by_dimension["communicative"] == 1
      assert Enum.sum(Map.values(stats.by_dimension)) == stats.total
    end
  end
end
