defmodule PrismaticOsintSources.Adapters.Czech.AresCommonTest do
  @moduledoc """
  Tests for the machinery every ARES sub-register reader shares.

  The status classification below matters more than its size suggests: ARES
  answers "this subject has no record in that register" and "there is no such
  endpoint" with the same status code and different bodies, and treating the
  first as a fault is how a run of perfectly ordinary lookups trips a circuit
  breaker shared with unrelated calls. The bodies asserted here were captured
  from the live service.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.AresCommon

  describe "classify_404/1" do
    test "a subject absent from a register is an answer, not a fault" do
      # Captured from /ekonomicke-subjekty-rpsh/26185610 — a company is not a
      # political party, so the parties register has no record of it.
      body = %{
        "kod" => "NENALEZENO",
        "popis" => "Nebyl nalezen žádný subjekt, který by odpovídal zadaným hodnotám.",
        "subKod" => "VYSTUP_SUBJEKT_NENALEZEN"
      }

      assert AresCommon.classify_404(body) == :not_found
    end

    test "a missing endpoint is a fault on our side" do
      # Captured from a deliberately wrong path. Note the entirely different
      # shape: this is the framework's own 404, not ARES answering a question.
      body = %{
        "timestamp" => "2026-08-01T22:42:53.841+00:00",
        "status" => 404,
        "error" => "Not Found",
        "path" => "/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty-bogus/26185610"
      }

      assert AresCommon.classify_404(body) == :unknown_endpoint
    end

    test "classifies an undecoded JSON body" do
      assert AresCommon.classify_404(~s({"kod":"NENALEZENO"})) == :not_found
      assert AresCommon.classify_404(~s({"error":"Not Found"})) == :unknown_endpoint
    end

    test "defaults to not_found for an unrecognised body" do
      # The safer default: mistaking a real fault for an ordinary answer costs a
      # missed alert, while the reverse trips a breaker and fails healthy calls.
      assert AresCommon.classify_404("<html>gateway</html>") == :not_found
      assert AresCommon.classify_404(nil) == :not_found
    end
  end

  describe "classify_400/1" do
    test "a query matching more than ARES will return is actionable, not an outage" do
      # Captured by searching obchodniJmeno "Nováková" — a common surname
      # reaches this routinely.
      body = %{
        "kod" => "CHYBA_VSTUPU",
        "popis" => "Zadaný dotaz vrací příliš mnoho výsledků (8 554).",
        "subKod" => "VYSTUP_PRILIS_MNOHO_VYSLEDKU"
      }

      assert AresCommon.classify_400(body) == :too_many_results
    end

    test "a request naming a field ARES does not index reads as an empty query" do
      # Captured by posting {"jmeno": "Novák"}: ARES has no person-name field,
      # so it reports that nothing searchable was supplied.
      body = %{"kod" => "CHYBA_VSTUPU", "subKod" => "VSTUP_PRAZDNY"}

      assert AresCommon.classify_400(body) == :empty_query
    end

    test "an unrecognised 400 stays a generic API error rather than being guessed at" do
      assert {:api_error, 400, _} = AresCommon.classify_400(%{"kod" => "SOMETHING_NEW"})
      assert {:api_error, 400, _} = AresCommon.classify_400("not json")
    end
  end

  describe "validate_ico/1" do
    test "accepts exactly eight digits" do
      assert AresCommon.validate_ico("26185610") == :ok
    end

    test "rejects anything else without a request" do
      assert AresCommon.validate_ico("1234567") == {:error, :invalid_ico}
      assert AresCommon.validate_ico("123456789") == {:error, :invalid_ico}
      assert AresCommon.validate_ico("2618561a") == {:error, :invalid_ico}
      assert AresCommon.validate_ico("") == {:error, :invalid_ico}
      assert AresCommon.validate_ico(nil) == {:error, :invalid_ico}
    end
  end

  describe "primary_record/1" do
    test "prefers the record ARES flags as primary" do
      payload = %{
        "zaznamy" => [
          %{"ico" => "1", "primarniZaznam" => false},
          %{"ico" => "2", "primarniZaznam" => true}
        ]
      }

      assert {:ok, %{"ico" => "2"}} = AresCommon.primary_record(payload)
    end

    test "falls back to the first record when none is flagged" do
      payload = %{"zaznamy" => [%{"ico" => "1"}, %{"ico" => "2"}]}
      assert {:ok, %{"ico" => "1"}} = AresCommon.primary_record(payload)
    end

    test "rejects an empty or absent envelope" do
      assert AresCommon.primary_record(%{"zaznamy" => []}) == {:error, :no_records}
      assert AresCommon.primary_record(%{}) == {:error, :no_records}
      assert AresCommon.primary_record(nil) == {:error, :no_records}
    end
  end

  describe "in_force_entry/1 and latest_value/1" do
    @entries [
      %{"hodnota" => "old", "datumZapisu" => "1998-01-01", "datumVymazu" => "2005-06-30"},
      %{"hodnota" => "current", "datumZapisu" => "2005-07-01"}
    ]

    test "returns the entry that has not been struck" do
      assert AresCommon.latest_value(@entries) == "current"
    end

    test "ignores document order, which ARES does not guarantee" do
      assert AresCommon.latest_value(Enum.reverse(@entries)) == "current"
    end

    test "falls back to the most recently written entry when all are struck" do
      struck = Enum.map(@entries, &Map.put(&1, "datumVymazu", "2019-01-01"))

      assert AresCommon.latest_value(struck) == "current",
             "a dissolved subject should still report its last known value"
    end

    test "handles absent and malformed input" do
      assert AresCommon.latest_value(nil) == nil
      assert AresCommon.latest_value([]) == nil
      assert AresCommon.in_force_entry([nil, "junk"]) == nil
    end
  end

  describe "natural_person/1 — data minimisation" do
    @vr_person %{
      "jmeno" => "LIBOR",
      "prijmeni" => "NĚMEČEK",
      "datumNarozeni" => "1971-05-22",
      "statniObcanstvi" => "CZ",
      "adresa" => %{
        "kodStatu" => "CZ",
        "nazevObce" => "Praha",
        "nazevUlice" => "Královny Žofie",
        "cisloDomovni" => 1692,
        "cisloOrientacni" => 17,
        "psc" => 14_800,
        "textovaAdresa" => "Královny Žofie 1692/17, Kunratice, 14800 Praha 4"
      }
    }

    test "never reads the date of birth" do
      result = AresCommon.natural_person(@vr_person)
      encoded = inspect(result, limit: :infinity, printable_limit: :infinity)

      refute encoded =~ "1971-05-22"
      refute Map.has_key?(result, :date_of_birth)
      refute Map.has_key?(result, :datumNarozeni)
    end

    test "keeps location at municipality level and drops the street" do
      result = AresCommon.natural_person(@vr_person)

      assert result.municipality == "Praha"
      assert result.country == "CZ"
      assert result.address == nil

      encoded = inspect(result, limit: :infinity, printable_limit: :infinity)
      refute encoded =~ "Královny Žofie"
      refute encoded =~ "1692"
      refute encoded =~ "14800"
    end

    test "carries no ICO, which only an organization has" do
      assert AresCommon.natural_person(@vr_person).ico == nil
      assert AresCommon.natural_person(@vr_person).kind == :person
    end

    test "reads nationality from statniObcanstvi where RZP gives no address" do
      # RZP states name fields at the top level and no address at all.
      rzp_person = %{
        "jmeno" => "Irena",
        "prijmeni" => "Hlaváčková",
        "datumNarozeni" => "1950-09-26",
        "statniObcanstvi" => "CZ"
      }

      result = AresCommon.natural_person(rzp_person)

      assert result.country == "CZ"
      assert result.municipality == nil
      assert result.address == nil
      refute inspect(result) =~ "1950-09-26"
    end
  end

  describe "legal_person/1" do
    test "retains the seat address, a public business fact" do
      org = %{
        "ico" => "25130072",
        "obchodniJmeno" => "AGROFERT HOLDING,a.s.",
        "adresa" => %{
          "kodStatu" => "CZ",
          "nazevObce" => "Praha",
          "textovaAdresa" => "Roháčova 1101/89, Žižkov, 13000 Praha 3"
        }
      }

      result = AresCommon.legal_person(org)

      assert result.kind == :organization
      assert result.ico == "25130072"
      assert result.name == "AGROFERT HOLDING,a.s."
      assert result.address == "Roháčova 1101/89, Žižkov, 13000 Praha 3"
      assert result.municipality == "Praha"
    end

    test "survives an organization with no address" do
      result = AresCommon.legal_person(%{"ico" => "12345678"})

      assert result.address == nil
      assert result.municipality == nil
    end
  end

  describe "person_name/1" do
    test "includes academic titles where the register carries them" do
      person = %{
        "titulPredJmenem" => "Ing.",
        "jmeno" => "Daniel",
        "prijmeni" => "Kurucz",
        "titulZaJmenem" => "MBA"
      }

      assert AresCommon.person_name(person) == "Ing. Daniel Kurucz MBA"
    end

    test "omits titles the register does not carry" do
      assert AresCommon.person_name(%{"jmeno" => "LIBOR", "prijmeni" => "NĚMEČEK"}) ==
               "LIBOR NĚMEČEK"
    end

    test "returns nil rather than an empty string when nothing is named" do
      assert AresCommon.person_name(%{}) == nil
      assert AresCommon.person_name(%{"jmeno" => "", "prijmeni" => ""}) == nil
    end
  end

  describe "parse_amount/1" do
    test "treats ARES's semicolon as the decimal separator" do
      assert Decimal.equal?(AresCommon.parse_amount("390000000;00"), Decimal.new("390000000.00"))
    end

    test "strips non-breaking and narrow no-break thousands separators" do
      nbsp = "1 000 000;00"
      narrow = "390 000;50"

      assert Decimal.equal?(AresCommon.parse_amount(nbsp), Decimal.new("1000000.00"))
      assert Decimal.equal?(AresCommon.parse_amount(narrow), Decimal.new("390000.50"))
    end

    test "accepts numbers as given" do
      assert Decimal.equal?(AresCommon.parse_amount(42), Decimal.new(42))
      assert Decimal.equal?(AresCommon.parse_amount(1.5), Decimal.from_float(1.5))
    end

    test "returns nil rather than a wrong number" do
      assert AresCommon.parse_amount("not a number") == nil
      assert AresCommon.parse_amount(nil) == nil
      assert AresCommon.parse_amount(%{}) == nil
    end

    property "never raises and never invents a value" do
      generator =
        StreamData.one_of([
          StreamData.string(:printable),
          StreamData.string(:alphanumeric),
          StreamData.map(
            StreamData.tuple({StreamData.integer(), StreamData.integer(0..99)}),
            fn {whole, frac} -> "#{whole};#{String.pad_leading(to_string(frac), 2, "0")}" end
          )
        ])

      check all(input <- generator) do
        case AresCommon.parse_amount(input) do
          nil -> :ok
          %Decimal{} -> :ok
        end
      end
    end
  end

  describe "parse_date/1" do
    test "reads a plain ISO date" do
      assert AresCommon.parse_date("2000-07-01") == ~D[2000-07-01]
    end

    test "reads a date with a time part appended" do
      assert AresCommon.parse_date("2000-07-01T00:00:00Z") == ~D[2000-07-01]
    end

    test "returns nil rather than a wrong date" do
      assert AresCommon.parse_date("not a date") == nil
      assert AresCommon.parse_date(nil) == nil
      assert AresCommon.parse_date(12_345) == nil
    end
  end

  describe "detail_url/1" do
    test "builds a per-subject citable URL" do
      assert AresCommon.detail_url("26185610") ==
               "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/26185610"
    end

    test "falls back to the index when no subject is given" do
      assert AresCommon.detail_url(nil) == "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail"
    end
  end

  describe "fetch/3 — input validation" do
    test "rejects a malformed ICO before issuing a request" do
      assert AresCommon.fetch("vr", "not-an-ico") == {:error, :invalid_ico}
      assert AresCommon.fetch("rzp", "1234567") == {:error, :invalid_ico}
    end
  end
end
