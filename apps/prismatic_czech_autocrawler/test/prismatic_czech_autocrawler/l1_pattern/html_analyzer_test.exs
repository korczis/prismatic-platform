defmodule PrismaticCzechAutocrawler.L1Pattern.HTMLAnalyzerTest do
  @moduledoc """
  Comprehensive test suite for HTML structure analysis of Czech registry pages.

  Tests parsing and extraction of business entity information from various
  Czech registry sources (ARES, Justice.cz, CUZK).
  """

  use ExUnit.Case, async: true
  use ExUnitProperties
  alias PrismaticCzechAutocrawler.L1Pattern.HTMLAnalyzer

  @ares_sample_html """
  <html>
    <body>
      <div class="company-detail">
        <h2>Základní údaje</h2>
        <table class="table-basic">
          <tr>
            <td class="label">Obchodní firma:</td>
            <td class="value">Example s.r.o.</td>
          </tr>
          <tr>
            <td class="label">IČO:</td>
            <td class="value">12345678</td>
          </tr>
          <tr>
            <td class="label">DIČ:</td>
            <td class="value">CZ12345678</td>
          </tr>
          <tr>
            <td class="label">Právní forma:</td>
            <td class="value">Společnost s ručením omezeným</td>
          </tr>
        </table>
      </div>
    </body>
  </html>
  """

  @justice_sample_html """
  <html>
    <body>
      <div class="detail-content">
        <h3>Obchodní rejstřík</h3>
        <div class="company-info">
          <div class="field">
            <span class="label">Obchodní firma:</span>
            <span class="data">Justice Test s.r.o.</span>
          </div>
          <div class="field">
            <span class="label">Identifikační číslo osoby:</span>
            <span class="data">87654321</span>
          </div>
          <div class="field">
            <span class="label">Sídlo:</span>
            <span class="data">Testovací ulice 123, Brno, PSČ 60200</span>
          </div>
        </div>
      </div>
    </body>
  </html>
  """

  @cuzk_sample_html """
  <html>
    <body>
      <div class="cadastral-info">
        <table class="property-table">
          <tr>
            <td>Vlastník:</td>
            <td>CUZK Test a.s.</td>
          </tr>
          <tr>
            <td>IČO vlastníka:</td>
            <td>11223344</td>
          </tr>
          <tr>
            <td>Adresa:</td>
            <td>Hlavní náměstí 1, 110 00 Praha 1</td>
          </tr>
        </table>
      </div>
    </body>
  </html>
  """

  describe "analyze_structure/1" do
    test "analyzes complete HTML document structure" do
      result = HTMLAnalyzer.analyze_structure(@ares_sample_html)

      assert %{
               page_type: :ares,
               structure: structure,
               entities: entities,
               quality_score: score
             } = result

      assert structure.has_tables == true
      assert structure.has_forms == false
      assert length(entities) >= 1
      assert score >= 0.8
    end

    test "identifies different registry page types" do
      # Test ARES page identification
      ares_result = HTMLAnalyzer.analyze_structure(@ares_sample_html)
      assert ares_result.page_type == :ares

      # Test Justice page identification
      justice_result = HTMLAnalyzer.analyze_structure(@justice_sample_html)
      assert justice_result.page_type == :justice

      # Test CUZK page identification
      cuzk_result = HTMLAnalyzer.analyze_structure(@cuzk_sample_html)
      assert cuzk_result.page_type == :cuzk
    end

    test "handles malformed HTML gracefully" do
      malformed_html = "<html><body><div>Incomplete"

      result = HTMLAnalyzer.analyze_structure(malformed_html)

      assert %{
               page_type: :unknown,
               structure: structure,
               entities: [],
               quality_score: score,
               warnings: warnings
             } = result

      assert score < 0.5
      assert "malformed_html" in warnings
    end

    test "analyzes empty HTML" do
      result = HTMLAnalyzer.analyze_structure("")

      assert %{
               page_type: :unknown,
               structure: %{elements: 0},
               entities: [],
               quality_score: 0.0,
               errors: ["empty_html"]
             } = result
    end
  end

  describe "extract_entity_data/1" do
    test "extracts complete entity data from ARES HTML" do
      result = HTMLAnalyzer.extract_entity_data(@ares_sample_html)

      assert {:ok, entity_data} = result
      assert entity_data["name"] == "Example s.r.o."
      assert entity_data["ico"] == "12345678"
      assert entity_data["dic"] == "CZ12345678"
      assert entity_data["legal_form"] == "Společnost s ručením omezeným"
      assert entity_data["registry_source"] == "ares"
    end

    test "extracts entity data from Justice.cz HTML" do
      result = HTMLAnalyzer.extract_entity_data(@justice_sample_html)

      assert {:ok, entity_data} = result
      assert entity_data["name"] == "Justice Test s.r.o."
      assert entity_data["ico"] == "87654321"
      assert entity_data["address"] == "Testovací ulice 123, Brno, PSČ 60200"
      assert entity_data["registry_source"] == "justice"
    end

    test "extracts entity data from CUZK HTML" do
      result = HTMLAnalyzer.extract_entity_data(@cuzk_sample_html)

      assert {:ok, entity_data} = result
      assert entity_data["name"] == "CUZK Test a.s."
      assert entity_data["ico"] == "11223344"
      assert entity_data["address"] == "Hlavní náměstí 1, 110 00 Praha 1"
      assert entity_data["registry_source"] == "cuzk"
    end

    test "handles HTML with missing required fields" do
      incomplete_html = """
      <html><body>
        <table>
          <tr><td>Obchodní firma:</td><td>Incomplete Company</td></tr>
        </table>
      </body></html>
      """

      result = HTMLAnalyzer.extract_entity_data(incomplete_html)

      assert {:ok, entity_data} = result
      assert entity_data["name"] == "Incomplete Company"
      assert is_nil(entity_data["ico"])
      assert entity_data["completeness_score"] < 0.5
    end
  end

  describe "detect_page_type/1" do
    test "detects ARES page indicators" do
      ares_indicators = [
        "<title>Administrativní registr ekonomických subjektů</title>",
        "<div class=\"ares-content\">",
        "Základní údaje subjektu"
      ]

      for indicator <- ares_indicators do
        html = "<html><head>#{indicator}</head><body></body></html>"
        assert HTMLAnalyzer.detect_page_type(html) == :ares
      end
    end

    test "detects Justice.cz page indicators" do
      justice_indicators = [
        "<title>Obchodní rejstřík a Sbírka listin</title>",
        "<div class=\"justice-portal\">",
        "Výpis z obchodního rejstříku"
      ]

      for indicator <- justice_indicators do
        html = "<html><head>#{indicator}</head><body></body></html>"
        assert HTMLAnalyzer.detect_page_type(html) == :justice
      end
    end

    test "detects CUZK page indicators" do
      cuzk_indicators = [
        "<title>Nahlížení do katastru nemovitostí</title>",
        "<div class=\"cuzk-portal\">",
        "Katastrální mapa"
      ]

      for indicator <- cuzk_indicators do
        html = "<html><head>#{indicator}</head><body></body></html>"
        assert HTMLAnalyzer.detect_page_type(html) == :cuzk
      end
    end

    test "returns unknown for unrecognized pages" do
      generic_html = "<html><body><p>Some random content</p></body></html>"
      assert HTMLAnalyzer.detect_page_type(generic_html) == :unknown
    end
  end

  describe "analyze_table_structure/1" do
    test "analyzes simple key-value table structure" do
      table_html = """
      <table class="basic-table">
        <tr><td class="key">Name:</td><td class="value">Test Company</td></tr>
        <tr><td class="key">IČO:</td><td class="value">12345678</td></tr>
      </table>
      """

      result = HTMLAnalyzer.analyze_table_structure(table_html)

      assert %{
               table_type: :key_value,
               row_count: 2,
               column_count: 2,
               has_headers: false,
               data_quality: quality
             } = result

      assert quality >= 0.8
    end

    test "analyzes complex table with headers" do
      table_html = """
      <table>
        <thead>
          <tr><th>Field</th><th>Value</th><th>Status</th></tr>
        </thead>
        <tbody>
          <tr><td>Name</td><td>Company Ltd</td><td>Active</td></tr>
          <tr><td>IČO</td><td>87654321</td><td>Valid</td></tr>
        </tbody>
      </table>
      """

      result = HTMLAnalyzer.analyze_table_structure(table_html)

      assert %{
               table_type: :structured,
               row_count: 2,
               column_count: 3,
               has_headers: true,
               header_names: ["Field", "Value", "Status"]
             } = result
    end
  end

  describe "extract_form_data/1" do
    test "extracts data from search forms" do
      form_html = """
      <form action="/search" method="post">
        <input type="text" name="ico" value="12345678" />
        <input type="text" name="company_name" value="Test s.r.o." />
        <select name="legal_form">
          <option value="sro" selected>s.r.o.</option>
          <option value="as">a.s.</option>
        </select>
        <input type="submit" value="Vyhledat" />
      </form>
      """

      result = HTMLAnalyzer.extract_form_data(form_html)

      assert {:ok, form_data} = result
      assert form_data["ico"] == "12345678"
      assert form_data["company_name"] == "Test s.r.o."
      assert form_data["legal_form"] == "sro"
    end

    test "handles forms with no data" do
      empty_form = "<form><input type=\"submit\" value=\"Submit\" /></form>"

      result = HTMLAnalyzer.extract_form_data(empty_form)

      assert {:ok, form_data} = result
      assert map_size(form_data) == 0
    end
  end

  describe "calculate_quality_score/1" do
    test "calculates high score for complete, well-structured HTML" do
      good_html = """
      <!DOCTYPE html>
      <html lang="cs">
        <head><title>ARES - Výpis</title></head>
        <body>
          <div class="content">
            <table>
              <tr><td>IČO:</td><td>12345678</td></tr>
              <tr><td>Název:</td><td>Test s.r.o.</td></tr>
            </table>
          </div>
        </body>
      </html>
      """

      score = HTMLAnalyzer.calculate_quality_score(good_html)
      assert score >= 0.8
    end

    test "calculates low score for poor quality HTML" do
      bad_html = "<div>Some text without structure"

      score = HTMLAnalyzer.calculate_quality_score(bad_html)
      assert score <= 0.3
    end

    test "gives medium score for partially structured HTML" do
      medium_html = """
      <html>
        <body>
          <p>Company: Test</p>
          <p>IČO: 12345678</p>
        </body>
      </html>
      """

      score = HTMLAnalyzer.calculate_quality_score(medium_html)
      assert score >= 0.4 and score <= 0.7
    end
  end

  # Performance tests
  @tag :benchmark
  test "HTML analysis performance" do
    large_html = String.duplicate(@ares_sample_html, 100)

    start_time = System.monotonic_time()

    Enum.each(1..100, fn _ ->
      HTMLAnalyzer.analyze_structure(large_html)
    end)

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :microsecond)

    # Should analyze 100 large HTML documents in reasonable time
    assert duration < 5_000_000, "HTML analysis took #{duration}μs for 100 documents"
  end

  # Property-based tests
  @tag :property
  property "HTML analysis always returns valid structure" do
    html_generator =
      StreamData.one_of([
        StreamData.constant(@ares_sample_html),
        StreamData.constant(@justice_sample_html),
        StreamData.constant(@cuzk_sample_html),
        StreamData.string(:printable, min_length: 10)
      ])

    check all(html <- html_generator, max_runs: 50) do
      result = HTMLAnalyzer.analyze_structure(html)

      # Result should always be a map with required keys
      assert is_map(result)
      assert Map.has_key?(result, :page_type)
      assert Map.has_key?(result, :structure)
      assert Map.has_key?(result, :entities)
      assert Map.has_key?(result, :quality_score)

      # Quality score should be between 0.0 and 1.0
      assert result.quality_score >= 0.0 and result.quality_score <= 1.0

      # Entities should be a list
      assert is_list(result.entities)
    end
  end
end
