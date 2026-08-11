defmodule PrismaticOsintSources.Adapters.Czech.AresRosTest do
  @moduledoc """
  Parser tests for the base register (ROS) extract.

  Run against `test/support/fixtures/ares/ros_26185610.json`, captured verbatim
  from `/ekonomicke-subjekty-ros/26185610`.

  ROS nests its values differently from every other sub-register — scalars as
  `%{"hodnota" => _}`, dates as `%{"datum" => _}`, and an empty map rather than
  null for "not set" — so these tests exist mainly to hold that shape.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.AresRos

  @fixture Path.expand("../../../support/fixtures/ares/ros_26185610.json", __DIR__)

  setup_all do
    payload = @fixture |> File.read!() |> Jason.decode!()
    {:ok, extract} = AresRos.parse(payload)
    %{payload: payload, extract: extract}
  end

  describe "parse/2 — identity" do
    test "unwraps ROS's nested scalar shape", %{extract: extract} do
      assert extract.ico == "26185610"
      assert extract.legal_form == "121", "pravniFormaRos arrives as %{\"hodnota\" => _}"
      assert extract.status == "AKTIVNI"
      assert %Date{} = extract.registered_at
    end

    test "carries a citable source URL", %{extract: extract} do
      assert extract.source_url == "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/26185610"
    end
  end

  describe "parse/2 — data boxes" do
    test "reads the ISDS identifier the old adapter went looking elsewhere for", %{
      extract: extract
    } do
      assert [%{id: "xftccth", type: "20"}] = extract.data_boxes
    end

    test "data_box_ids/1 gives the identifiers directly" do
      payload = %{
        "zaznamy" => [
          %{
            "datoveSchranky" => [
              %{"identifikatorDs" => "aaaaaaa", "typDatoveSchranky" => "20"},
              %{"typDatoveSchranky" => "40"}
            ]
          }
        ]
      }

      assert {:ok, extract} = AresRos.parse(payload)

      assert AresRos.data_box_ids(extract) == ["aaaaaaa"],
             "an entry without an identifier contributes nothing rather than a nil"
    end

    test "a subject with no data box yields an empty list" do
      assert {:ok, extract} = AresRos.parse(%{"zaznamy" => [%{"ico" => "12345678"}]})
      assert extract.data_boxes == []
      assert AresRos.data_box_ids(extract) == []
    end
  end

  describe "parse/2 — agenda authorisations" do
    test "reads the agenda, the authorising body and the period", %{extract: extract} do
      assert [agenda | _] = extract.agenda_authorisations

      assert agenda.agenda == "A120"
      assert agenda.authority_ico == "00215660"
      assert agenda.name == "AGROFERT, a.s."
      assert %Date{} = agenda.valid_from
    end

    test "an authorisation with no end date is current", %{extract: extract} do
      # ROS writes "not set" as an empty map, not null: a naive read of
      # datumZanikuOpravneni would treat %{} as a value and report every
      # authorisation as ended.
      assert Enum.any?(extract.agenda_authorisations, & &1.current?)

      Enum.each(extract.agenda_authorisations, fn a ->
        assert a.current? == is_nil(a.valid_to)
      end)
    end

    test "reads the seat recorded with the authorisation", %{extract: extract} do
      assert [agenda | _] = extract.agenda_authorisations
      assert agenda.municipality == "Praha"
    end
  end

  describe "parse/2 — statutory bodies" do
    test "reads members through ROS's own nesting", %{extract: extract} do
      assert extract.statutory_bodies != []
      assert Enum.all?(extract.statutory_bodies, &(&1.kind in [:person, :organization]))
      assert Enum.any?(extract.statutory_bodies, &is_binary(&1.name))
    end

    test "reports whether the population register vouches for the name", %{extract: extract} do
      assert Enum.any?(extract.statutory_bodies, & &1.name_verified?)

      refute Enum.all?(extract.statutory_bodies, & &1.name_verified?),
             "fixture must retain both flagged and unflagged names to make this meaningful"
    end

    test "a name is verified only when both parts are" do
      payload = %{
        "zaznamy" => [
          %{
            "statutarniOrgany" => [
              %{
                "osobaFyzicka" => %{
                  "osobaRob" => %{
                    "jmeno" => %{"platnostUdajeRob" => "spravny", "hodnota" => "JAN"},
                    "prijmeni" => %{"hodnota" => "NOVOTNÝ"}
                  }
                }
              }
            ]
          }
        ]
      }

      assert {:ok, extract} = AresRos.parse(payload)
      assert [member] = extract.statutory_bodies

      assert member.name == "JAN NOVOTNÝ"

      refute member.name_verified?,
             "a surname ROB has not vouched for makes the whole name unreliable"
    end

    test "reads a legal person sitting on a statutory body" do
      payload = %{
        "zaznamy" => [
          %{
            "statutarniOrgany" => [
              %{
                "osobaFyzicka" => %{},
                "osobaPravnicka" => %{
                  "ico" => "25130072",
                  "obchodniJmeno" => %{"hodnota" => "AGROFERT HOLDING,a.s."}
                }
              }
            ]
          }
        ]
      }

      assert {:ok, extract} = AresRos.parse(payload)

      assert [%{kind: :organization, ico: "25130072", name: "AGROFERT HOLDING,a.s."}] =
               extract.statutory_bodies
    end

    test "survives a member naming nobody" do
      payload = %{
        "zaznamy" => [
          %{"statutarniOrgany" => [%{"osobaFyzicka" => %{}, "osobaPravnicka" => %{}}]}
        ]
      }

      assert {:ok, extract} = AresRos.parse(payload)
      assert [%{name: nil, kind: :organization}] = extract.statutory_bodies
    end
  end

  describe "parse/2 — personal data minimisation" do
    test "fixture does carry dates of birth, so the stripping is exercised", %{payload: payload} do
      assert Jason.encode!(payload) =~ "datumNarozeni",
             "fixture must retain a date of birth, otherwise the test below proves nothing"
    end

    test "no date of birth survives into the parsed result", %{extract: extract} do
      encoded = inspect(extract, limit: :infinity, printable_limit: :infinity)

      refute encoded =~ "datumNarozeni"
      refute encoded =~ ~r/\bnarozeni\b/i
      refute encoded =~ "1953-12-06"
    end
  end

  describe "parse/2 — malformed payloads" do
    test "rejects an envelope with no records" do
      assert AresRos.parse(%{"zaznamy" => []}) == {:error, :no_records}
      assert AresRos.parse(%{"neco" => "jineho"}) == {:error, :no_records}
    end

    test "survives a record with nothing in it" do
      assert {:ok, extract} = AresRos.parse(%{"zaznamy" => [%{}]})

      assert extract.data_boxes == []
      assert extract.agenda_authorisations == []
      assert extract.statutory_bodies == []
      assert extract.legal_form == nil
    end
  end

  describe "fetch/2 — input validation" do
    test "rejects a malformed ICO without issuing a request" do
      assert AresRos.fetch("not-an-ico") == {:error, :invalid_ico}
      assert AresRos.fetch("1234567") == {:error, :invalid_ico}
    end
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.AresRosLiveTest do
  @moduledoc """
  Live-endpoint test for the base register.

  `async: false`: every ARES reader draws on one ten-token bucket.
  """

  use ExUnit.Case, async: false
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintSources.Adapters.Czech.AresRos

  @moduletag :integration

  test "returns a real data box identifier" do
    case with_ares_capacity(fn -> AresRos.fetch("26185610") end) do
      {:ok, extract} ->
        assert extract.ico == "26185610"
        assert [id | _] = AresRos.data_box_ids(extract)
        assert is_binary(id) and byte_size(id) > 0

      {:error, reason} ->
        flunk("live ARES ROS lookup failed: #{inspect(reason)}")
    end
  end
end
