defmodule Prismatic.Investigations.PersonInvestigationSearchTest do
  @moduledoc """
  Regressions (GitLab #2094, item 7) in how `PersonInvestigation` reads the
  result of `CzechRegistryClient.search_person/1`:

    * the per-source map was enumerated as if it were a list of records, so
      `Map.get/2` met `{key, value}` tuples and raised `BadMapError`;
    * a failed lookup was turned into `{:ok, ...}` with confidence `0.0` — a
      failure reported as a confident "no match".

  The search result is built by hand in the shape `search_person/1` returns, so
  no registry is contacted.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Investigations.PersonInvestigation

  @name "Jan Novák"

  defp search_result(overrides) do
    Map.merge(
      %{
        search_term: @name,
        business_connections: [],
        court_records: [],
        insolvency_records: [],
        property_ownership: [],
        errors: [],
        sources_failed: [],
        search_timestamp: ~U[2026-10-18 03:00:00Z]
      },
      overrides
    )
  end

  defp source_error(source), do: %{source: source, reason: :timeout}

  describe "person_data_from_search/3" do
    test "scores the records of every source instead of raising on the map" do
      result =
        search_result(%{
          business_connections: [%{name: "Jan Novák", ico: "25725882"}],
          court_records: [%{name: "Jan Novak", case_number: "12 C 34/2025"}],
          property_ownership: [%{name: "Petra Svobodová"}]
        })

      assert {:ok, person} =
               PersonInvestigation.person_data_from_search({:ok, result}, @name, 1985)

      assert length(person.registry_results) == 3
      assert person.confidence > 0.0
      assert_in_delta person.confidence, 2 / 3, 0.001
      assert person.sources_failed == []
    end

    test "an empty answer from every registry is a measured zero" do
      assert {:ok, person} =
               PersonInvestigation.person_data_from_search({:ok, search_result(%{})}, @name, 1985)

      assert person.registry_results == []
      assert person.confidence == 0.0
    end

    test "a partial lookup carries the sources that failed" do
      result =
        search_result(%{
          business_connections: [%{name: "Jan Novák"}],
          errors: [source_error(:isir)],
          sources_failed: [:isir]
        })

      assert {:ok, person} =
               PersonInvestigation.person_data_from_search({:ok, result}, @name, 1985)

      assert person.sources_failed == [:isir]
      assert person.confidence == 1.0
    end

    test "a lookup that raised is an error, not {:ok, confidence 0.0}" do
      reason = {:search_failed, %RuntimeError{message: "boom"}}

      assert {:error, {:person_search_failed, ^reason}} =
               PersonInvestigation.person_data_from_search({:error, reason}, @name, 1985)
    end

    test "a lookup in which every registry failed is an error" do
      sources = [:ares, :justice, :isir, :cuzk]

      result =
        search_result(%{errors: Enum.map(sources, &source_error/1), sources_failed: sources})

      assert {:error, {:person_search_failed, errors}} =
               PersonInvestigation.person_data_from_search({:ok, result}, @name, 1985)

      assert Enum.map(errors, & &1.source) == sources
    end
  end
end
