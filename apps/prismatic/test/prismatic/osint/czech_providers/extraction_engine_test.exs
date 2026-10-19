defmodule Prismatic.OSINT.CzechProviders.ExtractionEngineTest do
  @moduledoc """
  Regression tests for GitLab #2104: the ARES extractor fetched
  `GET /ekonomicke-subjekty/{ico}` (one base record) but parsed the answer as a search
  envelope, so every record was `{:error, :invalid_response_format}`; and its normaliser
  indexed `pravniForma` as a map (`subject["pravniForma"]["nazev"]`), which raises on the code
  string every ARES v3 record carries, and read the nonexistent `datumZapisu`.

  Runs the captured ARES v3 records (`test/fixtures/ares/`) through
  `ExtractionEngine.parse_ares_response/1`.
  """
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.CzechProviders.ExtractionEngine

  @fixtures Path.expand("../../../fixtures/ares", __DIR__)

  defp raw(ico), do: File.read!(Path.join(@fixtures, "ekonomicke_subjekty_#{ico}.json"))

  test "a base record (the answer of GET /ekonomicke-subjekty/{ico}) is parsed" do
    assert {:ok, company} = ExtractionEngine.parse_ares_response(raw("00177041"))

    assert company.ico == "00177041"
    assert company.name == "Škoda Auto a.s."
    assert company.legal_form == "Akciová společnost"
    assert company.legal_form_code == "121"
    assert company.registration_date == "1990-11-20"
  end

  test "a code outside the code list has no name" do
    record = raw("00177041") |> Jason.decode!() |> Map.put("pravniForma", "999")

    assert {:ok, company} = ExtractionEngine.parse_ares_response(record)
    assert company.legal_form == nil
    assert company.legal_form_code == "999"
  end

  test "a search envelope is still accepted" do
    body = %{"ekonomickeSubjekty" => [Jason.decode!(raw("45317054"))]}

    assert {:ok, %{ico: "45317054"}} = ExtractionEngine.parse_ares_response(body)
  end

  test "a body that is neither is an error" do
    assert ExtractionEngine.parse_ares_response("<html>") == {:error, :invalid_json}

    assert ExtractionEngine.parse_ares_response(%{"kod" => "CHYBA"}) ==
             {:error, :invalid_response_format}

    assert ExtractionEngine.parse_ares_response(%{"ekonomickeSubjekty" => []}) ==
             {:error, :not_found}
  end
end
