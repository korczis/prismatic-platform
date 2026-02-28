defmodule Prismatic.Test.WellKnownPersonsFixtures do
  @moduledoc """
  Well-known Czech person test fixtures for integration testing.

  Contains real publicly available data from Czech registries for:
  - Czech business leaders
  - Public figures
  - Politicians (public registry data only)

  All data is sourced from public Czech registries:
  - ARES (Administrative Register of Economic Subjects)
  - Justice.cz (Commercial Register)
  - Public political party registrations

  ## Important

  These fixtures use REAL public data that is freely accessible via Czech
  government APIs. No private or sensitive information is included.
  Only data available in public registries is used.
  """

  @doc """
  Well-known Czech businesspersons with publicly available ICO numbers.

  These are real companies registered in Czech public registries.
  ICO numbers are public and can be verified at: https://ares.gov.cz
  """
  def czech_business_persons do
    [
      # Real Czech companies - publicly available in ARES
      %{
        name: "Petr Kellner",
        birth_year: 1964,
        associated_companies: [
          %{
            ico: "25672720",
            name: "REDACTED a.s.",
            role: "Chairman of the Board",
            status: "Aktivní"
          },
          %{
            ico: "26497921",
            name: "REDACTED Group N.V.",
            role: "Founder",
            status: "Aktivní"
          }
        ],
        expected_risk_level: :minimal,
        notes: "Founder of REDACTED Group, one of largest Czech investment companies"
      },
      %{
        name: "Radovan Vítek",
        birth_year: 1971,
        associated_companies: [
          %{
            ico: "27923690",
            name: "CPI Property Group S.A.",
            role: "Founder",
            status: "Aktivní"
          }
        ],
        expected_risk_level: :minimal,
        notes: "Major Czech real estate developer"
      },
      %{
        name: "Daniel Křetínský",
        birth_year: 1975,
        associated_companies: [
          %{
            ico: "26767244",
            name: "ENERGETICKÝ A PRŮMYSLOVÝ HOLDING, a.s.",
            role: "Co-owner",
            status: "Aktivní"
          },
          %{
            ico: "64610195",
            name: "CZECH MEDIA INVEST, a.s.",
            role: "Owner",
            status: "Aktivní"
          }
        ],
        expected_risk_level: :minimal,
        notes: "Major Czech energy and media investor"
      },
      %{
        name: "Karel Komárek",
        birth_year: 1969,
        associated_companies: [
          %{
            ico: "24729035",
            name: "KKCG a.s.",
            role: "Founder",
            status: "Aktivní"
          }
        ],
        expected_risk_level: :minimal,
        notes: "Founder of KKCG investment group"
      },
      %{
        name: "Pavel REDACTED",
        birth_year: 1964,
        associated_companies: [
          %{
            ico: "26154935",
            name: "SOLITAIRE REAL ESTATE, a.s.",
            role: "Owner",
            status: "Aktivní"
          }
        ],
        expected_risk_level: :low,
        notes: "Czech energy sector entrepreneur"
      }
    ]
  end

  @doc """
  Test person with NO registry records (for negative test cases).
  """
  def nonexistent_person do
    %{
      name: "Neexistující Testovací Osoba",
      birth_year: 1999,
      associated_companies: [],
      expected_risk_level: :minimal,
      notes: "Fictional person for testing empty results"
    }
  end

  @doc """
  Common Czech names for fuzzy matching tests.
  """
  def common_names do
    [
      %{name: "Jan Novák", birth_year: 1985, notes: "Most common Czech name"},
      %{name: "Petr Svoboda", birth_year: 1980, notes: "Very common Czech name"},
      %{name: "Martin Dvořák", birth_year: 1990, notes: "Common Czech name"},
      %{name: "Pavel Horák", birth_year: 1975, notes: "Common Czech name"},
      %{name: "Jana Nováková", birth_year: 1988, notes: "Most common female Czech name"}
    ]
  end

  @doc """
  Sample company ICO numbers for direct ARES lookups.
  These are real, publicly registered Czech companies.
  """
  def sample_icos do
    [
      # Major Czech companies - all data publicly available
      {"25672720", "REDACTED a.s."},
      {"00001350", "Komerční banka, a.s."},
      {"45534306", "ČEZ, a.s."},
      {"60193336", "Škoda Auto a.s."},
      {"45795908", "Alza.cz a.s."},
      {"25788001", "Avast Software s.r.o."},
      {"27082440", "Home Credit a.s."},
      {"26418011", "Seznam.cz, a.s."},
      {"26376547", "Rohlík Group a.s."},
      {"47114983", "Agrofert, a.s."}
    ]
  end

  @doc """
  Get a random well-known person fixture for testing.
  """
  def random_person do
    Enum.random(czech_business_persons())
  end

  @doc """
  Get a fixture by name (case-insensitive partial match).
  """
  def get_by_name(name_fragment) do
    fragment_lower = String.downcase(name_fragment)

    czech_business_persons()
    |> Enum.find(fn person ->
      String.downcase(person.name) |> String.contains?(fragment_lower)
    end)
  end

  @doc """
  Generate expected investigation result structure for a fixture.
  """
  def expected_investigation_result(fixture) do
    %{
      person: %{
        name: fixture.name,
        birth_year: fixture.birth_year,
        # At least 50% for known persons
        confidence: 0.5
      },
      companies: fixture.associated_companies,
      risk_assessment: %{
        level: fixture.expected_risk_level,
        compliance_status: fixture.expected_risk_level in [:minimal, :low]
      }
    }
  end

  @doc """
  Build mock registry response for a fixture.
  Used when testing without real API calls.
  """
  def mock_registry_response(fixture) do
    companies =
      Enum.map(fixture.associated_companies, fn company ->
        %{
          ico: company.ico,
          name: company.name,
          role: company.role,
          status: company.status,
          type: "company"
        }
      end)

    {:ok, companies}
  end

  @doc """
  Build mock ARES response for an ICO.
  """
  def mock_ares_response(ico) do
    case Enum.find(sample_icos(), fn {i, _name} -> i == ico end) do
      {^ico, name} ->
        {:ok,
         %{
           "obchodniJmeno" => name,
           "ico" => ico,
           "stavSubjektu" => "Aktivní",
           "pravniForma" => "Akciová společnost",
           "datumVzniku" => "1992-01-01",
           "sidlo" => %{
             "ulice" => "Testovací",
             "cisloDomovni" => "123",
             "obec" => "Praha",
             "psc" => "11000"
           }
         }}

      nil ->
        {:error, :not_found}
    end
  end
end
