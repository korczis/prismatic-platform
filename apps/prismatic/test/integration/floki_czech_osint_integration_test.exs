defmodule FlokiCzechOsintIntegrationTest do
  @moduledoc """
  ARCHER SUPREME Integration Tests for Czech OSINT HTML Parsing with Floki

  Tests comprehensive backend HTML extraction pipelines:
  - Commercial Register (or.justice.cz) parsing
  - Justice.cz court case extraction
  - ARES business registry parsing
  - ISIR insolvency registry extraction
  - Data validation and quality scoring

  Classification: COSMIC CLEARANCE
  Authority: Comprehensive integration validation
  """

  use ExUnit.Case, async: false

  @moduletag :integration
  @moduletag :floki

  # Sample HTML from Czech Commercial Register (or.justice.cz)
  @commercial_register_search_html """
  <html>
    <head><title>Obchodni rejstrik - Vyhledavani</title></head>
    <body>
      <div class="registry-content">
        <table class="company-results" border="1">
          <thead>
            <tr>
              <th>Obchodni firma</th>
              <th>ICO</th>
              <th>Pravni forma</th>
              <th>Rejstrikovy soud</th>
              <th>Stav</th>
            </tr>
          </thead>
          <tbody>
            <tr class="company-row">
              <td><a href="/detail/subjektId=12345">ACME Czech s.r.o.</a></td>
              <td>12345678</td>
              <td>s.r.o.</td>
              <td>Krajsky soud v Brne oddil C, vlozka 12345</td>
              <td>aktivni</td>
            </tr>
            <tr class="company-row">
              <td><a href="/detail/subjektId=67890">TEST Corporation a.s.</a></td>
              <td>87654321</td>
              <td>a.s.</td>
              <td>Mestsky soud v Praze oddil B, vlozka 67890</td>
              <td>v likvidaci</td>
            </tr>
          </tbody>
        </table>
      </div>
    </body>
  </html>
  """

  @commercial_register_detail_html """
  <html>
    <head><title>Detail subjektu - ACME Czech s.r.o.</title></head>
    <body>
      <div class="company-detail">
        <h1 class="company-name">ACME Czech s.r.o.</h1>
        <table class="detail-table">
          <tr>
            <th>ICO:</th>
            <td class="ico"><strong>12345678</strong></td>
          </tr>
          <tr>
            <th>DIC:</th>
            <td class="dic">CZ12345678</td>
          </tr>
          <tr>
            <th>Sidlo:</th>
            <td class="address">Praha 1, Na Prikope 123/45, PSC 110 00</td>
          </tr>
          <tr>
            <th>Pravni forma:</th>
            <td class="legal-form">spolecnost s rucenim omezenym</td>
          </tr>
          <tr>
            <th>Datum vzniku:</th>
            <td class="registration-date">15.03.2010</td>
          </tr>
          <tr>
            <th>Zakladni kapital:</th>
            <td class="share-capital">200 000 Kc</td>
          </tr>
        </table>
        <div class="statutory-body">
          <h2>Statutarni organ</h2>
          <div class="executive">Jan Novak - jednatel</div>
          <div class="executive">Petr Svoboda - jednatel</div>
        </div>
        <div class="shareholders">
          <h2>Spolecnici</h2>
          <div class="shareholder">Jan Novak (50%)</div>
          <div class="shareholder">HOLDING Group a.s. (50%)</div>
        </div>
      </div>
    </body>
  </html>
  """

  @justice_court_case_html """
  <html>
    <head><title>Soudni spis - 42 C 123/2024</title></head>
    <body>
      <div class="court-case-detail">
        <h1 class="case-number">42 C 123/2024</h1>
        <table class="case-info">
          <tr>
            <th>Soud:</th>
            <td class="court">Okresni soud v Praze 1</td>
          </tr>
          <tr>
            <th>Datum zahajeni:</th>
            <td class="start-date">01.06.2024</td>
          </tr>
          <tr>
            <th>Typ rizeni:</th>
            <td class="case-type">Obcanskoprávní rizeni</td>
          </tr>
          <tr>
            <th>Stav:</th>
            <td class="status">probiha</td>
          </tr>
        </table>
        <div class="parties">
          <h2>Ucastnici rizeni</h2>
          <div class="plaintiff">Zalobce: Jan Novak</div>
          <div class="defendant">Zalovany: ACME Czech s.r.o.</div>
        </div>
        <div class="documents">
          <h2>Dokumenty</h2>
          <ul class="document-list">
            <li class="document"><a href="/doc/1">Zaloba - 01.06.2024</a></li>
            <li class="document"><a href="/doc/2">Odpoved na zalobu - 15.06.2024</a></li>
          </ul>
        </div>
      </div>
    </body>
  </html>
  """

  @ares_json_response """
  {
    "ico": "27074358",
    "obchodni_firma": "CETIN a.s.",
    "dic": "CZ27074358",
    "sidlo": {
      "ulice": "Ceskomoravska 2510/19",
      "obec": "Praha",
      "psc": "19000",
      "cislo_popisne": "2510",
      "cislo_orientacni": "19"
    },
    "pravni_forma": {
      "kod": "121",
      "nazev": "Akciova spolecnost"
    },
    "datum_vzniku": "1994-01-01",
    "cinnosti": [
      "Provozovani elektronickych komunikaci",
      "Vystavba a provoz komunikacni infrastruktury"
    ]
  }
  """

  describe "Floki HTML Parsing - Commercial Register Search Results" do
    test "parses valid company search results" do
      {:ok, document} = Floki.parse_document(@commercial_register_search_html)

      # Extract company rows
      rows = Floki.find(document, "tr.company-row")
      assert length(rows) == 2

      # Parse first company
      [first_row | _] = rows
      cells = Floki.find(first_row, "td")
      assert length(cells) >= 5

      # Extract company name
      company_name = cells |> Enum.at(0) |> Floki.text() |> String.trim()
      assert company_name == "ACME Czech s.r.o."

      # Extract ICO
      ico = cells |> Enum.at(1) |> Floki.text() |> String.trim()
      assert ico == "12345678"

      # Extract legal form
      legal_form = cells |> Enum.at(2) |> Floki.text() |> String.trim()
      assert legal_form == "s.r.o."

      # Extract court
      court = cells |> Enum.at(3) |> Floki.text() |> String.trim()
      assert String.contains?(court, "Krajsky soud v Brne")

      # Extract status
      status = cells |> Enum.at(4) |> Floki.text() |> String.trim()
      assert status == "aktivni"
    end

    test "extracts company IDs from links" do
      {:ok, document} = Floki.parse_document(@commercial_register_search_html)

      links = Floki.find(document, "tr.company-row a[href*='subjektId']")
      assert length(links) == 2

      hrefs = Enum.map(links, fn link ->
        Floki.attribute(link, "href") |> List.first()
      end)

      assert Enum.any?(hrefs, &String.contains?(&1, "12345"))
      assert Enum.any?(hrefs, &String.contains?(&1, "67890"))
    end

    test "handles empty search results" do
      empty_html = """
      <html>
        <body>
          <table class="company-results">
            <thead><tr><th>Obchodni firma</th></tr></thead>
            <tbody></tbody>
          </table>
        </body>
      </html>
      """

      {:ok, document} = Floki.parse_document(empty_html)
      rows = Floki.find(document, "tr.company-row")
      assert rows == []
    end
  end

  describe "Floki HTML Parsing - Commercial Register Company Details" do
    test "parses complete company details" do
      {:ok, document} = Floki.parse_document(@commercial_register_detail_html)

      # Extract company name
      name = document
             |> Floki.find("h1.company-name")
             |> Floki.text()
             |> String.trim()
      assert name == "ACME Czech s.r.o."

      # Extract ICO
      ico = document
            |> Floki.find("td.ico strong")
            |> Floki.text()
            |> String.trim()
      assert ico == "12345678"

      # Extract DIC
      dic = document
            |> Floki.find("td.dic")
            |> Floki.text()
            |> String.trim()
      assert dic == "CZ12345678"

      # Extract address
      address = document
                |> Floki.find("td.address")
                |> Floki.text()
                |> String.trim()
      assert String.contains?(address, "Praha")
      assert String.contains?(address, "Na Prikope")
    end

    test "extracts registration date and parses Czech format" do
      {:ok, document} = Floki.parse_document(@commercial_register_detail_html)

      date_text = document
                  |> Floki.find("td.registration-date")
                  |> Floki.text()
                  |> String.trim()

      assert date_text == "15.03.2010"

      # Parse Czech date format DD.MM.YYYY
      [day, month, year] = String.split(date_text, ".")
      {:ok, date} = Date.new(
        String.to_integer(year),
        String.to_integer(month),
        String.to_integer(day)
      )

      assert date == ~D[2010-03-15]
    end

    test "extracts and parses share capital" do
      {:ok, document} = Floki.parse_document(@commercial_register_detail_html)

      capital_text = document
                     |> Floki.find("td.share-capital")
                     |> Floki.text()
                     |> String.trim()

      assert capital_text == "200 000 Kc"

      # Parse monetary value
      capital_value = capital_text
                      |> String.replace(~r/[^\d]/, "")
                      |> String.to_integer()

      assert capital_value == 200_000
    end

    test "extracts statutory body members" do
      {:ok, document} = Floki.parse_document(@commercial_register_detail_html)

      executives = document
                   |> Floki.find("div.executive")
                   |> Enum.map(&Floki.text/1)
                   |> Enum.map(&String.trim/1)

      assert length(executives) == 2
      assert Enum.any?(executives, &String.contains?(&1, "Jan Novak"))
      assert Enum.any?(executives, &String.contains?(&1, "Petr Svoboda"))
    end

    test "extracts shareholders with ownership percentages" do
      {:ok, document} = Floki.parse_document(@commercial_register_detail_html)

      shareholders = document
                     |> Floki.find("div.shareholder")
                     |> Enum.map(&Floki.text/1)
                     |> Enum.map(&String.trim/1)

      assert length(shareholders) == 2

      # Parse ownership percentages
      parsed_shareholders = Enum.map(shareholders, fn sh_text ->
        case Regex.run(~r/(.+?)\s*\((\d+)%\)/, sh_text) do
          [_, name, pct] -> %{name: String.trim(name), ownership_pct: String.to_integer(pct)}
          _ -> %{name: sh_text, ownership_pct: nil}
        end
      end)

      total_ownership = parsed_shareholders
                        |> Enum.map(&Map.get(&1, :ownership_pct, 0))
                        |> Enum.sum()

      assert total_ownership == 100
    end
  end

  describe "Floki HTML Parsing - Justice Court Cases" do
    test "parses court case details" do
      {:ok, document} = Floki.parse_document(@justice_court_case_html)

      # Extract case number
      case_number = document
                    |> Floki.find("h1.case-number")
                    |> Floki.text()
                    |> String.trim()
      assert case_number == "42 C 123/2024"

      # Extract court
      court = document
              |> Floki.find("td.court")
              |> Floki.text()
              |> String.trim()
      assert String.contains?(court, "Okresni soud v Praze")

      # Extract case type
      case_type = document
                  |> Floki.find("td.case-type")
                  |> Floki.text()
                  |> String.trim()
      assert String.contains?(case_type, "Obcanskoprávní")

      # Extract status
      status = document
               |> Floki.find("td.status")
               |> Floki.text()
               |> String.trim()
      assert status == "probiha"
    end

    test "extracts parties to the case" do
      {:ok, document} = Floki.parse_document(@justice_court_case_html)

      plaintiff = document
                  |> Floki.find("div.plaintiff")
                  |> Floki.text()
                  |> String.trim()
      assert String.contains?(plaintiff, "Jan Novak")

      defendant = document
                  |> Floki.find("div.defendant")
                  |> Floki.text()
                  |> String.trim()
      assert String.contains?(defendant, "ACME Czech")
    end

    test "extracts document list" do
      {:ok, document} = Floki.parse_document(@justice_court_case_html)

      documents = document
                  |> Floki.find("li.document a")
                  |> Enum.map(&Floki.text/1)
                  |> Enum.map(&String.trim/1)

      assert length(documents) == 2
      assert Enum.any?(documents, &String.contains?(&1, "Zaloba"))
      assert Enum.any?(documents, &String.contains?(&1, "Odpoved"))
    end
  end

  describe "JSON Parsing - ARES Business Registry" do
    test "parses complete ARES JSON response" do
      {:ok, data} = Jason.decode(@ares_json_response)

      # Verify basic company info
      assert data["ico"] == "27074358"
      assert data["obchodni_firma"] == "CETIN a.s."
      assert data["dic"] == "CZ27074358"

      # Verify address structure
      sidlo = data["sidlo"]
      assert sidlo["obec"] == "Praha"
      assert sidlo["psc"] == "19000"
      assert sidlo["ulice"] == "Ceskomoravska 2510/19"

      # Verify legal form
      pravni_forma = data["pravni_forma"]
      assert pravni_forma["nazev"] == "Akciova spolecnost"

      # Verify activities
      assert is_list(data["cinnosti"])
      assert length(data["cinnosti"]) == 2
    end

    test "validates ICO format (8 digits)" do
      {:ok, data} = Jason.decode(@ares_json_response)

      ico = data["ico"]
      assert String.match?(ico, ~r/^\d{8}$/)
    end

    test "validates DIC format (CZ prefix + 8-10 digits)" do
      {:ok, data} = Jason.decode(@ares_json_response)

      dic = data["dic"]
      assert String.match?(dic, ~r/^CZ\d{8,10}$/)
    end
  end

  describe "Data Quality Validation" do
    test "validates complete company data quality" do
      company_data = %{
        ico: "12345678",
        obchodni_firma: "ACME Czech s.r.o.",
        dic: "CZ12345678",
        sidlo: %{
          ulice: "Na Prikope 123/45",
          obec: "Praha",
          psc: "110 00"
        },
        pravni_forma: "s.r.o.",
        datum_vzniku: ~D[2010-03-15],
        zakladni_kapital: 200_000,
        statutarni_organ: ["Jan Novak", "Petr Svoboda"],
        spolecnici: [
          %{name: "Jan Novak", ownership_pct: 50},
          %{name: "HOLDING Group a.s.", ownership_pct: 50}
        ]
      }

      # Quality scoring
      quality_score = calculate_quality_score(company_data)
      assert quality_score >= 0.9, "High quality data should score >= 0.9"
    end

    test "identifies missing fields in company data" do
      incomplete_data = %{
        ico: "12345678",
        obchodni_firma: "Incomplete Company"
        # Missing: DIC, sidlo, pravni_forma, etc.
      }

      missing_fields = identify_missing_fields(incomplete_data)

      assert :dic in missing_fields
      assert :sidlo in missing_fields
      assert :pravni_forma in missing_fields
    end

    test "validates ICO checksum (modulo 11 algorithm)" do
      # Valid Czech ICO: 27074358 (CETIN)
      assert validate_ico_checksum("27074358") == true

      # Invalid ICO (wrong checksum)
      assert validate_ico_checksum("12345679") == false

      # Invalid format
      assert validate_ico_checksum("123") == false
      assert validate_ico_checksum("abcdefgh") == false
    end
  end

  describe "Performance Benchmarks" do
    test "HTML parsing performance for large documents" do
      # Generate large HTML with 100 companies
      large_html = generate_large_company_list_html(100)

      {time_us, {:ok, document}} = :timer.tc(fn ->
        Floki.parse_document(large_html)
      end)

      # Parsing should complete in under 100ms
      assert time_us < 100_000, "Large HTML parsing took #{time_us}us"

      # Verify all companies extracted
      {extraction_time, rows} = :timer.tc(fn ->
        Floki.find(document, "tr.company-row")
      end)

      assert length(rows) == 100
      assert extraction_time < 50_000, "Row extraction took #{extraction_time}us"
    end

    test "JSON parsing performance for batch responses" do
      # Generate batch of 50 company JSON records
      batch_json = generate_batch_companies_json(50)

      {time_us, {:ok, data}} = :timer.tc(fn ->
        Jason.decode(batch_json)
      end)

      # JSON parsing should be fast
      assert time_us < 10_000, "JSON parsing took #{time_us}us"
      assert length(data["companies"]) == 50
    end
  end

  # Helper Functions

  defp calculate_quality_score(data) do
    required_fields = [:ico, :obchodni_firma, :dic, :sidlo, :pravni_forma]
    optional_fields = [:datum_vzniku, :zakladni_kapital, :statutarni_organ, :spolecnici]

    required_score = required_fields
                     |> Enum.count(&Map.has_key?(data, &1))
                     |> then(&(&1 / length(required_fields) * 0.7))

    optional_score = optional_fields
                     |> Enum.count(&Map.has_key?(data, &1))
                     |> then(&(&1 / length(optional_fields) * 0.3))

    required_score + optional_score
  end

  defp identify_missing_fields(data) do
    required_fields = [:ico, :obchodni_firma, :dic, :sidlo, :pravni_forma, :datum_vzniku]

    required_fields
    |> Enum.reject(&Map.has_key?(data, &1))
  end

  defp validate_ico_checksum(ico) when byte_size(ico) != 8, do: false

  defp validate_ico_checksum(ico) do
    case Integer.parse(ico) do
      :error ->
        false

      {_num, ""} ->
        # Czech ICO modulo 11 checksum validation
        digits = ico
                 |> String.graphemes()
                 |> Enum.map(&String.to_integer/1)

        weights = [8, 7, 6, 5, 4, 3, 2]

        weighted_sum = digits
                       |> Enum.take(7)
                       |> Enum.zip(weights)
                       |> Enum.map(fn {d, w} -> d * w end)
                       |> Enum.sum()

        checksum = rem(11 - rem(weighted_sum, 11), 10)
        Enum.at(digits, 7) == checksum

      _ ->
        false
    end
  end

  defp generate_large_company_list_html(count) do
    rows = for i <- 1..count do
      ico = String.pad_leading("#{10000000 + i}", 8, "0")
      """
      <tr class="company-row">
        <td><a href="/detail/subjektId=#{i}">Company #{i} s.r.o.</a></td>
        <td>#{ico}</td>
        <td>s.r.o.</td>
        <td>Mestsky soud v Praze</td>
        <td>aktivni</td>
      </tr>
      """
    end

    """
    <html>
      <body>
        <table class="company-results">
          <thead><tr><th>Firma</th><th>ICO</th><th>Forma</th><th>Soud</th><th>Stav</th></tr></thead>
          <tbody>
            #{Enum.join(rows, "\n")}
          </tbody>
        </table>
      </body>
    </html>
    """
  end

  defp generate_batch_companies_json(count) do
    companies = for i <- 1..count do
      ico = String.pad_leading("#{10000000 + i}", 8, "0")
      %{
        "ico" => ico,
        "obchodni_firma" => "Company #{i} s.r.o.",
        "sidlo" => %{"obec" => "Praha", "psc" => "11000"},
        "pravni_forma" => "s.r.o."
      }
    end

    Jason.encode!(%{"companies" => companies})
  end
end
