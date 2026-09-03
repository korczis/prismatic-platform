defmodule Prismatic.Registries.AresClientOfflineTest do
  @moduledoc """
  Offline regression coverage for the ARES v3 client (no socket is opened; see
  `Prismatic.Registries.OfflineCase`).

  Pins the 2026-07-29 fix: `/ekonomicke-subjekty/vyhledat` accepts only a POST
  with a JSON `EkonomickeSubjektyKomplexFiltr` body, and the free-text filter
  is `obchodniJmeno`. The previous GET with `nazev` / `jmeno` query params was
  rejected with 400 CHYBA_VSTUPU on every call. The live-network suite in
  `ares_client_test.exs` proves the same against the real API when run with
  `--include live_network`.
  """

  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Registries.AresClient

  @search_path "/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/vyhledat"

  defp capture_json_request(conn) do
    {:ok, body, conn} = Plug.Conn.read_body(conn)

    send(
      self(),
      {:ares_request, conn.method, conn.request_path, conn.query_string, Jason.decode!(body)}
    )

    conn
  end

  defp subject(ico, name) do
    %{
      "ico" => ico,
      "obchodniJmeno" => name,
      "pravniForma" => %{"kod" => "112", "nazev" => "Společnost s ručením omezeným"},
      "sidlo" => %{
        "nazevUlice" => "Kotlářská",
        "cisloDomovni" => 12,
        "cisloOrientacni" => 3,
        "nazevObce" => "Brno",
        "psc" => 60_200,
        "kodStatu" => "CZ"
      },
      "stavSubjektu" => "AKTIVNI",
      "datumVzniku" => "2015-04-01"
    }
  end

  describe "search_by_name/1" do
    test "POSTs a JSON obchodniJmeno filter to the v3 search endpoint" do
      stub(fn conn ->
        conn = capture_json_request(conn)

        Req.Test.json(conn, %{
          "pocetCelkem" => 1,
          "ekonomickeSubjekty" => [subject("12345678", "Padeliky Brno s.r.o.")]
        })
      end)

      assert {:ok, [entity]} = AresClient.search_by_name("Padeliky Brno")

      assert_received {:ares_request, "POST", @search_path, "", body}
      assert body["obchodniJmeno"] == "Padeliky Brno"
      assert body["start"] == 0 and body["pocet"] == 100

      refute Map.has_key?(body, "nazev"),
             "the pre-fix GET parameter must not come back as a body field"

      assert entity.ico == "12345678"
      assert entity.name == "Padeliky Brno s.r.o."
      assert entity.legal_form == %{code: "112", name: "Společnost s ručením omezeným"}
      assert entity.address.city == "Brno"
      assert entity.address.full_address == "Kotlářská, 12/3, Brno, 60200"
      assert entity.status == "AKTIVNI"
    end

    test "zero matches is {:ok, []}, not an error" do
      stub(fn conn -> Req.Test.json(conn, %{"pocetCelkem" => 0, "ekonomickeSubjekty" => []}) end)
      assert {:ok, []} = AresClient.search_by_name("Nonexistent Company")
    end

    test "a validation rejection is surfaced as an API error with the body" do
      stub(fn conn ->
        conn
        |> Plug.Conn.put_status(400)
        |> Req.Test.json(%{"kod" => "CHYBA_VSTUPU", "popis" => "Chybný vstup"})
      end)

      assert {:error, {:api_error, 400, %{"kod" => "CHYBA_VSTUPU"}}} =
               AresClient.search_by_name("x")
    end
  end

  describe "search_by_person/1" do
    test "searches obchodniJmeno with a POST body, never the nonexistent jmeno query filter" do
      stub(fn conn ->
        conn = capture_json_request(conn)

        Req.Test.json(conn, %{
          "pocetCelkem" => 1,
          "ekonomickeSubjekty" => [subject("87654321", "Jan Novák")]
        })
      end)

      assert {:ok, [%{name: "Jan Novák", ico: "87654321"}]} =
               AresClient.search_by_person("Jan Novák")

      assert_received {:ares_request, "POST", @search_path, "", body}
      assert body["obchodniJmeno"] == "Jan Novák"
      assert body["pocet"] == 50
      refute Map.has_key?(body, "jmeno")
    end
  end

  describe "get_by_ico/1" do
    test "still uses GET on the detail resource" do
      stub(fn conn ->
        send(self(), {:ares_request, conn.method, conn.request_path})
        Req.Test.json(conn, subject("12345678", "Padeliky Brno s.r.o."))
      end)

      assert {:ok, %{ico: "12345678"}} = AresClient.get_by_ico("12345678")

      assert_received {:ares_request, "GET",
                       "/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/12345678"}
    end

    test "404 is :not_found" do
      stub(fn conn -> conn |> Plug.Conn.put_status(404) |> Req.Test.json(%{}) end)
      assert {:error, :not_found} = AresClient.get_by_ico("00000000")
    end
  end
end
