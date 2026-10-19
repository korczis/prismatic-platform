defmodule PrismaticWeb.Contexts.CzechLegalIntelligenceProceedingsTest do
  @moduledoc """
  Regression for GitLab #2124: `CzechLegalIntelligence` matched every InfoSoud
  answer as `{:ok, data}` and stored it under `:legal_proceedings`, so an
  investigation read "no court proceedings" from a source that was never read.

  InfoSoud is not implemented (`PrismaticWeb.CzechLegal.Clients.InfoSoud`). The
  entry for its answer is now `%{status: :not_checked, error: reason}`; the old
  `{:ok, data} =` match would raise `MatchError` on that answer.
  """
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.CzechLegalIntelligence
  alias PrismaticWeb.CzechLegal.Clients.InfoSoud

  doctest CzechLegalIntelligence,
    only: [
      legal_proceedings_entry: 1,
      include_source?: 2,
      assess_company_risk: 1,
      calculate_data_completeness: 1,
      property_investigation_result: 2,
      discover_related_entities: 1,
      count_sources_processed: 1
    ]

  test "a company's proceedings from InfoSoud are not checked, never an empty list" do
    entry = CzechLegalIntelligence.legal_proceedings_entry(InfoSoud.search_by_ico("25725882"))

    assert entry == %{status: :not_checked, error: :not_implemented}
    refute entry == []
  end

  test "a person's proceedings from InfoSoud are not checked, never an empty list" do
    entry =
      [first_name: "Jan", last_name: "Novák"]
      |> InfoSoud.search_by_person()
      |> CzechLegalIntelligence.legal_proceedings_entry()

    assert entry == %{status: :not_checked, error: :not_implemented}
  end

  test "proceedings that were not checked are not assessed, never low risk" do
    entry = CzechLegalIntelligence.legal_proceedings_entry(InfoSoud.search_by_ico("25725882"))
    risk = CzechLegalIntelligence.assess_company_risk(%{legal_proceedings: entry})

    assert risk.legal_risk == :not_assessed
  end

  # Positive control: proceedings that were read still get a risk level.
  test "proceedings that were read are assessed" do
    risk = CzechLegalIntelligence.assess_company_risk(%{legal_proceedings: []})

    assert risk.legal_risk == :low
  end

  test "the number of proceedings read sets the legal risk" do
    four = for n <- 1..4, do: %{case_number: "#{n} C 1/2023"}
    risk = CzechLegalIntelligence.assess_company_risk(%{legal_proceedings: four})

    assert risk.legal_risk == :medium
  end

  # investigate_company/2 and investigate_person/1 read their keyword opts
  # with Map.get/2 and raised BadMapError before the InfoSoud task ran.
  test "the optional sources are read from keyword opts" do
    assert CzechLegalIntelligence.include_source?([], :include_properties)
    assert CzechLegalIntelligence.include_source?([include_proceedings: true], :include_proceedings)
    refute CzechLegalIntelligence.include_source?([include_properties: false], :include_properties)
  end

  test "data completeness leaves out unchecked proceedings and accepts lists" do
    entry = CzechLegalIntelligence.legal_proceedings_entry(InfoSoud.search_by_ico("25725882"))

    assert CzechLegalIntelligence.calculate_data_completeness(%{
             infosoud: entry,
             cuzk: [%{parcel: "1/1"}]
           }) == 50.0
  end

  test "a list the source returned is kept as it is" do
    proceedings = [%{case_number: "1 C 123/2023"}]

    assert CzechLegalIntelligence.legal_proceedings_entry({:ok, proceedings}) == proceedings
  end
end
