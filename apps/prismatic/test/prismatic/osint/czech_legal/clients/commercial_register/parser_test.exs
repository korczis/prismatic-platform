defmodule Prismatic.OSINT.CzechLegal.Clients.CommercialRegister.ParserTest do
  @moduledoc """
  Parser tests against captured live pages of `or.justice.cz`
  (`test/fixtures/or_justice/`, see its README.md: page chrome removed,
  natural persons replaced by synthetic ones, company data real).

  Replaces `clients/commercial_register_html_parsing_test.exs`, which asserted
  against invented markup (`table.company-results`, `tr.company-row`,
  `.company-name`, `.zakladni-kapital`) through private functions it could not
  call: its helper turned the resulting `UndefinedFunctionError` into
  `{:ok, []}`, so 25 of its tests failed and the rest proved nothing. The
  selectors it described exist nowhere on the live site, which is why every
  search parsed zero companies (GitLab #2093).

  Regression focus: a page the register did not answer with a result list is
  an error, never `{:ok, []}`.
  """
  use ExUnit.Case, async: true

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister.Parser

  describe "parse_search_results/1 on real result pages" do
    test "IČO 25725882 yields REDACTED a.s. with the register's subjektId" do
      assert {:ok, [hit]} = Parser.parse_search_results(Fixtures.html("search_ico_25725882.html"))

      assert hit == %{
               subjekt_id: "515574",
               company_name: "REDACTED a.s.",
               ico: "25725882",
               file_reference: "B 29579 vedená u Městského soudu v Praze",
               file_number: "B 29579",
               registration_court: "Městský soud v Praze",
               registration_date: ~D[1999-01-07],
               registered_office: "Havlíčkova 1030/1, Nové Město, 110 00 Praha 1",
               subject_state: nil,
               struck_off: false,
               has_current_extract: true
             }
    end

    test "IČO 27927822 yields REDACTED HOLDING, SE (comma kept in the name)" do
      assert {:ok, [hit]} = Parser.parse_search_results(Fixtures.html("search_ico_27927822.html"))

      assert %{
               subjekt_id: "329650",
               company_name: "REDACTED HOLDING, SE",
               ico: "27927822",
               file_number: "H 7",
               registration_date: ~D[2007-07-16]
             } = hit
    end

    test "IČO 21612455 yields the s.r.o. Nový Opatov" do
      assert {:ok, [hit]} = Parser.parse_search_results(Fixtures.html("search_ico_21612455.html"))

      assert %{
               subjekt_id: "1239464",
               company_name: "Nový Opatov s.r.o.",
               ico: "21612455",
               file_number: "C 403900",
               registration_date: ~D[2024-05-15]
             } = hit
    end

    test "a name search returns the same hit shape" do
      assert {:ok, [hit]} =
               Parser.parse_search_results(Fixtures.html("search_name_REDACTED_holding.html"))

      assert hit.subjekt_id == "329650"
      assert hit.company_name == "REDACTED HOLDING, SE"
    end

    test "a struck-off subject keeps its state and has no current extract" do
      assert {:ok, [hit]} =
               Parser.parse_search_results(Fixtures.html("search_ico_28194306_struck_off.html"))

      assert hit.company_name == "FH INVEST SE"
      assert hit.subject_state == "Vymazáno"
      assert hit.struck_off
      refute hit.has_current_extract
      assert hit.subjekt_id == "692192"
    end

    test "no hit carries an invented identifier" do
      for fixture <- ["search_name_REDACTED_holding.html", "search_ico_25725882.html"] do
        assert {:ok, hits} = Parser.parse_search_results(Fixtures.html(fixture))

        for hit <- hits do
          assert hit.subjekt_id =~ ~r/^\d+$/
          refute hit.subjekt_id =~ "UNKNOWN"
          assert Fixtures.html(fixture) =~ "subjektId=#{hit.subjekt_id}&"
        end
      end
    end
  end

  describe "parse_search_page/1 result count" do
    test "an exact count is carried and the list is complete" do
      assert {:ok, %{stated_count: 1, truncated: false, hits: [_]}} =
               Parser.parse_search_page(Fixtures.html("search_ico_25725882.html"))
    end

    test "a list the register cut off (\"prvních 50\") is flagged as truncated" do
      # Fifty rows rebuilt from the five stored ones; see Fixtures.first_50_page/0.
      assert {:ok, page} = Parser.parse_search_page(Fixtures.first_50_page())

      assert page.truncated
      assert page.stated_count == nil
      assert length(page.hits) == 50
      # The register's "from the beginning" match ignores case and spaces
      # ("Fine Promo s.r.o." is a hit for "REDACTED").
      assert Enum.all?(page.hits, fn hit ->
               hit.company_name |> String.replace(" ", "") |> String.upcase() =~ ~r/^REDACTED/
             end)

      assert page.hits |> Enum.map(& &1.subjekt_id) |> Enum.uniq() |> length() == 50
    end
  end

  describe "the stored \"prvních 50\" fixture (heading plus its first five rows)" do
    test "carries the register's cut-off heading and five captured rows" do
      html = Fixtures.html("search_name_REDACTED_first_50.html")

      assert html =~ "Počet nalezených subjektů: <span>prvních 50</span>"
      assert length(String.split(html, ~s(<li class="result ))) - 1 == 5

      for name <- ["REDACTED Zlíchov a.s.", "FinePro, s.r.o.", "Fine Promo s.r.o."] do
        assert html =~ name
      end
    end

    test "on its own it states 50 and holds 5, which the parser refuses" do
      assert {:error, {:unexpected_page, {:result_count_mismatch, stated: 50, parsed: 5}}} =
               Parser.parse_search_page(Fixtures.html("search_name_REDACTED_first_50.html"))
    end

    test "the rebuilt fifty-row page starts with the five captured rows, unchanged" do
      assert {:ok, %{hits: hits}} = Parser.parse_search_page(Fixtures.first_50_page())

      assert hits |> Enum.take(5) |> Enum.map(& &1.company_name) == [
               "REDACTED Zlíchov a.s.",
               "REDACTED Hloubětín k.s.",
               "FinePro, s.r.o.",
               "FINEPA revolution s.r.o.",
               "Fine Promo s.r.o."
             ]

      assert %{subjekt_id: "228366", ico: "26770067", file_number: "B 12281"} = hd(hits)
      assert Fixtures.html("search_name_REDACTED_first_50.html") =~ "subjektId=228366&"
    end
  end

  describe "confirmed empty versus unreadable (regression for #2093)" do
    test "the register's own zero-hit page is {:ok, []}" do
      html = Fixtures.html("search_ico_00000019_zero_hits.html")

      assert html =~ "Počet nalezených subjektů"
      assert {:ok, []} = Parser.parse_search_results(html)
      assert {:ok, %{stated_count: 0, truncated: false}} = Parser.parse_search_page(html)
    end

    test "the bare form the site returns for a refused query is an error, not empty" do
      html = Fixtures.html("search_name_a_no_result_container.html")

      refute html =~ ~s(id="SearchResults")

      assert {:error, {:unexpected_page, :no_result_container}} =
               Parser.parse_search_results(html)
    end

    test "an unrelated or empty document is an error, not empty" do
      for html <- ["", "<html></html>", "<html><body><div>No results found</div></body></html>"] do
        assert {:error, {:unexpected_page, :no_result_container}} =
                 Parser.parse_search_results(html)
      end
    end

    test "the invented markup the old parser expected is an error, not a result" do
      html = """
      <table class="company-results"><tbody>
        <tr class="company-row"><td>ACME s.r.o.</td><td>12345678</td><td>s.r.o.</td></tr>
      </tbody></table>
      """

      assert {:error, {:unexpected_page, :no_result_container}} =
               Parser.parse_search_results(html)
    end

    test "a result container without a count is an error" do
      html = ~s(<div id="SearchResults"><div class="search-results"><ol></ol></div></div>)

      assert {:error, {:unexpected_page, :no_result_count}} = Parser.parse_search_results(html)
    end

    test "a stated count that disagrees with the rows found is an error" do
      html =
        "search_ico_25725882.html"
        |> Fixtures.html()
        |> String.replace(
          "Počet nalezených subjektů: <span>1</span>",
          "Počet nalezených subjektů: <span>3</span>"
        )

      assert {:error, {:unexpected_page, {:result_count_mismatch, stated: 3, parsed: 1}}} =
               Parser.parse_search_results(html)
    end

    test "a row without a subjektId link is an error, not a row with a made-up id" do
      html =
        "search_ico_25725882.html"
        |> Fixtures.html()
        |> String.replace("subjektId=515574", "subjekt=515574")

      assert {:error, {:unexpected_page, {:unreadable_result, 1, :no_subjekt_id}}} =
               Parser.parse_search_results(html)
    end
  end

  describe "parse_extract/1 on real current extracts" do
    test "REDACTED a.s. (a.s. with a sole shareholder)" do
      assert {:ok, extract} = Parser.parse_extract(Fixtures.html("extract_platny_515574.html"))

      assert extract.company_name == "REDACTED a.s."
      assert extract.ico == "25725882"
      assert extract.legal_form == "Akciová společnost"
      assert extract.registration_date == ~D[1999-01-07]
      assert extract.file_number == "B 29579"
      assert extract.registration_court == "Městský soud v Praze"
      assert extract.registered_office == "Havlíčkova 1030/1, Nové Město, 110 00 Praha 1"

      assert extract.business_activities == [
               "Pronájem nemovitostí, bytů a nebytových prostor.",
               "Zprostředkování obchodu a služeb",
               "Velkoobchod a maloobchod",
               "Správa vlastního majetku"
             ]

      assert Decimal.equal?(extract.share_capital, Decimal.new("350000000"))
      assert extract.share_capital_currency == "CZK"
      assert extract.share_capital_text == "350 000 000,- Kč Splaceno: 100%"

      assert %{name: "Statutární orgán - Správní rada", member_count: 1, members: [member]} =
               extract.statutory_body

      assert member.name == "Ing. KAREL SMYŠLENÝ"
      assert member.role == "Člen správní rady"
      assert member.birth_date == ~D[1971-03-14]
      assert member.since == ~D[2025-03-12]

      assert extract.statutory_body.acting ==
               "Člen správní rady zastupuje společnost ve všech záležitostech samostatně."

      assert extract.supervisory_board == nil

      assert [%{role: "Jediný akcionář", name: "RPP Holding a. s.", ico: "07375603"} = holder] =
               extract.shareholders

      assert holder.share_percent == nil
    end

    test "REDACTED HOLDING, SE (board, supervisory board, capital with a fraction)" do
      assert {:ok, extract} = Parser.parse_extract(Fixtures.html("extract_platny_329650.html"))

      assert extract.company_name == "REDACTED HOLDING, SE"
      assert extract.ico == "27927822"
      assert extract.legal_form == "Evropská společnost"
      assert extract.file_number == "H 7"
      assert Decimal.equal?(extract.share_capital, Decimal.new("3332977562.28"))
      assert extract.share_capital_currency == "CZK"

      assert extract.statutory_body.name == "Statutární orgán - představenstvo"
      assert extract.statutory_body.member_count == 6
      assert length(extract.statutory_body.members) == 6

      assert %{name: "Ing. PETR VZOROVÝ", role: "předseda představenstva", since: ~D[2024-01-01]} =
               hd(extract.statutory_body.members)

      # No "Den vzniku funkce" on a plain member: the membership date is used.
      assert %{name: "Ing. MARTIN ZKUŠEBNÍ", since: ~D[2022-11-04]} =
               Enum.at(extract.statutory_body.members, 3)

      assert %{
               name: "Dozorčí rada",
               member_count: 1,
               members: [%{name: "Mgr. EVA SMYŠLENÁ"}]
             } =
               extract.supervisory_board

      # The extract lists shares, not shareholders.
      assert extract.shareholders == []
    end

    test "Nový Opatov s.r.o. (two shareholders with stated shares)" do
      assert {:ok, extract} = Parser.parse_extract(Fixtures.html("extract_platny_1239464.html"))

      assert extract.company_name == "Nový Opatov s.r.o."
      assert extract.legal_form == "Společnost s ručením omezeným"
      assert Decimal.equal?(extract.share_capital, Decimal.new("20000"))
      assert extract.statutory_body.name == "Statutární orgán"
      assert Enum.map(extract.statutory_body.members, & &1.role) == ["jednatel", "jednatel"]

      assert [first, second] = extract.shareholders
      assert %{role: "Společník", name: "REDACTED HOLDING, SE", ico: "27927822"} = first
      assert %{role: "Společník", name: "Starochodovská a.s.", ico: "24685852"} = second
      assert Decimal.equal?(first.share_percent, Decimal.new("50"))
      assert first.share_text == "Vklad: 10 000,- Kč Splaceno: 100% Obchodní podíl: 50%"
    end

    test "the labelled tree is returned verbatim under :sections" do
      assert {:ok, extract} = Parser.parse_extract(Fixtures.html("extract_platny_515574.html"))

      assert Enum.map(extract.sections, & &1.label) == [
               "Datum vzniku a zápisu",
               "Spisová značka",
               "Obchodní firma",
               "Sídlo",
               "Identifikační číslo",
               "Právní forma",
               "Předmět podnikání",
               "Statutární orgán - Správní rada",
               "Jediný akcionář",
               "Akcie",
               "Základní kapitál",
               "Ostatní skutečnosti"
             ]
    end
  end

  describe "parse_extract/1 never invents a value" do
    test "a field the extract does not carry is nil or an empty list" do
      html =
        "extract_platny_515574.html"
        |> Fixtures.html()
        |> String.replace("Základní kapitál: ", "Jiný údaj: ")
        |> String.replace("Právní forma: ", "Jiná forma: ")
        |> String.replace("Statutární orgán - Správní rada: ", "Jiný orgán: ")
        |> String.replace("Jediný akcionář: ", "Jiná osoba: ")

      assert {:ok, extract} = Parser.parse_extract(html)

      assert extract.share_capital == nil
      assert extract.share_capital_currency == nil
      assert extract.share_capital_text == nil
      assert extract.legal_form == nil
      assert extract.statutory_body == nil
      assert extract.shareholders == []
      # What is there is still read.
      assert extract.company_name == "REDACTED a.s."

      refute inspect(extract) =~ "Unknown"
      refute inspect(extract) =~ "Not specified"
    end

    test "the register's \"Nenalezeno\" page is an error" do
      assert {:error, {:unexpected_page, :invalid_subjekt_id}} =
               Parser.parse_extract(Fixtures.html("extract_invalid_subjekt_id.html"))
    end

    test "a search page or an empty document is not an extract" do
      assert {:error, {:unexpected_page, :no_extract_container}} =
               Parser.parse_extract(Fixtures.html("search_ico_25725882.html"))

      assert {:error, {:unexpected_page, :no_extract_container}} =
               Parser.parse_extract("<html><body></body></html>")
    end

    test "the invented detail markup the old parser expected yields no company" do
      html = """
      <html><body><h1 class="name">ACME s.r.o.</h1><div class="ico">12345678</div>
      <div class="zakladni-kapital">200 000 Kč</div></body></html>
      """

      assert {:error, {:unexpected_page, :no_extract_container}} = Parser.parse_extract(html)
    end
  end
end
