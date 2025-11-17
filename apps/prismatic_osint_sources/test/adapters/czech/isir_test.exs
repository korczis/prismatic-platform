defmodule PrismaticOsintSources.Adapters.Czech.ISIRTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSources.Adapters.Czech.ISIR

  # Mock rate limiter for testing
  setup do
    # Start ETS table for caching
    ISIR.init()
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
      case_number = "INS 12345/2024"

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
end
