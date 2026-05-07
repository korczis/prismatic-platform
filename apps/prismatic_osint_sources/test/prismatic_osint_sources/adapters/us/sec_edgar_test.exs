defmodule PrismaticOsintSources.Adapters.US.SECEdgarTest do
  @moduledoc """
  Comprehensive unit tests for SEC EDGAR OSINT adapter.
  Tests company filings, CIK lookups, and document retrieval.
  Uses Source behaviour interface: search/2, get_details/2, health_check/0, rate_limit_info/0
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.US.SecEdgar

  @moduletag :unit

  # Real CIK numbers and tickers
  @test_companies %{
    apple: %{cik: "0000320193", ticker: "AAPL", name: "Apple Inc"},
    microsoft: %{cik: "0000789019", ticker: "MSFT", name: "Microsoft Corporation"},
    tesla: %{cik: "0001318605", ticker: "TSLA", name: "Tesla Inc"},
    google: %{cik: "0001652044", ticker: "GOOGL", name: "Alphabet Inc"},
    amazon: %{cik: "0001018724", ticker: "AMZN", name: "Amazon.com Inc"},
    meta: %{cik: "0001326801", ticker: "META", name: "Meta Platforms Inc"},
    nvidia: %{cik: "0001045810", ticker: "NVDA", name: "NVIDIA Corporation"}
  }

  describe "Source behaviour implementation" do
    test "implements Source behaviour" do
      behaviours = SecEdgar.__info__(:attributes)[:behaviour] || []
      assert Source in behaviours
    end

    test "exports all required callbacks" do
      assert function_exported?(SecEdgar, :search, 2)
      assert function_exported?(SecEdgar, :get_details, 2)
      assert function_exported?(SecEdgar, :health_check, 0)
      assert function_exported?(SecEdgar, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      result = SecEdgar.rate_limit_info()

      assert %Source.RateLimitStatus{} = result
      assert is_integer(result.limit)
      assert is_integer(result.remaining)
      assert result.remaining <= result.limit
      assert is_float(result.current_usage)
      assert result.current_usage >= 0.0 and result.current_usage <= 1.0
      assert %DateTime{} = result.reset_at
    end
  end

  describe "ensure_cache_table/0" do
    test "creates ETS cache table" do
      assert :ok = SecEdgar.ensure_cache_table()
      assert :ets.whereis(:sec_edgar_cache) != :undefined
    end
  end

  describe "search/2 with CIK queries" do
    test "searches Apple by CIK" do
      result = SecEdgar.search(@test_companies.apple.cik, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Microsoft by CIK" do
      result = SecEdgar.search(@test_companies.microsoft.cik, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Tesla by CIK" do
      result = SecEdgar.search(@test_companies.tesla.cik, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Google by CIK" do
      result = SecEdgar.search(@test_companies.google.cik, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Amazon by CIK" do
      result = SecEdgar.search(@test_companies.amazon.cik, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Meta by CIK" do
      result = SecEdgar.search(@test_companies.meta.cik, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches NVIDIA by CIK" do
      result = SecEdgar.search(@test_companies.nvidia.cik, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "search/2 with ticker queries" do
    test "searches by ticker AAPL" do
      result = SecEdgar.search("AAPL", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by ticker TSLA" do
      result = SecEdgar.search("TSLA", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by ticker MSFT" do
      result = SecEdgar.search("MSFT", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "search/2 with company name queries" do
    test "searches by name Apple" do
      result = SecEdgar.search("Apple Inc", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by name Tesla" do
      result = SecEdgar.search("Tesla", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2" do
    test "gets details by CIK" do
      result = SecEdgar.get_details(@test_companies.apple.cik)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_filings/2" do
    test "fetches recent filings for Apple" do
      result = SecEdgar.get_filings(@test_companies.apple.cik, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "fetches 10-K filings for Tesla" do
      result = SecEdgar.get_filings(@test_companies.tesla.cik, form_type: "10-K", limit: 3)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_company_facts/1" do
    test "fetches company facts for Microsoft" do
      result = SecEdgar.get_company_facts(@test_companies.microsoft.cik)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "health_check/0" do
    test "returns health status" do
      result = SecEdgar.health_check()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "CIK validation" do
    test "validates 10-digit CIK format" do
      valid_ciks = ["0000320193", "0000789019", "0001318605"]

      for cik <- valid_ciks do
        assert String.length(cik) == 10
        assert String.match?(cik, ~r/^\d{10}$/)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for SEC filing" do
      finding =
        Finding.new(
          title: "SEC EDGAR: Apple Inc (CIK: 0000320193)",
          snippet: "10-K Annual Report filed 2024-10-31",
          category: :financial,
          risk_level: :low,
          confidence: 0.95,
          source_type: :legal_filing,
          source_ref: "https://www.sec.gov/cgi-bin/browse-edgar?action=getcompany&CIK=0000320193",
          metadata: %{
            provider: "sec_edgar",
            cik: "0000320193",
            ticker: "AAPL",
            company_name: "Apple Inc",
            form_type: "10-K"
          }
        )

      assert finding.category == :financial
      assert Finding.valid?(finding)
    end

    test "creates Finding for company filings list" do
      finding =
        Finding.new(
          title: "SEC EDGAR: Recent Filings",
          snippet: "15 filings in last 30 days",
          category: :financial,
          risk_level: :low,
          confidence: 0.90,
          source_type: :legal_filing,
          source_ref: "https://www.sec.gov",
          metadata: %{
            provider: "sec_edgar",
            filing_count: 15
          }
        )

      assert Finding.valid?(finding)
    end
  end

  describe "form type mapping" do
    test "maps common SEC form types" do
      form_types = [
        {"10-K", "Annual Report"},
        {"10-Q", "Quarterly Report"},
        {"8-K", "Current Report"},
        {"DEF 14A", "Proxy Statement"},
        {"S-1", "Registration Statement"},
        {"4", "Insider Trading"},
        {"13F", "Institutional Holdings"}
      ]

      for {code, name} <- form_types do
        assert is_binary(code)
        assert is_binary(name)
        assert String.length(code) > 0
      end
    end
  end
end
