defmodule Prismatic.Registries.JusticeClientCommercialOfflineTest do
  @moduledoc """
  Offline coverage for the public-register half of the Justice client.

  `search_commercial_register/1` requested `/ias/ui/rejstrik` and matched
  `table.result-table tr`; `get_commercial_details/1` requested
  `/ias/ui/rejstrik-detail` and read `.ico`, `.legal-form`,
  `.statutory-representatives tr`. None of that exists on or.justice.cz, so a
  name search always returned `{:ok, []}`. Both now go through
  `Prismatic.OSINT.CzechLegal.Clients.CommercialRegister` and are tested here
  against captured live pages (GitLab #2093).
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.Registries.JusticeClient

  describe "search_commercial_register/1" do
    test "returns the register's hits" do
      stub(&Fixtures.route/1)

      assert {:ok, [entry]} = JusticeClient.search_commercial_register("REDACTED HOLDING")

      assert %{
               name: "REDACTED HOLDING, SE",
               ico: "27927822",
               court: "Městský soud v Praze",
               file_number: "H 7",
               status: nil,
               struck_off: false,
               subjekt_id: "329650"
             } = entry

      assert entry.detail_url =~ "subjektId=329650&typ=PLATNY"
    end

    test "the register's zero-hit answer is {:ok, []}" do
      stub(&Fixtures.route/1)

      assert {:ok, []} = JusticeClient.search_commercial_register("zzqxqzzneexistujexq")
    end

    test "an unreadable register is an error, not {:ok, []}" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "") end)
      assert {:error, {:http_error, 500}} = JusticeClient.search_commercial_register("REDACTED")

      stub(fn conn -> Req.Test.html(conn, "<html><body></body></html>") end)

      assert {:error, {:unexpected_page, :no_result_container}} =
               JusticeClient.search_commercial_register("REDACTED")
    end
  end

  describe "get_commercial_details/1" do
    test "resolves the IČO to its subjektId and reads the current extract" do
      stub(&Fixtures.route/1)

      assert {:ok, details} = JusticeClient.get_commercial_details("21612455")

      assert details.subjekt_id == "1239464"

      # The same top-level keys as a search entry: the registries LiveView
      # lists either kind and reads `:name` / `:ico` (it rendered "N/A").
      assert details.name == "Nový Opatov s.r.o."
      assert details.ico == "21612455"

      assert details.basic_info == %{
               name: "Nový Opatov s.r.o.",
               ico: "21612455",
               address: "Havlíčkova 1030/1, Nové Město, 110 00 Praha 1",
               legal_form: "Společnost s ručením omezeným",
               registration_date: ~D[2024-05-15]
             }

      assert details.court_registration == %{
               court_name: "Městský soud v Praze",
               file_mark: "C 403900",
               registration_date: ~D[2024-05-15]
             }

      assert [%{name: "Ing. PETR VZOROVÝ", function: "jednatel", from_date: ~D[2024-05-15]}, _] =
               details.statutory_representatives

      assert details.supervisory_board == []

      assert Enum.map(details.shareholders, & &1.name) == [
               "REDACTED HOLDING, SE",
               "Starochodovská a.s."
             ]

      assert details.share_capital.currency == "CZK"
      assert Decimal.equal?(details.share_capital.amount, Decimal.new("20000"))
    end

    test "an IČO the register does not list is :not_found" do
      stub(&Fixtures.route/1)

      assert {:error, :not_found} = JusticeClient.get_commercial_details("00000019")
    end

    test "a struck-off subject has no current extract" do
      stub(&Fixtures.route/1)

      assert {:error, :no_current_extract} = JusticeClient.get_commercial_details("28194306")
    end

    test "an unreadable register is not :not_found" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 503, "") end)

      assert {:error, {:http_error, 503}} = JusticeClient.get_commercial_details("25725882")
    end
  end

  describe "one shape for the registries LiveView" do
    test "a search entry and a detail both carry :name and :ico at the top" do
      stub(&Fixtures.route/1)

      assert {:ok, [entry]} = JusticeClient.search_commercial_register("REDACTED HOLDING")
      assert {:ok, detail} = JusticeClient.get_commercial_details("27927822")

      for result <- [entry, detail] do
        assert Map.get(result, :name) == "REDACTED HOLDING, SE"
        assert Map.get(result, :ico) == "27927822"
      end
    end
  end
end
