defmodule PrismaticOsintSources.Adapters.Czech.CommercialRegisterNotFoundPageTest do
  @moduledoc """
  Regression tests for GitLab #2120: `CommercialRegister.parse_company_details/2` filled every
  field with a default (`"Unknown Company"`, status `"active"`) for any page, so the register's
  "Nenalezeno" page for an unknown `subjektId` read as a found, active company. CER vetting
  falls back to `get_details/2` when ARES has no record, and counted the Commercial Register
  as read.

  The pages are the or.justice.cz captures of 2026-10-08 kept for the core register client
  (`apps/prismatic/test/fixtures/or_justice`, see its README); company data in them is real.
  """
  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

  @fixtures Path.expand("../../../../../prismatic/test/fixtures/or_justice", __DIR__)

  defp fixture(name), do: File.read!(Path.join(@fixtures, name))

  describe "parse_company_details/2" do
    test "the register's \"Nenalezeno\" page is :company_not_found, not a found company" do
      html = fixture("extract_invalid_subjekt_id.html")

      assert CommercialRegister.parse_company_details(html, "999999999") ==
               {:error, :company_not_found}
    end

    test "a page that is neither an extract nor the Nenalezeno page is unread, not absent" do
      for html <- [
            "<html><body></body></html>",
            "<html><body><h1>Údržba systému</h1><p>Zkuste to později.</p></body></html>"
          ] do
        assert CommercialRegister.parse_company_details(html, "1") == {:error, :unrecognized_page}
      end
    end

    test "positive control: a captured extract is the company's, named as the page states" do
      html = fixture("extract_platny_1239464.html")

      assert {:ok, details} = CommercialRegister.parse_company_details(html, "1239464")
      assert details.company_name == "Nový Opatov s.r.o."
      assert details.company_id == "1239464"
    end

    test "positive control: the legacy detail markup is still read" do
      html = ~s(<html><body><h1 class="name">ACME s.r.o.</h1></body></html>)

      assert {:ok, %{company_name: "ACME s.r.o."}} =
               CommercialRegister.parse_company_details(html, "42")
    end
  end

  # #2120: status defaulted to "active" and legal_form to "unknown" on every page, because no
  # selector matched the live extract layout. Vetting read the default status as an active
  # registration, and UboIntelligence never consulted Hlídač státu for an "unknown" form.
  describe "parse_company_details/2: status and legal form" do
    test "the live extract states its legal form and an active registration" do
      html = fixture("extract_platny_1239464.html")

      assert {:ok, details} = CommercialRegister.parse_company_details(html, "1239464")
      assert details.legal_form == "Společnost s ručením omezeným"
      assert details.status == "AKTIVNI"
    end

    test "a joint-stock company's extract states its legal form" do
      html = fixture("extract_platny_515574.html")

      assert {:ok, details} = CommercialRegister.parse_company_details(html, "515574")
      assert details.legal_form == "Akciová společnost"
    end

    test "a struck-off row is read as struck off, never active" do
      html =
        extract_with_rows([
          {"Datum vzniku a zápisu:", "1. ledna 2001"},
          {"Datum výmazu:", "2. února 2020"},
          {"Právní forma:", "Akciová společnost"}
        ])

      assert {:ok, %{status: "VYMAZAN", legal_form: "Akciová společnost"}} =
               CommercialRegister.parse_company_details(html, "7")
    end

    test "a struck-off row with an empty value is still struck off, never active" do
      html =
        extract_with_rows([{"Datum vzniku a zápisu:", "1. ledna 2001"}, {"Datum výmazu:", ""}])

      assert {:ok, %{status: "VYMAZAN"}} = CommercialRegister.parse_company_details(html, "10")
    end

    test "a liquidation row is read as in liquidation, never active" do
      html =
        extract_with_rows([
          {"Datum vzniku a zápisu:", "1. ledna 2001"},
          {"Likvidace:", "Vstup do likvidace: 3. března 2023"}
        ])

      assert {:ok, %{status: "V LIKVIDACI"}} = CommercialRegister.parse_company_details(html, "8")
    end

    test "a struck-off row wins over a liquidation row" do
      html =
        extract_with_rows([
          {"Datum vzniku a zápisu:", "1. ledna 2001"},
          {"Likvidace:", "Vstup do likvidace: 3. března 2023"},
          {"Datum výmazu:", "2. února 2024"}
        ])

      assert {:ok, %{status: "VYMAZAN"}} = CommercialRegister.parse_company_details(html, "9")
    end

    test "a page that states neither has no status and no legal form, never a default" do
      html = ~s(<html><body><h1 class="name">ACME s.r.o.</h1></body></html>)

      assert {:ok, details} = CommercialRegister.parse_company_details(html, "42")
      assert details.status == nil
      assert details.legal_form == nil
    end
  end

  # #2142: a field the page does not state was filled with "Unknown Court", "Unknown Address",
  # "Unknown Company" or "Not specified", which every consumer read as a stated value.
  describe "parse_company_details/2: no placeholder for a value the page does not state" do
    test "a page that states only the name has no court, office or activities" do
      html = ~s(<html><body><h1 class="name">ACME s.r.o.</h1></body></html>)

      assert {:ok, details} = CommercialRegister.parse_company_details(html, "42")
      assert details.registration_court == nil
      assert details.registered_office == nil
      assert details.business_activities == nil
    end

    test "an extract whose name is not parsed has no placeholder name" do
      html =
        extract_with_rows([{"Datum vzniku a zápisu:", "1. ledna 2001"}])
        |> String.replace(~s(<h2><span>Zkouška a.s.</span></h2>), "")

      assert {:ok, details} = CommercialRegister.parse_company_details(html, "11")
      assert details.company_name == nil
      refute inspect(details) =~ "Unknown"
      refute inspect(details) =~ "Not specified"
    end

    test "positive control: the live extract states its registered office in the Sídlo row" do
      for {file, id} <- [
            {"extract_platny_1239464.html", "1239464"},
            {"extract_platny_515574.html", "515574"}
          ] do
        assert {:ok, details} = CommercialRegister.parse_company_details(fixture(file), id)
        assert details.registered_office == "Havlíčkova 1030/1, Nové Město, 110 00 Praha 1"
        # The live extract states the court only inside the file mark; it is not parsed.
        assert details.registration_court == nil
        assert details.business_activities == nil
      end
    end

    test "positive control: the name and office rows are read when no heading names it" do
      html =
        extract_with_rows([
          {"Obchodní firma:", "Řádek s.r.o."},
          {"Sídlo:", "Na Příkopě 1, 110 00 Praha 1"}
        ])
        |> String.replace(~s(<h2><span>Zkouška a.s.</span></h2>), "")

      assert {:ok, details} = CommercialRegister.parse_company_details(html, "12")
      assert details.company_name == "Řádek s.r.o."
      assert details.registered_office == "Na Příkopě 1, 110 00 Praha 1"
    end

    test "positive control: the legacy markup still states court, office and activities" do
      html =
        ~s(<html><body><h1 class="name">ACME s.r.o.</h1>) <>
          ~s(<table><tr><td class="court">Krajský soud v Brně</td>) <>
          ~s(<td class="address">Brno, Masarykova 1</td></tr></table>) <>
          ~s(<div class="activities">Výroba softwaru</div></body></html>)

      assert {:ok, details} = CommercialRegister.parse_company_details(html, "43")
      assert details.registration_court == "Krajský soud v Brně"
      assert details.registered_office == "Brno, Masarykova 1"
      assert details.business_activities == "Výroba softwaru"
    end
  end

  # #2120: the bug showed through get_details/2, which cached the default-filled record.
  describe "get_details/2 (offline, through a Req adapter)" do
    setup do
      CommercialRegister.init()
      :ok
    end

    defp page(html),
      do: [
        adapter: fn request -> {request, Req.Response.new(status: 200, body: html)} end,
        retry: false
      ]

    test "the Nenalezeno page is :company_not_found and is not cached" do
      id = "9999#{System.unique_integer([:positive])}"
      html = fixture("extract_invalid_subjekt_id.html")

      assert CommercialRegister.get_details(id, req_options: page(html)) ==
               {:error, :company_not_found}

      assert :ets.lookup(:or_cache, "detail:#{id}") == []
    end

    test "a maintenance page is an unread register, not cached" do
      id = "5555#{System.unique_integer([:positive])}"

      assert CommercialRegister.get_details(id,
               req_options: page("<html><body>Údržba</body></html>")
             ) ==
               {:error, :unrecognized_page}

      assert :ets.lookup(:or_cache, "detail:#{id}") == []
    end

    test "positive control: an extract is answered and cached" do
      id = "1239#{System.unique_integer([:positive])}"
      html = fixture("extract_platny_1239464.html")

      assert {:ok, %{company_name: "Nový Opatov s.r.o.", status: "AKTIVNI"}} =
               CommercialRegister.get_details(id, req_options: page(html))

      assert [{_key, %{company_name: "Nový Opatov s.r.o."}, _ts}] =
               :ets.lookup(:or_cache, "detail:#{id}")

      :ets.delete(:or_cache, "detail:#{id}")
    end
  end

  defp extract_with_rows(rows) do
    cells =
      Enum.map_join(rows, fn {label, value} ->
        ~s(<div class="aunp-content"><div class="div-table"><div class="div-row">) <>
          ~s(<div class="div-cell w45mm"><div class="vr-hlavicka">#{label}</div></div>) <>
          ~s(<div class="div-cell"><div>#{value}</div></div></div></div></div>)
      end)

    ~s(<html><body><div class="vypis-h"><h2><span>Zkouška a.s.</span></h2></div>) <>
      ~s(<div class="section-c vypis-c">#{cells}</div></body></html>)
  end
end
