defmodule PrismaticVisitorIntelligence.Fingerprinting.CompanyResolverTest do
  @moduledoc """
  Regression tests for GitLab #2104: `Adapters.Czech.Ares` now maps the ARES v3 base record,
  where `business_activities` is the list of CZ-NACE codes (no names) or `nil` when the
  record has no `czNace`. `CompanyResolver.extract_industry_from_ares/1` matched only `[]`
  and `[main | _]`, so a `nil` raised CaseClauseError inside the resolution task, and a code
  without a name gave `industry: nil` through `Map.get(main, :name, "Unknown")`.

  The records are captured ARES v3 responses run through the real adapter mapping.
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticVisitorIntelligence.Fingerprinting.CompanyResolver

  @fixtures Path.expand(
              "../../../../prismatic_osint_sources/test/support/fixtures/ares",
              __DIR__
            )

  defp ares_record(ico) do
    @fixtures
    |> Path.join("ekonomicke_subjekty_#{ico}.json")
    |> File.read!()
    |> Jason.decode!()
    |> Ares.format_record()
  end

  test "a record without czNace resolves with an unknown industry instead of raising" do
    company = "00177041" |> ares_record() |> Map.put(:business_activities, nil)

    resolution = CompanyResolver.format_ares_company(company, "skoda-auto.cz")

    assert resolution.industry == nil
    assert resolution.registration.registration_number == "00177041"
  end

  test "CZ-NACE codes without names give an unknown industry" do
    company = ares_record("00177041")
    assert [%{code: _code, name: nil} | _] = company.business_activities

    assert CompanyResolver.format_ares_company(company, "skoda-auto.cz").industry == nil
  end

  test "positive control: a named main activity is the industry" do
    company =
      "00177041"
      |> ares_record()
      |> Map.put(:business_activities, [%{code: "29100", name: "Výroba motorových vozidel"}])

    assert CompanyResolver.format_ares_company(company, "skoda-auto.cz").industry ==
             "Výroba motorových vozidel"
  end
end
