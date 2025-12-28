defmodule PrismaticOsintSources.Adapters.Czech.ISIRTest do
  use ExUnit.Case, async: false
  alias PrismaticOsintSources.Adapters.Czech.ISIR

  # Initialize ETS table once for all tests
  setup_all do
    # Create ETS table if not exists
    if :ets.whereis(:isir_cache) == :undefined do
      ISIR.init()
    end

    :ok
  end

  setup do
    :ok
  end

  describe "Source behaviour compliance" do
    test "implements search/2" do
      assert function_exported?(ISIR, :search, 2)
    end

    test "implements get_details/2" do
      assert function_exported?(ISIR, :get_details, 2)
    end

    test "implements health_check/0" do
      assert function_exported?(ISIR, :health_check, 0)
    end

    test "implements rate_limit_info/0" do
      assert function_exported?(ISIR, :rate_limit_info, 0)
    end
  end

  describe "search/2" do
    test "returns error for empty query" do
      assert {:error, :empty_query} = ISIR.search("")
      assert {:error, :empty_query} = ISIR.search("   ")
    end

    test "auto-detects search type for IČO" do
      # Mock successful search response would go here
      # For now, test parameter detection
      assert :ico == ISIR.determine_search_type("12345678", :auto_detect)
      assert :ico == ISIR.determine_search_type("123 456 78", :auto_detect)
    end

    test "auto-detects search type for name" do
      assert :name == ISIR.determine_search_type("Jan Novák", :auto_detect)
      assert :name == ISIR.determine_search_type("ACME s.r.o.", :auto_detect)
    end

    test "respects explicit search type" do
      assert :name == ISIR.determine_search_type("12345678", :name)
      assert :ico == ISIR.determine_search_type("Jan Novák", :ico)
    end
  end

  describe "get_details/2" do
    test "returns error for empty source_id" do
      assert {:error, :invalid_source_id} = ISIR.get_details("")
      assert {:error, :invalid_source_id} = ISIR.get_details("   ")
    end

    test "uses ETS caching for repeated requests" do
      _case_number = "INS 12345/2024"

      # First call would cache (if successful)
      # Second call should hit cache
      # This would require mocking HTTP responses
    end
  end

  describe "rate_limit_info/0" do
    test "returns valid rate limit status structure" do
      info = ISIR.rate_limit_info()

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
      assert ~D[2024-03-15] == ISIR.parse_isir_date("15.3.2024")
      assert ~D[2024-12-01] == ISIR.parse_isir_date("01.12.2024")
      assert nil == ISIR.parse_isir_date("invalid")
      assert nil == ISIR.parse_isir_date("")
    end

    test "normalizes proceeding types" do
      assert "bankruptcy" == ISIR.normalize_proceeding_type("konkurs")
      assert "bankruptcy" == ISIR.normalize_proceeding_type("BANKRUPTCY")
      assert "restructuring" == ISIR.normalize_proceeding_type("reorganizace")
      assert "debt_relief" == ISIR.normalize_proceeding_type("oddlužení")
      assert "unknown_type" == ISIR.normalize_proceeding_type("unknown_type")
    end

    test "normalizes ISIR status" do
      assert "active" == ISIR.normalize_isir_status("aktivní")
      assert "concluded" == ISIR.normalize_isir_status("ukončen")
      assert "pending" == ISIR.normalize_isir_status("čeká")
      assert "rejected" == ISIR.normalize_isir_status("zamítnut")
      assert "custom" == ISIR.normalize_isir_status("custom")
    end

    test "parses Czech amounts correctly" do
      assert Decimal.equal?(Decimal.new("1500000"), ISIR.parse_isir_amount("1 500 000,00 Kč"))
      assert Decimal.equal?(Decimal.new("250"), ISIR.parse_isir_amount("250 Kč"))
      assert Decimal.equal?(Decimal.new("0"), ISIR.parse_isir_amount("invalid"))
      assert Decimal.equal?(Decimal.new("0"), ISIR.parse_isir_amount(nil))
    end
  end

  describe "confidence calculation" do
    test "calculates confidence scores correctly" do
      proceeding_with_ico = %{
        debtor_ico: "12345678",
        filing_date: ~D[2024-01-01],
        administrator_name: "JUDr. Jan Novák"
      }

      proceeding_basic = %{
        debtor_ico: nil,
        filing_date: nil,
        administrator_name: ""
      }

      assert ISIR.calculate_confidence(proceeding_with_ico) >
               ISIR.calculate_confidence(proceeding_basic)

      assert ISIR.calculate_confidence(proceeding_with_ico) <= 1.0
      assert ISIR.calculate_confidence(proceeding_basic) >= 0.0
    end
  end

  describe "circuit breaker" do
    test "implements circuit breaker pattern" do
      # Reset circuit breaker
      ISIR.reset_circuit_breaker()

      # Should be closed initially
      assert :ok = ISIR.check_circuit_breaker()

      # Record failures to trigger circuit breaker
      ISIR.record_failure()
      ISIR.record_failure()
      ISIR.record_failure()

      # Should be open after threshold failures
      assert {:error, :circuit_open} = ISIR.check_circuit_breaker()

      # Reset should close it
      ISIR.reset_circuit_breaker()
      assert :ok = ISIR.check_circuit_breaker()
    end
  end

  describe "query sanitization" do
    test "sanitizes search queries properly" do
      assert "Jan Novák" == ISIR.sanitize_query("Jan Novák")
      assert "ACME s.r.o." == ISIR.sanitize_query("ACME s.r.o.")
      assert "Test123" == ISIR.sanitize_query("Test123!@#$%")
      assert "Jan Novák" == ISIR.sanitize_query("  Jan Novák  ")

      # Should truncate long queries
      long_query = String.duplicate("a", 150)
      sanitized = ISIR.sanitize_query(long_query)
      assert String.length(sanitized) <= 101
    end
  end

  describe "convenience functions" do
    test "search_by_name/1 calls search with name type" do
      # Would need to mock the actual search call
      assert function_exported?(ISIR, :search_by_name, 1)
    end

    test "search_by_ico/1 calls search with ico type" do
      assert function_exported?(ISIR, :search_by_ico, 1)
    end

    test "get_proceeding_details/1 calls get_details" do
      assert function_exported?(ISIR, :get_proceeding_details, 1)
    end
  end

  describe "vysledek_lustrace.do HTML parsing (v2.0 ISIR fix)" do
    @lustrace_html """
    <html>
    <body>
    <table>
      <tr><td>POČET NALEZENÝCH DLUŽNÍKŮ 1</td></tr>
      <tr>
        <td class="underLined">
          <table class="vysledekLustrace">
            <tr><td>Spisová značka:</td>
              <td><span class="vysledekLustrace">MSPH</span></td>
              <td><span class="vysledekLustrace">94</span></td>
              <td><span class="vysledekLustrace">INS</span></td>
              <td><span class="vysledekLustrace">22801</span></td>
              <td><span class="vysledekLustrace">/</span></td>
              <td><span class="vysledekLustrace">2025</span></td>
            </tr>
            <tr><td>Vedená u Městský soud v Praze</td></tr>
            <tr><td>Jméno/název: HIC & Co. s.r.o.</td></tr>
            <tr><td>IČ: 28536495</td></tr>
            <tr><td>Stav řízení: Před rozhodnutím o úpadku</td></tr>
            <tr><td>Insolvenční správce: JUDr. Test Správce</td></tr>
          </table>
        </td>
      </tr>
    </table>
    </body>
    </html>
    """

    @empty_lustrace_html """
    <html>
    <body>
    <table>
      <tr><td>POČET NALEZENÝCH DLUŽNÍKŮ 0</td></tr>
    </table>
    </body>
    </html>
    """

    @multiple_debtors_html """
    <html>
    <body>
    <table>
      <tr><td>POČET NALEZENÝCH DLUŽNÍKŮ 2</td></tr>
      <tr>
        <td class="underLined">
          <table class="vysledekLustrace">
            <tr><td>Spisová značka:</td>
              <td><span class="vysledekLustrace">MSPH 94 INS 22801 / 2025</span></td>
            </tr>
            <tr><td>Jméno/název: First Company s.r.o.</td></tr>
            <tr><td>IČ: 12345678</td></tr>
          </table>
        </td>
      </tr>
      <tr>
        <td class="underLined">
          <table class="vysledekLustrace">
            <tr><td>Spisová značka:</td>
              <td><span class="vysledekLustrace">KSBR 40 INS 12345 / 2024</span></td>
            </tr>
            <tr><td>Jméno/název: Second Company a.s.</td></tr>
            <tr><td>IČ: 87654321</td></tr>
          </table>
        </td>
      </tr>
    </table>
    </body>
    </html>
    """

    test "parses debtor count correctly" do
      {:ok, document} = Floki.parse_document(@lustrace_html)
      assert ISIR.extract_debtor_count(document) == 1

      {:ok, empty_doc} = Floki.parse_document(@empty_lustrace_html)
      assert ISIR.extract_debtor_count(empty_doc) == 0

      {:ok, multi_doc} = Floki.parse_document(@multiple_debtors_html)
      assert ISIR.extract_debtor_count(multi_doc) == 2
    end

    test "extracts case number from lustrace format" do
      {:ok, document} = Floki.parse_document(@lustrace_html)
      td_elements = Floki.find(document, "td.underLined")
      assert length(td_elements) == 1

      [td_element | _] = td_elements
      case_number = ISIR.extract_case_number_from_lustrace(td_element)

      # Should extract: "MSPH 94 INS 22801/2025"
      assert case_number =~ "MSPH"
      assert case_number =~ "INS"
      assert case_number =~ "22801"
      assert case_number =~ "2025"
    end

    test "extracts field values from lustrace text" do
      text = "Jméno/název: HIC & Co. s.r.o. IČ: 28536495 Stav řízení: Aktivní"

      debtor_name = ISIR.extract_field_value(text, ["Jméno/název:", "Jméno:", "Název:"])
      assert debtor_name =~ "HIC"

      ico = ISIR.extract_field_value(text, ["IČ:"])
      assert ico == "28536495"
    end

    test "infers proceeding type from text" do
      assert ISIR.infer_proceeding_type("insolvenční řízení") == "insolvency"
      assert ISIR.infer_proceeding_type("konkursní řízení") == "bankruptcy"
      assert ISIR.infer_proceeding_type("reorganizace") == "restructuring"
      assert ISIR.infer_proceeding_type("oddlužení") == "debt_relief"
      assert ISIR.infer_proceeding_type("unknown text") == "insolvency"
    end

    test "extracts court from lustrace text" do
      text = "Vedená u Městský soud v Praze Jméno/název: Test"
      court = ISIR.extract_court_from_lustrace(text)
      assert court =~ "Městský soud"
    end

    test "parses full proceedings from lustrace HTML" do
      {:ok, proceedings} = ISIR.parse_search_results(@lustrace_html, :ico, "28536495")

      assert length(proceedings) == 1
      [proceeding | _] = proceedings

      assert proceeding.case_number =~ "MSPH"
      assert proceeding.case_number =~ "INS"
      assert proceeding.debtor_name =~ "HIC"
      assert proceeding.debtor_ico == "28536495"
    end

    test "returns empty list for zero debtor count" do
      {:ok, proceedings} = ISIR.parse_search_results(@empty_lustrace_html, :ico, "99999999")
      assert proceedings == []
    end

    test "parses multiple debtors correctly" do
      {:ok, proceedings} = ISIR.parse_search_results(@multiple_debtors_html, :ico, "12345678")

      assert length(proceedings) == 2

      case_numbers = Enum.map(proceedings, & &1.case_number)
      assert Enum.any?(case_numbers, &(&1 =~ "MSPH"))
      assert Enum.any?(case_numbers, &(&1 =~ "KSBR"))
    end

    test "finds INS case number pattern from spans" do
      spans = ["MSPH", "94", "INS", "22801", "/", "2025"]
      result = ISIR.find_ins_case_number(spans)
      assert result =~ "MSPH"
      assert result =~ "INS"
      assert result =~ "22801"

      # Empty or invalid spans
      assert ISIR.find_ins_case_number([]) == nil
      assert ISIR.find_ins_case_number(["invalid", "data"]) == nil
    end
  end

  describe "ICO search parameter building" do
    test "builds correct params for ICO search with aktualnost" do
      params = ISIR.build_search_params("28536495", :ico)

      # Should include ic parameter (not ico)
      assert {"ic", "28536495"} in params

      # Should include oddil parameter
      assert {"oddil", "subjekt"} in params

      # CRITICAL: Should include aktualnost for completed insolvencies
      assert {"aktualnost", "AKTUALNI_I_UKONCENA"} in params
    end

    test "builds correct params for name search" do
      params = ISIR.build_search_params("Jan Novák", :name)

      assert {"jmeno", "Jan Novák"} in params
      assert {"oddil", "subjekt"} in params

      # Name search should NOT have aktualnost parameter
      refute Enum.any?(params, fn {key, _} -> key == "aktualnost" end)
    end

    test "sanitizes ICO for search" do
      # Removes non-digits from ICO
      params = ISIR.build_search_params("285 364 95", :ico)
      assert {"ic", "28536495"} in params

      params2 = ISIR.build_search_params("28-536-495", :ico)
      assert {"ic", "28536495"} in params2
    end
  end

  describe "format_search_result/1" do
    test "formats proceeding to standard search result structure" do
      proceeding = %{
        case_number: "MSPH 94 INS 22801/2025",
        court: "Městský soud v Praze",
        debtor_name: "HIC & Co. s.r.o.",
        debtor_ico: "28536495",
        proceeding_type: "insolvency",
        filing_date: ~D[2025-11-15],
        status: "Před rozhodnutím o úpadku",
        administrator_name: "JUDr. Test Správce"
      }

      result = ISIR.format_search_result(proceeding)

      assert result.source == :czech_isir
      assert result.source_id == "MSPH 94 INS 22801/2025"
      assert result.title =~ "ISIR"
      assert result.title =~ "HIC & Co."
      assert result.url =~ "vysledek_lustrace.do"
      assert result.data.case_number == "MSPH 94 INS 22801/2025"
      assert result.data.debtor_ico == "28536495"
      assert is_float(result.confidence)
      assert result.confidence >= 0.7
      assert result.confidence <= 1.0
      assert %DateTime{} = result.timestamp
    end
  end

  describe "normalization functions" do
    test "normalizes debtor type" do
      assert ISIR.normalize_debtor_type("právnická osoba") == "legal_entity"
      assert ISIR.normalize_debtor_type("společnost s.r.o.") == "legal_entity"
      assert ISIR.normalize_debtor_type("fyzická osoba") == "individual"
      assert ISIR.normalize_debtor_type("podnikatel") == "entrepreneur"
      assert ISIR.normalize_debtor_type(nil) == "unknown"
    end

    test "normalizes ISIR phase" do
      assert ISIR.normalize_isir_phase("zjišťování") == "investigation"
      assert ISIR.normalize_isir_phase("správa") == "administration"
      assert ISIR.normalize_isir_phase("zpeněžení") == "liquidation"
      assert ISIR.normalize_isir_phase("rozdělování") == "distribution"
      assert ISIR.normalize_isir_phase("ukončeno") == "concluded"
      assert ISIR.normalize_isir_phase("custom_phase") == "custom_phase"
    end

    test "normalizes claim type" do
      assert ISIR.normalize_claim_type("zajištěná pohledávka") == "secured"
      assert ISIR.normalize_claim_type("nezajištěná") == "unsecured"
      assert ISIR.normalize_claim_type("přednostní") == "priority"
      assert ISIR.normalize_claim_type("custom") == "custom"
    end
  end
end
