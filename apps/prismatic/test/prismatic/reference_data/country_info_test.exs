defmodule Prismatic.ReferenceData.CountryInfoTest do
  @moduledoc """
  Tests for the ETS-cached country reference lookups.

  This file was a generated stub — a malformed module name
  (`Prismatic.ReferenceData.CountryInfotest`), `doctest`, and a "# Add your tests
  here" placeholder. The doctests it pulled in called `get_country/1`,
  `search_by_continent/1`, `search_by_language/1` and `get_by_capital/1`
  unqualified (a doctest compiles in the context of the TEST module, not the
  documented one) and elided fields with `...`, which is not valid Elixir. The
  module therefore failed to compile and none of it ever ran. Those examples are
  now plain illustrative blocks and these are the real tests.
  """

  use ExUnit.Case, async: false

  @moduletag :unit

  alias Prismatic.ReferenceData.CountryInfo

  @countries [
    %{
      iso2: "CZ",
      iso3: "CZE",
      name: "Czech Republic",
      capital: "Prague",
      continent: "EU",
      population: 10_516_707,
      languages: ["cs"],
      currencies: ["CZK"]
    },
    %{
      iso2: "SK",
      iso3: "SVK",
      name: "Slovakia",
      capital: "Bratislava",
      continent: "EU",
      population: 5_459_781,
      languages: ["sk"],
      currencies: ["EUR"]
    },
    %{
      iso2: "US",
      iso3: "USA",
      name: "United States",
      capital: "Washington",
      continent: "NA",
      population: 331_002_651,
      languages: ["en"],
      currencies: ["USD"]
    }
  ]

  setup do
    :ok = CountryInfo.load_data(@countries)
    :ok
  end

  describe "get_country/1" do
    test "resolves an ISO2 code" do
      assert {:ok, country} = CountryInfo.get_country("CZ")
      assert country.name == "Czech Republic"
    end

    test "resolves an ISO3 code" do
      assert {:ok, country} = CountryInfo.get_country("CZE")
      assert country.iso2 == "CZ"
    end

    test "resolves a full name case-insensitively" do
      assert {:ok, country} = CountryInfo.get_country("czech republic")
      assert country.iso2 == "CZ"
    end

    test "normalises a lowercase code to uppercase" do
      assert {:ok, country} = CountryInfo.get_country("cz")
      assert country.iso2 == "CZ"
    end

    test "reports an unknown identifier rather than raising" do
      assert {:error, :not_found} = CountryInfo.get_country("ZZ")
    end
  end

  describe "search_by_continent/1" do
    test "returns every country on the continent" do
      assert {:ok, countries} = CountryInfo.search_by_continent("EU")

      names = countries |> Enum.map(& &1.name) |> Enum.sort()
      assert names == ["Czech Republic", "Slovakia"]
    end

    test "returns an empty list for a continent with no countries loaded" do
      assert {:ok, []} = CountryInfo.search_by_continent("AN")
    end
  end

  describe "search_by_language/1" do
    test "returns only countries speaking the language" do
      assert {:ok, [country]} = CountryInfo.search_by_language("cs")
      assert country.iso2 == "CZ"
    end

    test "returns an empty list for an unspoken language" do
      assert {:ok, []} = CountryInfo.search_by_language("xx")
    end
  end

  describe "get_by_capital/1" do
    test "resolves a capital city to its country" do
      assert {:ok, country} = CountryInfo.get_by_capital("Prague")
      assert country.iso2 == "CZ"
    end

    test "reports an unknown capital rather than raising" do
      assert {:error, :not_found} = CountryInfo.get_by_capital("Atlantis")
    end
  end

  describe "all_countries/0" do
    test "returns everything that was loaded" do
      assert {:ok, countries} = CountryInfo.all_countries()
      assert length(countries) == 3
    end
  end
end
