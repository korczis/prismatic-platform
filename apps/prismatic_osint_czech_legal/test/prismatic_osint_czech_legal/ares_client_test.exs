defmodule PrismaticOsintCzechLegal.AresClientTest do
  @moduledoc """
  Regression tests for GitLab #2104: `AresClient.lookup_ico/1` returned the raw `pravniForma`
  code as the legal form, read the subject state from `stavSubjektu` (a VR-source field the
  base record does not carry) and filled every missing value with the invented string
  "Unknown".

  The record is the captured ARES v3 response of Škoda Auto a.s. in
  `apps/prismatic_osint_sources/test/support/fixtures/ares/` (this app depends on
  `:prismatic_osint_sources`).
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintCzechLegal.AresClient

  @record_path Path.expand(
                 "../../../prismatic_osint_sources/test/support/fixtures/ares/" <>
                   "ekonomicke_subjekty_00177041.json",
                 __DIR__
               )

  defp record, do: @record_path |> File.read!() |> Jason.decode!()

  test "positive control: the record has a code string and no stavSubjektu" do
    assert record()["pravniForma"] == "121"
    refute Map.has_key?(record(), "stavSubjektu")
  end

  test "the legal form is named from the code list and the code is kept" do
    company = AresClient.extract_company_data(record(), "00177041")

    assert company.name == "Škoda Auto a.s."
    assert company.legal_form == "Akciová společnost"
    assert company.legal_form_code == "121"
  end

  test "the subject state is not in the base record" do
    assert AresClient.extract_company_data(record(), "00177041").state == nil
  end

  test "missing values are nil, never the string \"Unknown\"" do
    company = AresClient.extract_company_data(%{}, "00177041")

    assert company.name == nil
    assert company.legal_form == nil
    assert company.legal_form_code == nil
    assert company.state == nil
  end
end
