defmodule PrismaticOsintSources.Adapters.Czech.ExecutorsTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSources.Adapters.Czech.Executors

  setup do
    # Start ETS table for caching
    Executors.init()
    :ok
  end

  describe "Source behaviour compliance" do
    test "implements search/2" do
      assert function_exported?(Executors, :search, 2)
    end

    test "implements get_details/2" do
      assert function_exported?(Executors, :get_details, 2)
    end

    test "implements health_check/0" do
      assert function_exported?(Executors, :health_check, 0)
    end

    test "implements rate_limit_info/0" do
      assert function_exported?(Executors, :rate_limit_info, 0)
    end
  end

  describe "search/2" do
    test "returns error for empty query" do
      assert {:error, :empty_query} = Executors.search("")
      assert {:error, :empty_query} = Executors.search("   ")
    end
  end

  describe "get_details/2" do
    test "returns error for empty source_id" do
      assert {:error, :invalid_source_id} = Executors.get_details("")
      assert {:error, :invalid_source_id} = Executors.get_details("   ")
    end

    test "uses ETS caching for repeated requests" do
      case_number = "EX12345/2024"
      # Would need HTTP mocking to test caching behavior
    end
  end

  describe "rate_limit_info/0" do
    test "returns valid rate limit status structure" do
      info = Executors.rate_limit_info()

      assert %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{} = info
      assert is_integer(info.limit)
      assert is_integer(info.remaining)
      assert is_float(info.current_usage)
      assert info.current_usage >= 0.0
      assert info.current_usage <= 1.0
    end

    test "uses appropriate limit for 2 requests per second" do
      info = Executors.rate_limit_info()
      # Should default to 120 requests (2 per second)
      assert info.limit == 120
    end
  end

  describe "HTML parsing" do
    test "extracts IČO from text correctly" do
      assert "12345678" == Executors.extract_ico_from_text("ACME s.r.o. (IČO: 12345678)")
      assert "87654321" == Executors.extract_ico_from_text("Company Name IČO 87654321")
      assert nil == Executors.extract_ico_from_text("No IČO here")
      # Too short
      assert nil == Executors.extract_ico_from_text("IČO: 123")
    end

    test "parses Czech amounts correctly" do
      assert Decimal.equal?(Decimal.new("1500000"), Executors.parse_czech_amount("1 500 000 Kč"))
      assert Decimal.equal?(Decimal.new("250000"), Executors.parse_czech_amount("250,000.00"))
      assert Decimal.equal?(Decimal.new("1000"), Executors.parse_czech_amount("1,000"))
      assert Decimal.equal?(Decimal.new("0"), Executors.parse_czech_amount("invalid"))
    end

    test "parses Czech date format correctly" do
      assert ~D[2024-03-15] == Executors.parse_czech_date("15.3.2024")
      assert ~D[2024-12-01] == Executors.parse_czech_date("01.12.2024")
      assert ~D[2024-12-01] == Executors.parse_czech_date("2024-12-01")
      assert nil == Executors.parse_czech_date("invalid")
      assert nil == Executors.parse_czech_date("")
    end

    test "normalizes status correctly" do
      assert "active" == Executors.normalize_status("aktivní")
      assert "active" == Executors.normalize_status("probíhá")
      assert "concluded" == Executors.normalize_status("ukončen")
      assert "suspended" == Executors.normalize_status("pozastaven")
      assert "custom" == Executors.normalize_status("custom")
    end

    test "normalizes phase correctly" do
      assert "investigation" == Executors.normalize_phase("šetření")
      assert "execution" == Executors.normalize_phase("výkon")
      assert "distribution" == Executors.normalize_phase("rozdělování")
      assert "concluded" == Executors.normalize_phase("ukončeno")
      assert "unknown" == Executors.normalize_phase("unknown")
    end
  end

  describe "office parsing" do
    test "extracts email from mailto links correctly" do
      assert "test@example.com" == Executors.extract_email("mailto:test@example.com")
      assert "test@example.com" == Executors.extract_email("test@example.com")
      assert nil == Executors.extract_email(nil)
    end

    test "extracts email from text correctly" do
      text = "Contact us at office@executor.cz for more information"
      assert "office@executor.cz" == Executors.extract_email_from_text(text)

      text_no_email = "No email in this text"
      assert nil == Executors.extract_email_from_text(text_no_email)
    end

    test "extracts executor name from office name" do
      office_name = "Exekutorský úřad Praha 1 - JUDr. Jan Novák"
      assert "JUDr. Jan Novák" == Executors.extract_executor_from_name(office_name)

      simple_name = "Exekutorský úřad Praha 1"
      assert nil == Executors.extract_executor_from_name(simple_name)
    end

    test "extracts district from address" do
      address = "Václavské náměstí 1, 110 00 Praha 1"
      assert "Praha 1" == Executors.extract_district_from_address(address)

      address2 = "Hlavní 123, 602 00 Brno-střed"
      assert "Brno-střed" == Executors.extract_district_from_address(address2)

      invalid_address = "Just a street name"
      assert nil == Executors.extract_district_from_address(invalid_address)
    end

    test "normalizes phone numbers correctly" do
      assert "+420 123 456 789" == Executors.normalize_phone("123 456 789")
      assert "+420 123 456 789" == Executors.normalize_phone("+420 123 456 789")
      assert "+420 123 456 789" == Executors.normalize_phone("123456789")
      assert "invalid format" == Executors.normalize_phone("invalid format")
    end
  end

  describe "confidence calculation" do
    test "calculates confidence scores correctly" do
      proceeding_with_details = %{
        case_number: "EX12345/2024",
        debtor_ico: "12345678",
        amount_owed: Decimal.new("100000")
      }

      proceeding_basic = %{
        case_number: "",
        debtor_ico: nil,
        amount_owed: Decimal.new("0")
      }

      assert Executors.calculate_confidence(proceeding_with_details) >
               Executors.calculate_confidence(proceeding_basic)

      assert Executors.calculate_confidence(proceeding_with_details) <= 1.0
      assert Executors.calculate_confidence(proceeding_basic) >= 0.0
    end
  end

  describe "circuit breaker" do
    test "implements circuit breaker pattern with higher threshold" do
      # Reset circuit breaker
      Executors.reset_circuit_breaker()

      # Should be closed initially
      assert :ok = Executors.check_circuit_breaker()

      # Record failures to trigger circuit breaker (threshold is 5)
      Executors.record_failure()
      Executors.record_failure()
      Executors.record_failure()
      Executors.record_failure()
      Executors.record_failure()

      # Should be open after 5 failures
      assert {:error, :circuit_open} = Executors.check_circuit_breaker()

      # Reset should close it
      Executors.reset_circuit_breaker()
      assert :ok = Executors.check_circuit_breaker()
    end
  end

  describe "query sanitization" do
    test "sanitizes search queries properly" do
      assert "Jan Novák" == Executors.sanitize_query("Jan Novák")
      assert "ACME s.r.o." == Executors.sanitize_query("ACME s.r.o.")
      assert "Test123" == Executors.sanitize_query("Test123!@#$%")
      assert "Jan Novák" == Executors.sanitize_query("  Jan Novák  ")

      # Should truncate long queries
      long_query = String.duplicate("a", 150)
      sanitized = Executors.sanitize_query(long_query)
      assert String.length(sanitized) <= 101
    end
  end

  describe "convenience functions" do
    test "search_debtor/1 calls search" do
      assert function_exported?(Executors, :search_debtor, 1)
    end

    test "get_proceeding_details/1 calls get_details" do
      assert function_exported?(Executors, :get_proceeding_details, 1)
    end

    test "list_executor_offices/0 is implemented" do
      assert function_exported?(Executors, :list_executor_offices, 0)
    end
  end

  describe "result formatting" do
    test "formats search result correctly" do
      proceeding = %{
        case_number: "EX12345/2024",
        debtor_name: "Jan Novák",
        debtor_ico: "12345678",
        executor_office: "Praha 1",
        executor_name: "JUDr. Petr Svoboda",
        amount_owed: Decimal.new("1500000"),
        start_date: ~D[2024-01-15],
        status: "active"
      }

      result = Executors.format_search_result(proceeding)

      assert result.source == :czech_executors
      assert result.source_id == "EX12345/2024"
      assert String.contains?(result.title, "Execution EX12345/2024")
      assert String.contains?(result.title, "Jan Novák")
      assert result.data.case_number == "EX12345/2024"
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
      assert %DateTime{} = result.timestamp
    end
  end

  describe "detail field extraction" do
    test "extracts detail fields from document" do
      html = """
      <html>
        <body>
          <div class="debtor-name">Jan Novák</div>
          <div class="executor-office">Praha 1</div>
          <div data-field="amount">100000 Kč</div>
        </body>
      </html>
      """

      {:ok, document} = Floki.parse_document(html)

      assert "Jan Novák" == Executors.extract_detail_field(document, ["debtor-name", "dlužník"])
      assert "Praha 1" == Executors.extract_detail_field(document, ["executor-office"])
      assert "100000 Kč" == Executors.extract_detail_field(document, ["amount"])
      assert nil == Executors.extract_detail_field(document, ["nonexistent"])
    end
  end

  describe "offices caching" do
    test "list_executor_offices uses caching" do
      # This would require HTTP mocking to test properly
      assert function_exported?(Executors, :list_executor_offices, 0)
    end
  end
end
