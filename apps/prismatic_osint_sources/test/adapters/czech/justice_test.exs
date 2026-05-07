defmodule PrismaticOsintSources.Adapters.Czech.JusticeTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSources.Adapters.Czech.Justice

  # Mock rate limiter for testing
  setup do
    # Start ETS tables for caching and sessions
    Justice.init()
    :ok
  end

  describe "Source behaviour compliance" do
    test "implements search/2" do
      assert function_exported?(Justice, :search, 2)
    end

    test "implements get_details/2" do
      assert function_exported?(Justice, :get_details, 2)
    end

    test "implements health_check/0" do
      assert function_exported?(Justice, :health_check, 0)
    end

    test "implements rate_limit_info/0" do
      assert function_exported?(Justice, :rate_limit_info, 0)
    end
  end

  describe "search/2" do
    test "returns error for empty query" do
      assert {:error, :empty_query} = Justice.search("")
      assert {:error, :empty_query} = Justice.search("   ")
    end

    test "auto-detects search type for IČO" do
      assert :ico == Justice.determine_search_type("12345678", :auto_detect)
      assert :ico == Justice.determine_search_type("123 456 78", :auto_detect)
    end

    test "auto-detects search type for company name" do
      assert :name == Justice.determine_search_type("ACME s.r.o.", :auto_detect)
      assert :name == Justice.determine_search_type("Google Inc.", :auto_detect)
    end

    test "respects explicit search type" do
      assert :name == Justice.determine_search_type("12345678", :name)
      assert :ico == Justice.determine_search_type("ACME s.r.o.", :ico)
    end
  end

  describe "get_details/2" do
    test "returns error for empty source_id" do
      assert {:error, :invalid_source_id} = Justice.get_details("")
      assert {:error, :invalid_source_id} = Justice.get_details("   ")
    end
  end

  describe "rate_limit_info/0" do
    test "returns valid rate limit status structure" do
      info = Justice.rate_limit_info()

      assert %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{} = info
      assert is_integer(info.limit)
      assert is_integer(info.remaining)
      assert is_float(info.current_usage)
      assert info.current_usage >= 0.0
      assert info.current_usage <= 1.0
    end

    test "has lower limit than Commercial Register (more conservative)" do
      info = Justice.rate_limit_info()
      # More conservative than Commercial Register
      assert info.limit == 20
    end
  end

  describe "public functions" do
    test "get_ownership_structure/2 function exists" do
      assert function_exported?(Justice, :get_ownership_structure, 2)
    end

    test "get_documents/2 function exists" do
      assert function_exported?(Justice, :get_documents, 2)
    end
  end

  describe "session management" do
    test "extracts cookies from headers" do
      headers = [
        {"set-cookie", "JSESSIONID=ABC123; Path=/; HttpOnly"},
        {"set-cookie", "csrf_token=XYZ789; Path=/"},
        {"content-type", "text/html"}
      ]

      cookies = Justice.extract_cookies(headers)
      assert String.contains?(cookies, "JSESSIONID=ABC123")
      assert String.contains?(cookies, "csrf_token=XYZ789")
    end

    test "parses single cookie correctly" do
      cookie_string = "JSESSIONID=ABC123; Path=/; HttpOnly; Secure"
      parsed = Justice.parse_cookie(cookie_string)
      assert parsed == "JSESSIONID=ABC123"
    end

    test "builds headers with session cookies" do
      session = %{
        cookies: "JSESSIONID=ABC123; csrf_token=XYZ789",
        created_at: DateTime.utc_now()
      }

      headers = Justice.build_headers(session)

      assert {"cookie", "JSESSIONID=ABC123; csrf_token=XYZ789"} in headers
      assert {"user-agent", _} = List.keyfind(headers, "user-agent", 0)
      assert {"content-type", _} = List.keyfind(headers, "content-type", 0)
    end
  end

  describe "HTML parsing" do
    test "parses Czech date format correctly" do
      assert ~D[2024-03-15] == Justice.parse_czech_date("15. 3. 2024")
      assert ~D[2024-12-01] == Justice.parse_czech_date("01.12.2024")
      assert ~D[2024-12-01] == Justice.parse_czech_date("1.12.2024")
      assert nil == Justice.parse_czech_date("invalid")
      assert nil == Justice.parse_czech_date("")
      assert nil == Justice.parse_czech_date(nil)
    end

    test "parses share capital amount correctly" do
      assert Decimal.equal?(
               Decimal.new("200000"),
               Justice.parse_share_capital_amount("200 000 Kč")
             )

      assert Decimal.equal?(
               Decimal.new("1000000"),
               Justice.parse_share_capital_amount("1000000 CZK")
             )

      assert Decimal.equal?(
               Decimal.new("0"),
               Justice.parse_share_capital_amount("no amount")
             )

      assert Decimal.equal?(
               Decimal.new("0"),
               Justice.parse_share_capital_amount(nil)
             )
    end

    test "parses share count correctly" do
      assert 5 == Justice.parse_share_count("5 kusů akcií")
      assert 10 == Justice.parse_share_count("10 ks")
      assert 100 == Justice.parse_share_count("100 akcií")
      assert nil == Justice.parse_share_count("invalid text")
      assert nil == Justice.parse_share_count(nil)
    end

    test "parses monetary value correctly" do
      assert 40_000 == Justice.parse_monetary_value("40 000 Kč")
      assert 200_000 == Justice.parse_monetary_value("200000 CZK")
      assert nil == Justice.parse_monetary_value("no amount")
      assert nil == Justice.parse_monetary_value(nil)
    end

    test "parses percentage correctly" do
      assert 100.0 == Justice.parse_percentage("100%")
      assert 50.5 == Justice.parse_percentage("50,5 %")
      assert 33.33 == Justice.parse_percentage("33.33%")
      assert nil == Justice.parse_percentage("no percentage")
      assert nil == Justice.parse_percentage(nil)
    end

    test "cleans name properly" do
      assert "Mgr. David Thoma" == Justice.clean_name("  Mgr.  David   Thoma  ")
      assert "Jan Novák" == Justice.clean_name("Jan  Novák")
    end

    test "extracts company status correctly" do
      # Test with simple status text element
      html_active = """
      <div class="stav">aktivní</div>
      """

      {:ok, doc} = Floki.parse_document(html_active)
      assert "active" == Justice.extract_company_status(doc)

      # Test in liquidation status
      html_liquidation = """
      <div class="stav">v likvidaci</div>
      """

      {:ok, doc} = Floki.parse_document(html_liquidation)
      assert "in_liquidation" == Justice.extract_company_status(doc)

      # Test bankruptcy status
      html_bankrupt = """
      <div class="stav">v konkurzu</div>
      """

      {:ok, doc} = Floki.parse_document(html_bankrupt)
      assert "bankrupt" == Justice.extract_company_status(doc)

      # Test with no status found (should default to active)
      html_no_status = """
      <div>Some other content</div>
      """

      {:ok, doc} = Floki.parse_document(html_no_status)
      assert "active" == Justice.extract_company_status(doc)
    end
  end

  describe "company extraction from search results" do
    test "extracts company ID from link" do
      html = """
      <a href="/subjekt/ABC123">Company Name</a>
      """

      {:ok, doc} = Floki.parse_document(html)
      link = Floki.find(doc, "a") |> List.first()

      assert "ABC123" == Justice.extract_company_id_from_link(link)
    end

    test "handles missing company ID link" do
      assert "UNKNOWN_" <> _ = Justice.extract_company_id_from_link(nil)
    end

    test "extracts IČO from row" do
      html = """
      <tr>
        <td>Company Name</td>
        <td>12345678</td>
        <td>Praha</td>
      </tr>
      """

      {:ok, doc} = Floki.parse_document(html)
      cells = Floki.find(doc, "td")

      assert "12345678" == Justice.extract_ico_from_row(cells)
    end

    test "extracts legal form from row" do
      html = """
      <tr>
        <td>Company Name</td>
        <td>s.r.o.</td>
      </tr>
      """

      {:ok, doc} = Floki.parse_document(html)
      cells = Floki.find(doc, "td")

      assert "s.r.o." == Justice.extract_legal_form(cells)
    end

    test "extracts court from row" do
      html = """
      <tr>
        <td>Company</td>
        <td>Krajský soud v Praha</td>
      </tr>
      """

      {:ok, doc} = Floki.parse_document(html)
      cells = Floki.find(doc, "td")

      assert "Krajský soud v Praha" == Justice.extract_court_from_row(cells)
    end
  end

  describe "ownership structure" do
    test "extracts structured owner data" do
      html = """
      <tr>
        <td class="owner-name">Jan Novák</td>
        <td class="shares">5 kusů</td>
        <td class="value">40 000 Kč</td>
        <td class="percentage">100%</td>
      </tr>
      """

      {:ok, document} = Floki.parse_document(html)
      element = Floki.find(document, "tr") |> List.first()
      owner = Justice.extract_structured_owner(element)

      assert owner.name == "Jan Novák"
      assert owner.role == "společník"
      assert owner.shares == 5
      assert owner.share_value == 40_000
      assert owner.ownership_pct == 100.0
      assert owner.verified == true
      assert owner.verification_sources == [:justice_cz]
      assert owner.confidence == :high
    end

    test "calculates ownership percentages when missing" do
      owners = [
        %{name: "Owner 1", share_value: 30_000, ownership_pct: nil},
        %{name: "Owner 2", share_value: 70_000, ownership_pct: nil}
      ]

      result = Justice.calculate_ownership_percentages(owners, Decimal.new("100000"))

      assert Enum.find(result, &(&1.name == "Owner 1")).ownership_pct == 30.0
      assert Enum.find(result, &(&1.name == "Owner 2")).ownership_pct == 70.0
    end

    test "preserves existing ownership percentages" do
      owners = [
        %{name: "Owner 1", share_value: 30_000, ownership_pct: 35.0},
        %{name: "Owner 2", share_value: 70_000, ownership_pct: 65.0}
      ]

      result = Justice.calculate_ownership_percentages(owners, Decimal.new("100000"))

      assert Enum.find(result, &(&1.name == "Owner 1")).ownership_pct == 35.0
      assert Enum.find(result, &(&1.name == "Owner 2")).ownership_pct == 65.0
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

      # Justice.cz has higher base confidence (0.9) than Commercial Register
      assert Justice.calculate_confidence(company_with_ico) == 1.0
      assert Justice.calculate_confidence(company_basic) == 0.9

      assert Justice.calculate_confidence(company_with_ico) >
               Justice.calculate_confidence(company_basic)
    end

    test "validates IČO format in confidence calculation" do
      valid_ico = %{ico: "12345678", legal_form: "s.r.o."}
      invalid_ico = %{ico: "123", legal_form: "s.r.o."}

      assert Justice.calculate_confidence(valid_ico) >
               Justice.calculate_confidence(invalid_ico)
    end
  end

  describe "circuit breaker" do
    test "implements circuit breaker pattern" do
      # Reset circuit breaker
      Justice.reset_circuit_breaker()

      # Should be closed initially
      assert :ok = Justice.check_circuit_breaker()

      # Record failures to trigger circuit breaker (threshold is 5)
      Justice.record_failure()
      Justice.record_failure()
      Justice.record_failure()
      Justice.record_failure()
      Justice.record_failure()

      # Should be open after threshold failures
      assert {:error, :circuit_open} = Justice.check_circuit_breaker()

      # Reset should close it
      Justice.reset_circuit_breaker()
      assert :ok = Justice.check_circuit_breaker()
    end

    test "has higher failure threshold than Commercial Register" do
      # Justice.cz has threshold of 5 vs Commercial Register's 3
      Justice.reset_circuit_breaker()

      # 3 failures should not open circuit
      Justice.record_failure()
      Justice.record_failure()
      Justice.record_failure()
      assert :ok = Justice.check_circuit_breaker()

      # 5 failures should open circuit
      Justice.record_failure()
      Justice.record_failure()
      assert {:error, :circuit_open} = Justice.check_circuit_breaker()
    end
  end

  describe "search params building" do
    test "builds correct params for name search" do
      params = Justice.build_search_params("ACME s.r.o.", :name)

      assert {"nazev", "ACME s.r.o."} in params
      assert {"typ", "subjekt"} in params
      assert {"hledat", "Vyhledat"} in params
    end

    test "builds correct params for IČO search" do
      params = Justice.build_search_params("123 456 78", :ico)

      assert {"ico", "12345678"} in params
      assert {"typ", "subjekt"} in params
      assert {"hledat", "Vyhledat"} in params
    end
  end

  describe "result formatting" do
    test "formats search result correctly with Justice.cz source" do
      company = %{
        company_id: "123456",
        company_name: "ACME s.r.o.",
        ico: "12345678",
        legal_form: "s.r.o.",
        registration_court: "Městský soud v Praze",
        address: "Praha 1, Václavské náměstí 1",
        status: "active"
      }

      result = Justice.format_search_result(company)

      assert result.source == :czech_justice
      assert result.source_id == "123456"
      assert String.contains?(result.title, "ACME s.r.o.")
      assert String.contains?(result.title, "s.r.o.")
      assert result.data.company_id == "123456"
      assert result.data.address == "Praha 1, Václavské náměstí 1"
      # Higher base confidence for official source
      assert result.confidence >= 0.9
      assert result.confidence <= 1.0
      assert %DateTime{} = result.timestamp
      assert result.metadata.source == "Justice.cz"
    end
  end

  describe "document extraction" do
    test "extracts document info correctly" do
      html = """
      <tr class="document">
        <td class="typ-dokumentu">Výpis z obchodního rejstříku</td>
        <td>15. 3. 2024</td>
        <td class="popis">Úplný výpis</td>
        <td><a href="/dokument/12345">Stáhnout</a></td>
      </tr>
      """

      {:ok, doc} = Floki.parse_document(html)
      element = Floki.find(doc, "tr") |> List.first()
      document = Justice.extract_document_info(element)

      assert document.type == "Výpis z obchodního rejstříku"
      assert document.date == ~D[2024-03-15]
      assert document.description == "Úplný výpis"
      assert document.url == "https://or.justice.cz/dokument/12345"
    end
  end

  describe "executive extraction" do
    test "extracts executive info with appointment date" do
      html = """
      <tr>
        <td class="jmeno">Mgr. David Thoma</td>
        <td class="funkce">jednatel</td>
        <td>od 14. 3. 2016</td>
        <td class="zpusob-jednani">jedná samostatně</td>
      </tr>
      """

      {:ok, doc} = Floki.parse_document(html)
      element = Floki.find(doc, "tr") |> List.first()
      executive = Justice.extract_executive_info(element)

      assert executive.name == "Mgr. David Thoma"
      assert executive.position == "jednatel"
      assert executive.appointed_date == ~D[2016-03-14]
      assert executive.acting_alone == true
    end
  end

  describe "cache functionality" do
    test "caches details for 12 hours" do
      cache_key = "detail:test123"
      test_data = %{company_name: "Test Company"}
      timestamp = System.monotonic_time(:millisecond)

      # Insert into cache
      :ets.insert(:justice_cache, {cache_key, test_data, timestamp})

      # Should hit cache
      assert {:ok, ^test_data} = Justice.lookup_cache(cache_key)

      # Simulate old entry (older than 12 hours)
      old_timestamp = timestamp - :timer.hours(13)
      :ets.insert(:justice_cache, {cache_key, test_data, old_timestamp})

      # Should miss cache due to TTL
      assert :miss = Justice.lookup_cache(cache_key)
    end
  end
end
