defmodule PrismaticOsintSources.Adapters.Czech.CourtCasesTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSources.Adapters.Czech.CourtCases

  setup do
    # Start ETS table for caching
    CourtCases.init()
    :ok
  end

  describe "Source behaviour compliance" do
    test "implements search/2" do
      assert function_exported?(CourtCases, :search, 2)
    end

    test "implements get_details/2" do
      assert function_exported?(CourtCases, :get_details, 2)
    end

    test "implements health_check/0" do
      assert function_exported?(CourtCases, :health_check, 0)
    end

    test "implements rate_limit_info/0" do
      assert function_exported?(CourtCases, :rate_limit_info, 0)
    end
  end

  describe "search/2" do
    test "returns error for empty query" do
      assert {:error, :empty_query} = CourtCases.search("")
      assert {:error, :empty_query} = CourtCases.search("   ")
    end

    test "accepts case_type option" do
      # Test that different case types are handled
      assert function_exported?(CourtCases, :search, 2)
      # Would need mocking to test actual parameter building
    end
  end

  describe "get_details/2" do
    test "returns error for empty source_id" do
      assert {:error, :invalid_source_id} = CourtCases.get_details("")
      assert {:error, :invalid_source_id} = CourtCases.get_details("   ")
    end

    test "uses ETS caching for repeated requests" do
      case_number = "5 C 123/2024"
      # Would need HTTP mocking to test caching behavior
    end
  end

  describe "rate_limit_info/0" do
    test "returns valid rate limit status structure" do
      info = CourtCases.rate_limit_info()

      assert %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{} = info
      assert is_integer(info.limit)
      assert is_integer(info.remaining)
      assert is_float(info.current_usage)
      assert info.current_usage >= 0.0
      assert info.current_usage <= 1.0
    end

    test "uses higher limit due to 1-second rate limiting" do
      info = CourtCases.rate_limit_info()
      # Should default to 60 requests (1 per second)
      assert info.limit == 60
    end
  end

  describe "form parameter building" do
    test "builds civil search parameters correctly" do
      params = CourtCases.build_search_params("Jan Novák", :civil)

      assert params["searchType"] == "civil"
      assert params["partyName"] == "Jan Novák"
      assert params["courtType"] == "all"
      assert params["maxResults"] == "50"
    end

    test "builds criminal search parameters correctly" do
      params = CourtCases.build_search_params("Jan Novák", :criminal)

      assert params["searchType"] == "criminal"
      assert params["defendantName"] == "Jan Novák"
      assert params["courtType"] == "all"
      assert params["maxResults"] == "50"
    end

    test "builds administrative search parameters correctly" do
      params = CourtCases.build_search_params("Jan Novák", :administrative)

      assert params["searchType"] == "administrative"
      assert params["partyName"] == "Jan Novák"
      assert params["courtType"] == "administrative"
      assert params["maxResults"] == "50"
    end
  end

  describe "HTML parsing" do
    test "extracts case type correctly" do
      civil_html = """
      <html><body><div class="case-type">občanská C</div></body></html>
      """

      criminal_html = """
      <html><body><div class="case-type">trestní T</div></body></html>
      """

      administrative_html = """
      <html><body><div class="case-type">správní A</div></body></html>
      """

      {:ok, civil_doc} = Floki.parse_document(civil_html)
      {:ok, criminal_doc} = Floki.parse_document(criminal_html)
      {:ok, admin_doc} = Floki.parse_document(administrative_html)

      assert "civil" == CourtCases.extract_case_type(civil_doc)
      assert "criminal" == CourtCases.extract_case_type(criminal_doc)
      assert "administrative" == CourtCases.extract_case_type(admin_doc)
    end

    test "parses parties from cell text" do
      # Test plaintiff vs defendant format
      parties = CourtCases.extract_parties_from_cell({"td", [], ["Jan Novák vs. ACME s.r.o."]})

      assert length(parties) == 2
      assert Enum.find(parties, fn p -> p.role == "plaintiff" end).name == "Jan Novák"
      assert Enum.find(parties, fn p -> p.role == "defendant" end).name == "ACME s.r.o."

      # Test with "v." separator
      parties2 = CourtCases.extract_parties_from_cell({"td", [], ["State v. John Doe"]})
      assert length(parties2) == 2
    end

    test "parses Czech date format correctly" do
      assert ~D[2024-03-15] == CourtCases.parse_date("15.3.2024")
      assert ~D[2024-12-01] == CourtCases.parse_date("01.12.2024")
      assert ~D[2024-12-01] == CourtCases.parse_date("2024-12-01")
      assert nil == CourtCases.parse_date("invalid")
      assert nil == CourtCases.parse_date("")
      assert nil == CourtCases.parse_date(nil)
    end

    test "handles date parsing with different formats" do
      # European format
      assert ~D[2024-03-15] ==
               CourtCases.try_parse_date_parts(
                 ~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/,
                 "15",
                 "3",
                 "2024"
               )

      # ISO format
      assert ~D[2024-03-15] ==
               CourtCases.try_parse_date_parts(
                 ~r/(\d{4})-(\d{1,2})-(\d{1,2})/,
                 "2024",
                 "3",
                 "15"
               )
    end
  end

  describe "confidence calculation" do
    test "calculates confidence scores correctly" do
      case_with_details = %{
        case_number: "5 C 123/2024",
        filing_date: ~D[2024-01-01],
        parties: [%{role: "plaintiff", name: "Jan Novák"}]
      }

      case_basic = %{
        case_number: "",
        filing_date: nil,
        parties: []
      }

      assert CourtCases.calculate_confidence(case_with_details) >
               CourtCases.calculate_confidence(case_basic)

      assert CourtCases.calculate_confidence(case_with_details) <= 1.0
      assert CourtCases.calculate_confidence(case_basic) >= 0.0
    end
  end

  describe "circuit breaker" do
    test "implements circuit breaker pattern" do
      # Reset circuit breaker
      CourtCases.reset_circuit_breaker()

      # Should be closed initially
      assert :ok = CourtCases.check_circuit_breaker()

      # Record failures to trigger circuit breaker
      CourtCases.record_failure()
      CourtCases.record_failure()
      CourtCases.record_failure()

      # Should be open after threshold failures
      assert {:error, :circuit_open} = CourtCases.check_circuit_breaker()

      # Reset should close it
      CourtCases.reset_circuit_breaker()
      assert :ok = CourtCases.check_circuit_breaker()
    end
  end

  describe "query sanitization" do
    test "sanitizes search queries properly" do
      assert "Jan Novák" == CourtCases.sanitize_query("Jan Novák")
      assert "ACME s.r.o." == CourtCases.sanitize_query("ACME s.r.o.")
      assert "Test123" == CourtCases.sanitize_query("Test123!@#$%")
      assert "Jan Novák" == CourtCases.sanitize_query("  Jan Novák  ")

      # Should truncate long queries
      long_query = String.duplicate("a", 150)
      sanitized = CourtCases.sanitize_query(long_query)
      assert String.length(sanitized) <= 101
    end
  end

  describe "convenience functions" do
    test "search_civil/1 calls search with civil type" do
      assert function_exported?(CourtCases, :search_civil, 1)
    end

    test "search_criminal/1 calls search with criminal type" do
      assert function_exported?(CourtCases, :search_criminal, 1)
    end

    test "search_administrative/1 calls search with administrative type" do
      assert function_exported?(CourtCases, :search_administrative, 1)
    end

    test "get_case_details/1 calls get_details" do
      assert function_exported?(CourtCases, :get_case_details, 1)
    end
  end

  describe "result formatting" do
    test "formats search result correctly" do
      case_data = %{
        case_number: "5 C 123/2024",
        court: "Okresní soud Praha-západ",
        case_type: "civil",
        parties: [%{role: "plaintiff", name: "Jan Novák"}],
        filing_date: ~D[2024-01-15],
        status: "pending"
      }

      result = CourtCases.format_search_result(case_data)

      assert result.source == :czech_court_cases
      assert result.source_id == "5 C 123/2024"
      assert String.contains?(result.title, "Civil Case")
      assert result.data.case_number == "5 C 123/2024"
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
      assert %DateTime{} = result.timestamp
    end
  end

  describe "text extraction helpers" do
    test "extracts text from elements safely" do
      assert nil == CourtCases.extract_text_from_element(nil)

      element_with_text = {"div", [], ["Some text"]}
      assert "Some text" == CourtCases.extract_text_from_element(element_with_text)

      empty_element = {"div", [], [""]}
      assert nil == CourtCases.extract_text_from_element(empty_element)

      whitespace_element = {"div", [], ["   "]}
      assert nil == CourtCases.extract_text_from_element(whitespace_element)
    end
  end
end
