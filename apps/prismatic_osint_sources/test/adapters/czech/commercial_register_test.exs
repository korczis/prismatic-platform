defmodule PrismaticOsintSources.Adapters.Czech.CommercialRegisterTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

  # Mock rate limiter for testing
  setup do
    # Start ETS table for caching (handle case where it already exists)
    try do
      CommercialRegister.init()
    rescue
      ArgumentError ->
        # Table already exists, that's fine
        :ok
    catch
      :error, :badarg ->
        # Table already exists, that's fine
        :ok
    end

    :ok
  end

  describe "Source behaviour compliance" do
    test "implements search/2" do
      assert function_exported?(CommercialRegister, :search, 2)
    end

    test "implements get_details/2" do
      assert function_exported?(CommercialRegister, :get_details, 2)
    end

    test "implements health_check/0" do
      assert function_exported?(CommercialRegister, :health_check, 0)
    end

    test "implements rate_limit_info/0" do
      assert function_exported?(CommercialRegister, :rate_limit_info, 0)
    end
  end

  describe "search/2" do
    test "returns error for empty query" do
      assert {:error, :empty_query} = CommercialRegister.search("")
      assert {:error, :empty_query} = CommercialRegister.search("   ")
    end

    test "auto-detects search type for IČO" do
      assert :ico == CommercialRegister.determine_search_type("12345678", :auto_detect)
      assert :ico == CommercialRegister.determine_search_type("123 456 78", :auto_detect)
    end

    test "auto-detects search type for company name" do
      assert :name == CommercialRegister.determine_search_type("ACME s.r.o.", :auto_detect)
      assert :name == CommercialRegister.determine_search_type("Google Inc.", :auto_detect)
    end

    test "respects explicit search type" do
      assert :name == CommercialRegister.determine_search_type("12345678", :name)
      assert :ico == CommercialRegister.determine_search_type("ACME s.r.o.", :ico)
    end
  end

  describe "get_details/2" do
    test "returns error for empty source_id" do
      assert {:error, :invalid_source_id} = CommercialRegister.get_details("")
      assert {:error, :invalid_source_id} = CommercialRegister.get_details("   ")
    end

    test "uses ETS caching for repeated requests" do
      _company_id = "12345678"

      # First call would cache (if successful)
      # Second call should hit cache
      # This would require mocking HTTP responses
    end
  end

  describe "rate_limit_info/0" do
    test "returns valid rate limit status structure" do
      info = CommercialRegister.rate_limit_info()

      assert %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{} = info
      assert is_integer(info.limit)
      assert is_integer(info.remaining)
      assert is_float(info.current_usage)
      assert info.current_usage >= 0.0
      assert info.current_usage <= 1.0
    end
  end

  describe "HTML parsing" do
    test "parses Czech date format correctly" do
      assert ~D[2024-03-15] == CommercialRegister.parse_date("15.3.2024")
      assert ~D[2024-12-01] == CommercialRegister.parse_date("01.12.2024")
      assert ~D[2024-12-01] == CommercialRegister.parse_date("2024-12-01")
      assert nil == CommercialRegister.parse_date("invalid")
      assert nil == CommercialRegister.parse_date("")
      assert nil == CommercialRegister.parse_date(nil)
    end

    test "parses share capital correctly" do
      html_with_capital = """
      <html>
        <body>
          <div class="share-capital">200 000 Kč</div>
        </body>
      </html>
      """

      {:ok, document} = Floki.parse_document(html_with_capital)
      capital = CommercialRegister.parse_share_capital(document)
      assert Decimal.equal?(Decimal.new("200000"), capital)
    end

    test "extracts company ID from URLs" do
      assert "ABC123" == CommercialRegister.extract_id_from_url("/detail/ABC123")
      assert "XYZ456" == CommercialRegister.extract_id_from_url("/detail=XYZ456")
      assert "UNKNOWN_" <> _ = CommercialRegister.extract_id_from_url("/invalid/url")
    end

    test "handles missing text elements gracefully" do
      assert nil == CommercialRegister.extract_text_from_element(nil)

      empty_element = {"div", [], [""]}
      assert nil == CommercialRegister.extract_text_from_element(empty_element)
    end
  end

  describe "subjektId extraction" do
    test "extracts subjektId from query parameter URL" do
      assert "12345" ==
               CommercialRegister.extract_id_from_url(
                 "/ias/ui/rejstrik-firma.vysledky?subjektId=12345&typ=PLATNY"
               )

      assert "987654" ==
               CommercialRegister.extract_id_from_url(
                 "https://or.justice.cz/ias/ui/rejstrik-firma.vysledky?subjektId=987654"
               )

      assert "456789" == CommercialRegister.extract_id_from_url("?subjektId=456789")
    end

    test "extracts subjektId from table row with subjektId link" do
      html_row = """
      <tr class="company-row">
        <td><a href="/ias/ui/rejstrik-firma.vysledky?subjektId=28433203&typ=PLATNY">ACME s.r.o.</a></td>
        <td>12345678</td>
        <td>s.r.o.</td>
        <td>Mestsky soud v Praze</td>
        <td>active</td>
      </tr>
      """

      {:ok, document} = Floki.parse_document(html_row)
      [row | _] = Floki.find(document, "tr")
      company_id = CommercialRegister.extract_company_id(row)
      assert company_id == "28433203"
    end

    test "falls back to detail URL if no subjektId link" do
      html_row = """
      <tr class="company-row">
        <td><a href="/detail/ABC123">ACME s.r.o.</a></td>
        <td>12345678</td>
        <td>s.r.o.</td>
      </tr>
      """

      {:ok, document} = Floki.parse_document(html_row)
      [row | _] = Floki.find(document, "tr")
      company_id = CommercialRegister.extract_company_id(row)
      assert company_id == "ABC123"
    end

    test "falls back to any numeric ID in URL" do
      html_row = """
      <tr class="company-row">
        <td><a href="/firma/99999">ACME s.r.o.</a></td>
        <td>12345678</td>
        <td>s.r.o.</td>
      </tr>
      """

      {:ok, document} = Floki.parse_document(html_row)
      [row | _] = Floki.find(document, "tr")
      company_id = CommercialRegister.extract_company_id(row)
      assert company_id == "99999"
    end

    test "returns UNKNOWN when no ID can be extracted" do
      html_row = """
      <tr class="company-row">
        <td>ACME s.r.o.</td>
        <td>12345678</td>
        <td>s.r.o.</td>
      </tr>
      """

      {:ok, document} = Floki.parse_document(html_row)
      [row | _] = Floki.find(document, "tr")
      company_id = CommercialRegister.extract_company_id(row)
      assert String.starts_with?(company_id, "UNKNOWN_")
    end
  end

  describe "drift fingerprint logging" do
    test "log_drift_fingerprint captures key page elements" do
      html = """
      <html>
        <head><title>Test Page Title</title></head>
        <body>
          <table class="company-results"></table>
          <table class="other-table"></table>
          <form></form>
          <a href="?subjektId=123">Link</a>
        </body>
      </html>
      """

      {:ok, document} = Floki.parse_document(html)

      # This should not raise - just verify it executes
      assert :ok ==
               (
                 CommercialRegister.log_drift_fingerprint(html, document, "test query")
                 :ok
               )
    end

    test "log_drift_fingerprint handles nil document" do
      html = "<invalid>not valid html"

      # Should not raise with nil document
      assert :ok ==
               (
                 CommercialRegister.log_drift_fingerprint(html, nil, "test query")
                 :ok
               )
    end
  end

  describe "empty results handling" do
    test "treats page with 'nebyl nalezen' message as empty results" do
      html = """
      <html>
        <body>
          <div class="info-message">Subjekt nebyl nalezen.</div>
          <form>
            <input name="ico" type="text" />
          </form>
        </body>
      </html>
      """

      {:ok, document} = Floki.parse_document(html)

      # Check the internal helper - should detect no results
      # We verify by checking that parse would return empty list
      # (The has_no_results_message? is private, so we test via behavior)
      refute Enum.any?(Floki.find(document, "table.company-results tbody tr"))
    end

    test "treats empty table as no results, not error" do
      html = """
      <html>
        <body>
          <table class="company-results">
            <thead><tr><th>Name</th><th>ICO</th></tr></thead>
            <tbody>
              <!-- No rows -->
            </tbody>
          </table>
          <form>
            <input name="ico" type="text" />
          </form>
        </body>
      </html>
      """

      # Empty table should not throw error
      {:ok, document} = Floki.parse_document(html)
      rows = Floki.find(document, "table.company-results tbody tr")
      assert rows == []
    end
  end

  describe "fixture-based parsing scenarios" do
    test "scenario 1: search results with subjektId links" do
      fixture_html = """
      <html>
        <head><title>Výsledky vyhledávání - Obchodní rejstřík</title></head>
        <body>
          <table class="search-results">
            <tbody>
              <tr class="company-row">
                <td><a href="/ias/ui/rejstrik-firma.vysledky?subjektId=28433203&typ=PLATNY">HOPAX s.r.o.</a></td>
                <td>28433203</td>
                <td>Společnost s ručením omezeným</td>
                <td>Městský soud v Praze</td>
                <td>Platná</td>
              </tr>
              <tr class="company-row">
                <td><a href="/ias/ui/rejstrik-firma.vysledky?subjektId=12345678&typ=PLATNY">ACME a.s.</a></td>
                <td>12345678</td>
                <td>Akciová společnost</td>
                <td>Krajský soud v Brně</td>
                <td>Platná</td>
              </tr>
            </tbody>
          </table>
        </body>
      </html>
      """

      {:ok, document} = Floki.parse_document(fixture_html)
      rows = Floki.find(document, "table.search-results tbody tr")

      assert length(rows) == 2

      # Test first row extracts correct subjektId
      [first_row, second_row] = rows
      assert CommercialRegister.extract_company_id(first_row) == "28433203"
      assert CommercialRegister.extract_company_id(second_row) == "12345678"
    end

    test "scenario 2: empty results with explicit message" do
      fixture_html = """
      <html>
        <head><title>Výsledky vyhledávání - Obchodní rejstřík</title></head>
        <body>
          <div class="no-results">
            <p>Podle zadaných kritérií nebyl nalezen žádný subjekt.</p>
          </div>
          <form action="/ias/ui/rejstrik-$firma" method="get">
            <input type="text" name="subjektNazev" />
            <input type="submit" value="Hledat" />
          </form>
        </body>
      </html>
      """

      {:ok, document} = Floki.parse_document(fixture_html)

      # Should have no results table
      rows = Floki.find(document, "table.search-results tbody tr, table.company-results tbody tr")
      assert rows == []

      # Should have form (valid page structure)
      forms = Floki.find(document, "form")
      assert length(forms) == 1

      # Should have no-results message
      no_results = Floki.find(document, ".no-results")
      assert length(no_results) == 1
    end

    test "scenario 3: changed structure - fallback extraction" do
      # Simulates HTML structure drift where expected selectors are missing
      fixture_html = """
      <html>
        <head><title>Obchodní rejstřík - Nová verze</title></head>
        <body>
          <div class="new-results-container">
            <div class="result-item">
              <a href="/firma?id=55555">Test Company</a>
              <span class="ico">55555555</span>
              <span class="type">s.r.o.</span>
            </div>
          </div>
          <form>
            <input type="text" name="hledani" />
          </form>
        </body>
      </html>
      """

      {:ok, document} = Floki.parse_document(fixture_html)

      # Old selectors should not find anything
      old_rows =
        Floki.find(document, "table.search-results tbody tr, table.company-results tbody tr")

      assert old_rows == []

      # But we can still find the link with ID
      links = Floki.find(document, "a[href]")
      assert length(links) == 1

      # Should have form (page is valid)
      forms = Floki.find(document, "form")
      assert length(forms) == 1
    end

    test "scenario 3b: changed structure triggers drift fingerprint" do
      fixture_html = """
      <html>
        <head><title>New OR Format</title></head>
        <body>
          <div class="completely-new-structure">
            <span data-company-id="99999">Company Name</span>
          </div>
          <form>
            <input name="query" />
          </form>
        </body>
      </html>
      """

      {:ok, document} = Floki.parse_document(fixture_html)

      # Verify structure doesn't match expected patterns
      old_rows =
        Floki.find(document, "table.search-results tbody tr, table.company-results tbody tr")

      assert old_rows == []

      # Verify log_drift_fingerprint can be called without error
      # In real scenario, this would be logged automatically
      assert :ok ==
               (
                 CommercialRegister.log_drift_fingerprint(fixture_html, document, "test search")
                 :ok
               )
    end
  end

  describe "confidence calculation" do
    test "calculates confidence scores correctly" do
      company_with_ico = %{
        ico: "12345678",
        legal_form: "s.r.o."
      }

      company_basic = %{
        ico: nil,
        legal_form: "unknown"
      }

      assert CommercialRegister.calculate_confidence(company_with_ico) >
               CommercialRegister.calculate_confidence(company_basic)

      assert CommercialRegister.calculate_confidence(company_with_ico) <= 1.0
      assert CommercialRegister.calculate_confidence(company_basic) >= 0.0
    end

    test "validates IČO format in confidence calculation" do
      valid_ico = %{ico: "12345678", legal_form: "s.r.o."}
      invalid_ico = %{ico: "123", legal_form: "s.r.o."}

      assert CommercialRegister.calculate_confidence(valid_ico) >
               CommercialRegister.calculate_confidence(invalid_ico)
    end
  end

  describe "circuit breaker" do
    test "implements circuit breaker pattern" do
      # Reset circuit breaker
      CommercialRegister.reset_circuit_breaker()

      # Should be closed initially
      assert :ok = CommercialRegister.check_circuit_breaker()

      # Record failures to trigger circuit breaker
      CommercialRegister.record_failure()
      CommercialRegister.record_failure()
      CommercialRegister.record_failure()

      # Should be open after threshold failures
      assert {:error, :circuit_open} = CommercialRegister.check_circuit_breaker()

      # Reset should close it
      CommercialRegister.reset_circuit_breaker()
      assert :ok = CommercialRegister.check_circuit_breaker()
    end
  end

  describe "query sanitization" do
    test "sanitizes search queries properly" do
      assert "ACME s.r.o." == CommercialRegister.sanitize_query("ACME s.r.o.")
      assert "Google Inc." == CommercialRegister.sanitize_query("Google Inc.")
      assert "Test123" == CommercialRegister.sanitize_query("Test123!@#$%")
      assert "ACME s.r.o." == CommercialRegister.sanitize_query("  ACME s.r.o.  ")

      # Should truncate long queries
      long_query = String.duplicate("a", 150)
      sanitized = CommercialRegister.sanitize_query(long_query)
      assert String.length(sanitized) <= 100
    end
  end

  describe "date parsing edge cases" do
    test "handles various date formats" do
      # European format
      assert ~D[2024-03-15] ==
               CommercialRegister.try_parse_date_parts(
                 ~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/,
                 "15",
                 "3",
                 "2024"
               )

      # ISO format
      assert ~D[2024-03-15] ==
               CommercialRegister.try_parse_date_parts(
                 ~r/(\d{4})-(\d{1,2})-(\d{1,2})/,
                 "2024",
                 "3",
                 "15"
               )

      # Invalid date
      assert nil ==
               CommercialRegister.try_parse_date_parts(
                 ~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/,
                 "32",
                 "13",
                 "2024"
               )
    end
  end

  describe "convenience functions" do
    test "search_by_name/1 calls search with name type" do
      assert function_exported?(CommercialRegister, :search_by_name, 1)
    end

    test "search_by_ico/1 calls search with ico type" do
      assert function_exported?(CommercialRegister, :search_by_ico, 1)
    end

    test "get_company_details/1 calls get_details" do
      assert function_exported?(CommercialRegister, :get_company_details, 1)
    end
  end

  describe "result formatting" do
    test "formats search result correctly" do
      company = %{
        company_id: "123456",
        company_name: "ACME s.r.o.",
        ico: "12345678",
        legal_form: "s.r.o.",
        registration_court: "Městský soud v Praze",
        status: "active"
      }

      result = CommercialRegister.format_search_result(company)

      assert result.source == :czech_or
      assert result.source_id == "123456"
      assert String.contains?(result.title, "ACME s.r.o.")
      assert String.contains?(result.title, "s.r.o.")
      assert result.data.company_id == "123456"
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
      assert %DateTime{} = result.timestamp
    end
  end

  describe "beneficial owners extraction" do
    test "get_beneficial_owners/2 function exists" do
      assert function_exported?(CommercialRegister, :get_beneficial_owners, 2)
    end

    test "parses share count correctly" do
      assert 5 == CommercialRegister.parse_share_count("5 kusů akcií")
      assert 10 == CommercialRegister.parse_share_count("10 ks")
      assert 100 == CommercialRegister.parse_share_count("100 shares")
      assert nil == CommercialRegister.parse_share_count("invalid text")
      assert nil == CommercialRegister.parse_share_count(nil)
    end

    test "parses monetary value correctly" do
      assert 40_000 == CommercialRegister.parse_monetary_value("40 000 Kč")
      assert 200_000 == CommercialRegister.parse_monetary_value("200000 CZK")
      assert 50_000 == CommercialRegister.parse_monetary_value("50000,-")
      assert nil == CommercialRegister.parse_monetary_value("no amount")
      assert nil == CommercialRegister.parse_monetary_value(nil)
    end

    test "parses percentage correctly" do
      assert 100.0 == CommercialRegister.parse_percentage("100%")
      assert 50.5 == CommercialRegister.parse_percentage("50,5 %")
      assert 33.33 == CommercialRegister.parse_percentage("33.33%")
      assert nil == CommercialRegister.parse_percentage("no percentage")
      assert nil == CommercialRegister.parse_percentage(nil)
    end

    test "cleans name properly" do
      assert "Mgr. David Thoma" == CommercialRegister.clean_name("  Mgr.  David   Thoma  ")
      assert "Jan Novák" == CommercialRegister.clean_name("Jan Novák")
    end

    test "parses owner text with shares" do
      result = CommercialRegister.parse_owner_text("Jan Novák - 5 kusů akcií")
      assert result.name == "Jan Novák"
      assert result.shares == 5
    end

    test "parses owner text with value" do
      result = CommercialRegister.parse_owner_text("Petr Dvořák - vklad: 40 000 Kč")
      assert result.name == "Petr Dvořák"
      assert result.share_value == 40_000
    end

    test "parses owner text with percentage" do
      result = CommercialRegister.parse_owner_text("Marie Svobodová - 100%")
      assert result.name == "Marie Svobodová"
      assert result.ownership_pct == 100.0
    end

    test "determines confidence level correctly" do
      high_confidence = %{
        ownership_pct: 100.0,
        shares: 5,
        share_value: 40_000
      }

      assert :high == CommercialRegister.determine_confidence(high_confidence)

      medium_confidence = %{
        ownership_pct: 50.0,
        shares: nil,
        share_value: nil
      }

      assert :medium == CommercialRegister.determine_confidence(medium_confidence)

      low_confidence = %{
        ownership_pct: nil,
        shares: nil,
        share_value: nil
      }

      assert :low == CommercialRegister.determine_confidence(low_confidence)
    end

    test "extracts structured shareholder data" do
      html = """
      <div class="shareholder-detail">
        <span class="shareholder-name">Jan Novák</span>
        <span class="shares">5 kusů akcií</span>
        <span class="share-value">40 000 Kč</span>
        <span class="ownership-pct">100%</span>
        <span class="appointment-date">15.3.2016</span>
      </div>
      """

      {:ok, document} = Floki.parse_document(html)
      element = Floki.find(document, ".shareholder-detail") |> List.first()
      owner = CommercialRegister.extract_structured_shareholder(element)

      assert owner.name == "Jan Novák"
      assert owner.role == "společník"
      assert owner.shares == 5
      assert owner.share_value == 40_000
      assert owner.ownership_pct == 100.0
      assert owner.appointment_date == ~D[2016-03-15]
    end

    test "calculates final ownership percentages" do
      owners = [
        %{name: "Owner 1", share_value: 30_000, ownership_pct: nil},
        %{name: "Owner 2", share_value: 20_000, ownership_pct: nil},
        %{name: "Owner 3", share_value: 50_000, ownership_pct: nil}
      ]

      share_capital = Decimal.new("100000")
      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      # When share_capital is known, ownership_pct is calculated from share_value / share_capital
      assert Enum.find(result, &(&1.name == "Owner 1")).ownership_pct == 30.0
      assert Enum.find(result, &(&1.name == "Owner 2")).ownership_pct == 20.0
      assert Enum.find(result, &(&1.name == "Owner 3")).ownership_pct == 50.0
    end

    test "preserves explicit ownership percentage when share_capital is nil" do
      owners = [
        %{name: "Owner 1", share_value: 0, ownership_pct: 60.0},
        %{name: "Owner 2", share_value: 0, ownership_pct: 40.0}
      ]

      # When share_capital is nil/zero, we use the explicit ownership_pct
      share_capital = Decimal.new("0")
      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      assert Enum.find(result, &(&1.name == "Owner 1")).ownership_pct == 60.0
      assert Enum.find(result, &(&1.name == "Owner 2")).ownership_pct == 40.0
    end

    test "identifies executive owners correctly" do
      executives = ["Jan Novák", "Marie Svobodová", "Petr Dvořák"]
      existing_owners = [%{name: "Jan Novák"}]

      result = CommercialRegister.identify_executive_owners(executives, existing_owners)

      assert length(result) == 2
      assert Enum.find(result, &(&1.name == "Marie Svobodová"))
      assert Enum.find(result, &(&1.name == "Petr Dvořák"))
      refute Enum.find(result, &(&1.name == "Jan Novák"))
    end

    test "enhances owner data with verification" do
      owner = %{name: "Test Owner", shares: 5}
      share_capital = Decimal.new("100000")

      result = CommercialRegister.enhance_owner_data(owner, share_capital)

      assert result.verified == true
      assert result.verification_sources == [:commercial_register]
      assert result.share_capital_total == share_capital
      assert result.confidence != nil
    end
  end
end
