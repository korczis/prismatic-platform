defmodule Prismatic.Registries.AresClientOfflineTest do
  @moduledoc """
  Offline regression coverage for the ARES v3 client (no socket is opened; see
  `Prismatic.Registries.OfflineCase`).

  Pins three fixes:

    * 2026-07-29: `/ekonomicke-subjekty/vyhledat` accepts only a POST with a
      JSON `EkonomickeSubjektyKomplexFiltr` body, and the free-text filter is
      `obchodniJmeno`. The previous GET with `nazev` / `jmeno` query params was
      rejected with 400 CHYBA_VSTUPU on every call.
    * GitLab #2122: a search page holding fewer subjects than its `pocetCelkem`
      is `{:partial, subjects, total}`; `test/fixtures/ares/vyhledat_*.json`
      are captured search answers (2026-10-20).
    * GitLab #2094: the field mapping reads what an ARES v3 base record really
      carries. Every subject below is served from an unmodified record in
      `test/fixtures/ares/` (fetched 2026-10-18, see its README.md). Where a
      test needs a state no captured record has, it derives it from a captured
      record and says so in the test name.

  The live-network suite in `ares_client_test.exs` checks the request side
  against the real API when run with `--include live_network`.
  """

  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Registries.AresClient

  @fixtures_dir Path.expand("../../fixtures/ares", __DIR__)
  @rest "/ekonomicke-subjekty-v-be/rest"
  @search_path @rest <> "/ekonomicke-subjekty/vyhledat"

  @skoda "00177041"
  @sberbank "25083325"
  @komercni_banka "45317054"

  defp raw_fixture(name), do: File.read!(Path.join(@fixtures_dir, name))
  defp record_json(ico), do: raw_fixture("ekonomicke_subjekty_#{ico}.json")
  defp record(ico), do: Jason.decode!(record_json(ico))

  defp send_json(conn, body) when is_binary(body) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(200, body)
  end

  # Answers a detail request with the captured record of the requested IČO,
  # byte for byte, and reports the request to the test process.
  defp serve_captured_records do
    stub(fn conn ->
      send(self(), {:ares_request, conn.method, conn.request_path})
      ico = conn.path_info |> List.last()
      send_json(conn, record_json(ico))
    end)
  end

  defp serve_record(record) when is_map(record) do
    stub(fn conn -> send_json(conn, Jason.encode!(record)) end)
  end

  defp capture_json_request(conn) do
    {:ok, body, conn} = Plug.Conn.read_body(conn)

    send(
      self(),
      {:ares_request, conn.method, conn.request_path, conn.query_string, Jason.decode!(body)}
    )

    conn
  end

  defp put_registration(record, key, value) do
    put_in(record, ["seznamRegistraci", key], value)
  end

  describe "search_by_name/1" do
    test "POSTs a JSON obchodniJmeno filter and maps the captured record of each hit" do
      stub(fn conn ->
        conn = capture_json_request(conn)
        # The envelope is the documented `EkonomickeSubjektySeznam`; the
        # subject inside it is the captured Škoda Auto record.
        envelope = %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [record(@skoda)]}
        send_json(conn, Jason.encode!(envelope))
      end)

      assert {:ok, [entity]} = AresClient.search_by_name("Škoda Auto")

      assert_received {:ares_request, "POST", @search_path, "", body}
      assert body["obchodniJmeno"] == "Škoda Auto"
      assert body["start"] == 0 and body["pocet"] == 100

      refute Map.has_key?(body, "nazev"),
             "the pre-fix GET parameter must not come back as a body field"

      assert entity.ico == @skoda
      assert entity.name == "Škoda Auto a.s."
      assert entity.legal_form == %{code: "121", name: "Akciová společnost"}
      assert entity.vat_payer == true
      assert entity.address.city == "Mladá Boleslav"
      assert entity.address.full_address == "tř. Václava Klementa, 869, Mladá Boleslav, 29301"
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

    test "a 200 body that is not a search result is an error, never {:ok, []}" do
      stub(fn conn -> Req.Test.json(conn, %{"vysledky" => [], "celkem" => 0}) end)

      assert {:error, {:unexpected_response, %{"vysledky" => []}}} =
               AresClient.search_by_name("Škoda Auto")
    end

    # GitLab #2122: the client asked for 100 subjects and never read
    # `pocetCelkem`, so the first page of a longer list read as all matches.
    test "a captured page shorter than its pocetCelkem is {:partial, page, total}" do
      stub(fn conn -> send_json(conn, raw_fixture("vyhledat_skoda_121_pocet2.json")) end)

      assert {:partial, [skoda_auto, skoda], 12} = AresClient.search_by_name("Škoda")
      assert skoda_auto.ico == @skoda
      assert skoda_auto.name == "Škoda Auto a.s."
      assert skoda.ico == "00213101"
      assert skoda.name == "ŠKODA a.s."
    end

    test "positive control: a captured page that holds every match is {:ok, subjects}" do
      stub(fn conn -> send_json(conn, raw_fixture("vyhledat_skoda_auto_121.json")) end)

      assert {:ok, [%{ico: @skoda, name: "Škoda Auto a.s."}]} =
               AresClient.search_by_name("Škoda Auto")
    end

    test "derived from the captured page: a list without pocetCelkem is an error" do
      body =
        "vyhledat_skoda_121_pocet2.json"
        |> raw_fixture()
        |> Jason.decode!()
        |> Map.delete("pocetCelkem")

      stub(fn conn -> Req.Test.json(conn, body) end)

      assert {:error, {:unexpected_response, %{"ekonomickeSubjekty" => [_, _]}}} =
               AresClient.search_by_name("Škoda")
    end

    test "an empty page under a positive pocetCelkem is an error, not 0 shown of N" do
      stub(fn conn ->
        Req.Test.json(conn, %{"pocetCelkem" => 12, "ekonomickeSubjekty" => []})
      end)

      assert {:error, {:unexpected_response, _body}} = AresClient.search_by_name("Škoda")
    end

    test "a search result whose subjects are not records is an error" do
      stub(fn conn ->
        Req.Test.json(conn, %{"pocetCelkem" => 1, "ekonomickeSubjekty" => ["00177041"]})
      end)

      assert {:error, {:unexpected_response, _body}} = AresClient.search_by_name("Škoda Auto")
    end
  end

  describe "search_by_person/1" do
    test "searches obchodniJmeno with a POST body, never the nonexistent jmeno query filter" do
      stub(fn conn ->
        conn = capture_json_request(conn)
        envelope = %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [record(@komercni_banka)]}
        send_json(conn, Jason.encode!(envelope))
      end)

      assert {:ok, [%{name: "Komerční banka, a.s.", ico: @komercni_banka}]} =
               AresClient.search_by_person("Komerční banka")

      assert_received {:ares_request, "POST", @search_path, "", body}
      assert body["obchodniJmeno"] == "Komerční banka"
      assert body["pocet"] == 50
      refute Map.has_key?(body, "jmeno")
    end

    test "a captured page shorter than pocetCelkem is {:partial, page, total} (GitLab #2122)" do
      stub(fn conn -> send_json(conn, raw_fixture("vyhledat_skoda_121_pocet2.json")) end)

      assert {:partial, [%{ico: @skoda}, %{ico: "00213101"}], 12} =
               AresClient.search_by_person("Škoda")
    end
  end

  describe "get_by_ico/1 on captured ARES v3 records" do
    test "GETs the detail resource of the IČO" do
      serve_captured_records()

      assert {:ok, %{ico: @skoda}} = AresClient.get_by_ico(@skoda)
      assert_received {:ares_request, "GET", @rest <> "/ekonomicke-subjekty/" <> @skoda}
    end

    test "legal_form is the pravniForma code string with its code-list name" do
      serve_captured_records()

      for ico <- [@skoda, @sberbank, @komercni_banka] do
        assert {:ok, entity} = AresClient.get_by_ico(ico)
        assert entity.legal_form == %{code: "121", name: "Akciová společnost"}, ico
      end
    end

    test "positive control: an active VAT payer (stavZdrojeDph AKTIVNI) reads vat_payer true" do
      serve_captured_records()

      assert {:ok, entity} = AresClient.get_by_ico(@skoda)
      assert entity.vat_payer == true
      assert entity.dic == "CZ00177041"
      assert entity.vat_group_dic == nil
    end

    test "a VAT group member without its own DIČ reads vat_payer true" do
      serve_captured_records()

      assert {:ok, entity} = AresClient.get_by_ico(@komercni_banka)
      assert entity.vat_payer == true
      assert entity.dic == nil
      assert entity.vat_group_dic == "CZ699001182"
    end

    test "derived from Škoda Auto: both VAT registers NEEXISTUJICI reads vat_payer false" do
      @skoda
      |> record()
      |> put_registration("stavZdrojeDph", "NEEXISTUJICI")
      |> put_registration("stavZdrojeSkDph", "NEEXISTUJICI")
      |> serve_record()

      assert {:ok, %{vat_payer: false}} = AresClient.get_by_ico(@skoda)
    end

    test "derived from Škoda Auto: no VAT state, or a state that answers neither, is nil" do
      without_registrations = Map.delete(record(@skoda), "seznamRegistraci")
      serve_record(without_registrations)
      assert {:ok, %{vat_payer: nil, insolvency_info: nil}} = AresClient.get_by_ico(@skoda)

      @skoda
      |> record()
      |> put_registration("stavZdrojeDph", "POZASTAVENY")
      |> serve_record()

      assert {:ok, %{vat_payer: nil}} = AresClient.get_by_ico(@skoda)
    end

    test "a subject in insolvency (stavZdrojeIr AKTIVNI) reads has_insolvency true" do
      serve_captured_records()

      assert {:ok, entity} = AresClient.get_by_ico(@sberbank)
      assert entity.name == "Sberbank CZ, a.s. v likvidaci"

      assert entity.insolvency_info == %{
               has_insolvency: true,
               register_status: "AKTIVNI",
               proceedings: nil
             }
    end

    test "a subject absent from ISIR (stavZdrojeIr NEEXISTUJICI) reads has_insolvency false" do
      serve_captured_records()

      assert {:ok, entity} = AresClient.get_by_ico(@skoda)

      assert entity.insolvency_info == %{
               has_insolvency: false,
               register_status: "NEEXISTUJICI",
               proceedings: nil
             }
    end

    test "derived from Sberbank CZ: a historical ISIR entry is not current but stays visible" do
      @sberbank
      |> record()
      |> put_registration("stavZdrojeIr", "HISTORICKY")
      |> serve_record()

      assert {:ok, %{insolvency_info: %{has_insolvency: false, register_status: "HISTORICKY"}}} =
               AresClient.get_by_ico(@sberbank)
    end

    test "dates, CZ-NACE codes and the VR file mark come from the record" do
      serve_captured_records()

      assert {:ok, entity} = AresClient.get_by_ico(@skoda)
      assert entity.registration_date == "1990-11-20"
      assert entity.termination_date == nil

      assert entity.court_registration == %{
               court_name: nil,
               file_mark: "B 332/MSPH",
               registration_date: nil
             }

      expected_codes = record(@skoda)["czNace"]
      assert Enum.map(entity.business_activities, & &1.code) == expected_codes
      assert Enum.all?(entity.business_activities, &(&1.name == nil and &1.main == nil))
    end

    test "derived from Škoda Auto: datumZaniku is the termination date" do
      @skoda
      |> record()
      |> Map.put("datumZaniku", "2026-09-30")
      |> serve_record()

      assert {:ok, %{termination_date: "2026-09-30"}} = AresClient.get_by_ico(@skoda)
    end

    test "fields the base record does not carry are nil, not empty lists" do
      serve_captured_records()

      assert {:ok, entity} = AresClient.get_by_ico(@skoda)

      for key <- [
            :status,
            :statutory_representatives,
            :authorized_persons,
            :share_capital,
            :business_premises
          ] do
        assert Map.fetch!(entity, key) == nil, "#{key} must be nil (unknown from ARES)"
      end
    end

    test "derived from Škoda Auto: a legal-form code without an embedded name keeps the code" do
      @skoda
      |> record()
      |> Map.put("pravniForma", "761")
      |> serve_record()

      assert {:ok, %{legal_form: %{code: "761", name: nil}}} = AresClient.get_by_ico(@skoda)
    end

    test "404 is :not_found" do
      stub(fn conn -> conn |> Plug.Conn.put_status(404) |> Req.Test.json(%{}) end)
      assert {:error, :not_found} = AresClient.get_by_ico("00000000")
    end
  end

  describe "get_by_ico/1 on corrupt responses" do
    test "an HTML page answered with 200 is an error" do
      stub(fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("text/html")
        |> Plug.Conn.send_resp(200, "<html><body>Služba je dočasně nedostupná</body></html>")
      end)

      assert {:error, {:unexpected_response, "<html>" <> _rest}} = AresClient.get_by_ico(@skoda)
    end

    test "truncated JSON is an error" do
      truncated = binary_part(record_json(@skoda), 0, 200)
      stub(fn conn -> send_json(conn, truncated) end)

      assert {:error, {:unexpected_error, %Jason.DecodeError{}}} = AresClient.get_by_ico(@skoda)
    end

    test "a JSON document that is not a subject record is an error" do
      stub(fn conn -> Req.Test.json(conn, %{"kod" => "CHYBA", "popis" => "neznámá chyba"}) end)

      assert {:error, {:unexpected_response, %{"kod" => "CHYBA"}}} =
               AresClient.get_by_ico(@skoda)
    end
  end

  describe "get_vat_info/1" do
    test "resolves a legal entity's DIČ through the base record of its IČO" do
      serve_captured_records()

      assert {:ok, info} = AresClient.get_vat_info("CZ00177041")
      assert_received {:ares_request, "GET", @rest <> "/ekonomicke-subjekty/" <> @skoda}

      assert info == %{
               ico: @skoda,
               dic: "CZ00177041",
               vat_group_dic: nil,
               vat_payer: true,
               vat_registration_date: nil,
               vat_cancellation_date: nil,
               unreliable_payer: nil
             }
    end

    # Komerční banka has no own DIČ registration; it pays VAT under the group DIČ only.
    test "the DIČ derived from a VAT group member's IČO is not a registration" do
      serve_captured_records()

      assert {:ok, %{vat_payer: false, dic: nil, vat_group_dic: "CZ699001182"}} =
               AresClient.get_vat_info("CZ45317054")
    end

    test "an IČO without its leading zeros names the same subject" do
      serve_captured_records()

      assert {:ok, %{ico: @skoda}} = AresClient.get_by_ico("177041")
      assert_received {:ares_request, "GET", @rest <> "/ekonomicke-subjekty/" <> @skoda}
    end

    test "a record that carries no DIČ at all answers vat_payer nil, not false" do
      @skoda |> record() |> Map.drop(["dic", "dicSkDph"]) |> serve_record()

      assert {:ok, %{vat_payer: nil}} = AresClient.get_vat_info("CZ00177041")
    end

    test "a record of another subject answered for the IČO is an error, not that company" do
      @skoda |> record() |> Map.put("ico", @komercni_banka) |> serve_record()

      assert {:error, {:unexpected_response, %{"ico" => "45317054"}}} =
               AresClient.get_by_ico(@skoda)
    end

    test "a DIČ ARES cannot look up is an error and sends no request" do
      serve_captured_records()

      assert {:error, {:unsupported_dic, "CZ699001182"}} = AresClient.get_vat_info("CZ699001182")
      refute_received {:ares_request, _method, _path}
    end

    test "a corrupt detail response is an error" do
      stub(fn conn -> Req.Test.json(conn, ["not", "a", "record"]) end)
      assert {:error, {:unexpected_response, _body}} = AresClient.get_vat_info("CZ00177041")
    end
  end

  describe "legal_form_names/0" do
    test "every embedded name is the current name of that code in the captured code list" do
      captured =
        "ciselnik_pravni_forma_res.json"
        |> raw_fixture()
        |> Jason.decode!()
        |> get_in(["ciselniky", Access.at(0), "polozkyCiselniku"])
        |> Enum.filter(&(&1["platnostDo"] == "9999-09-09"))
        |> Map.new(fn item -> {item["kod"], hd(item["nazev"])["nazev"]} end)

      for {code, name} <- AresClient.legal_form_names() do
        assert Map.fetch(captured, code) == {:ok, name}, "code #{code}"
      end
    end
  end
end
