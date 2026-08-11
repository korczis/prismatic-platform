defmodule PrismaticOsintSources.Adapters.Czech.AresResTest do
  @moduledoc """
  Parser tests for the ČSÚ statistical register (RES) extract.

  Run against `test/support/fixtures/ares/res_26185610.json`, captured verbatim
  from `/ekonomicke-subjekty-res/26185610`.

  The module under test replaces one that requested
  `apl.czso.cz/res/api/v1/subjects/by-ico/{ico}` — a path that answers 404,
  because ČSÚ publishes no such API. The old adapter was well formed and aimed
  at nothing.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.AresRes

  @fixture Path.expand("../../../support/fixtures/ares/res_26185610.json", __DIR__)

  setup_all do
    payload = @fixture |> File.read!() |> Jason.decode!()
    {:ok, extract} = AresRes.parse(payload)
    %{payload: payload, extract: extract}
  end

  describe "parse/2 — identity" do
    test "reads the subject", %{extract: extract} do
      assert extract.ico == "26185610"
      assert extract.name == "AGROFERT, a.s."
      assert extract.legal_form == "121"
      assert %Date{} = extract.registered_at
    end

    test "carries a citable source URL", %{extract: extract} do
      assert extract.source_url == "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/26185610"
      assert %DateTime{} = extract.retrieved_at
    end
  end

  describe "parse/2 — classification" do
    test "reads every NACE activity, not only the predominant one", %{extract: extract} do
      assert length(extract.activities) > 1
      assert Enum.all?(extract.activities, &is_binary/1)
      assert length(extract.activities_nace2008) > 1
    end

    test "reads the predominant activity separately", %{extract: extract} do
      assert extract.predominant_activity == "46850"
      assert extract.predominant_activity_nace2008 == "46750"
    end

    test "exposes codebook codes verbatim rather than guessing at labels", %{extract: extract} do
      # Mapping these without the ČSÚ codebook would produce labels
      # indistinguishable from real ones. The codes are the honest answer.
      assert extract.institutional_sector == "11002"
      assert extract.size_band == "310"
    end

    test "reads territorial codes", %{extract: extract} do
      assert extract.territorial_unit == "547034"
      assert extract.district_nuts_lau == "CZ0100"
    end

    test "reads the seat from the register rather than requiring a second lookup", %{
      extract: extract
    } do
      assert extract.municipality == "Praha"
      assert extract.region == "Hlavní město Praha"
      assert extract.seat_address =~ "Pyšelská"
    end
  end

  describe "parse/2 — malformed payloads" do
    test "rejects an envelope with no records" do
      assert AresRes.parse(%{"zaznamy" => []}) == {:error, :no_records}
      assert AresRes.parse(%{"neco" => "jineho"}) == {:error, :no_records}
    end

    test "survives a record carrying no classification at all" do
      assert {:ok, extract} = AresRes.parse(%{"zaznamy" => [%{"ico" => "12345678"}]})

      assert extract.activities == []
      assert extract.predominant_activity == nil
      assert extract.institutional_sector == nil
      assert extract.municipality == nil
    end

    test "discards values that are not plain strings rather than passing them on" do
      # detail_url/1 and every downstream consumer expect a string or nothing;
      # letting another shape through moves the failure somewhere further from
      # the payload that caused it.
      payload = %{
        "zaznamy" => [
          %{
            "ico" => "12345678",
            "czNacePrevazujici" => %{"unexpected" => "shape"},
            "czNace" => ["46850", 123, nil, "10130"]
          }
        ]
      }

      assert {:ok, extract} = AresRes.parse(payload)
      assert extract.predominant_activity == nil
      assert extract.activities == ["46850", "10130"]
    end
  end

  describe "fetch/2 — input validation" do
    test "rejects a malformed ICO without issuing a request" do
      assert AresRes.fetch("not-an-ico") == {:error, :invalid_ico}
      assert AresRes.fetch("1234567") == {:error, :invalid_ico}
    end
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.AresResLiveTest do
  @moduledoc """
  Live-endpoint test for the statistical register.

  `async: false`: every ARES reader draws on one ten-token bucket.
  """

  use ExUnit.Case, async: false
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintSources.Adapters.Czech.AresRes

  @moduletag :integration

  test "the endpoint the old adapter could not find does answer" do
    case with_ares_capacity(fn -> AresRes.fetch("26185610") end) do
      {:ok, extract} ->
        assert extract.ico == "26185610"
        assert extract.activities != []
        assert is_binary(extract.predominant_activity)

      {:error, reason} ->
        flunk("live ARES RES lookup failed: #{inspect(reason)}")
    end
  end
end
