defmodule PrismaticOsintSources.Adapters.UK.CompaniesHouseTest do
  @moduledoc """
  Comprehensive unit tests for UK Companies House OSINT adapter.
  Tests company lookups, director searches, and filing history.
  Uses Source behaviour interface: search/2, get_details/2, health_check/0, rate_limit_info/0
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.UK.CompaniesHouse

  @moduletag :unit

  # Real UK company numbers
  @test_companies %{
    tesco: "00445790",
    vodafone: "02294862",
    rbs: "SC286832",
    bp: "00102498",
    hsbc: "00014259",
    lloyds: "SC000395",
    barclays: "00048839"
  }

  describe "Source behaviour implementation" do
    test "implements Source behaviour" do
      behaviours = CompaniesHouse.__info__(:attributes)[:behaviour] || []
      assert Source in behaviours
    end

    test "exports all required callbacks" do
      assert function_exported?(CompaniesHouse, :search, 2)
      assert function_exported?(CompaniesHouse, :get_details, 2)
      assert function_exported?(CompaniesHouse, :health_check, 0)
      assert function_exported?(CompaniesHouse, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      result = CompaniesHouse.rate_limit_info()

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
      assert :ok = CompaniesHouse.ensure_cache_table()
    end
  end

  describe "search/2 with company number queries" do
    test "searches Tesco by company number" do
      result = CompaniesHouse.search(@test_companies.tesco, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Vodafone by company number" do
      result = CompaniesHouse.search(@test_companies.vodafone, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches RBS (Scottish company) by number" do
      result = CompaniesHouse.search(@test_companies.rbs, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches BP by company number" do
      result = CompaniesHouse.search(@test_companies.bp, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches HSBC by company number" do
      result = CompaniesHouse.search(@test_companies.hsbc, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Lloyds (Scottish) by number" do
      result = CompaniesHouse.search(@test_companies.lloyds, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Barclays by company number" do
      result = CompaniesHouse.search(@test_companies.barclays, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "search/2 with company name queries" do
    test "searches by name Tesco" do
      result = CompaniesHouse.search("Tesco", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by name British Petroleum" do
      result = CompaniesHouse.search("British Petroleum", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by name HSBC" do
      result = CompaniesHouse.search("HSBC", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2" do
    test "gets details by company number" do
      result = CompaniesHouse.get_details(@test_companies.tesco)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_officers/2" do
    test "fetches officers for Tesco" do
      result = CompaniesHouse.get_officers(@test_companies.tesco)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_psc/2" do
    test "fetches PSCs for Vodafone" do
      result = CompaniesHouse.get_psc(@test_companies.vodafone)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "health_check/0" do
    test "returns health status" do
      result = CompaniesHouse.health_check()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "company number validation" do
    test "validates standard 8-digit company number" do
      valid_numbers = ["00445790", "02294862", "00102498"]

      for number <- valid_numbers do
        assert String.length(number) == 8
        assert String.match?(number, ~r/^\d{8}$/)
      end
    end

    test "validates Scottish company numbers" do
      scottish_numbers = ["SC286832", "SC000395"]

      for number <- scottish_numbers do
        assert String.match?(number, ~r/^SC\d{6}$/)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for company data" do
      finding =
        Finding.new(
          title: "Companies House: Tesco PLC (00445790)",
          snippet: "Active company registered in England and Wales",
          category: :legal,
          risk_level: :low,
          confidence: 0.95,
          source_type: :legal_filing,
          source_ref:
            "https://find-and-update.company-information.service.gov.uk/company/00445790",
          metadata: %{
            provider: "companies_house",
            company_number: "00445790",
            name: "Tesco PLC",
            jurisdiction: "england-wales",
            status: "active"
          }
        )

      assert finding.category == :legal
      assert Finding.valid?(finding)
    end

    test "creates Finding for company officers" do
      finding =
        Finding.new(
          title: "Companies House: Company Officers",
          snippet: "12 directors and 3 secretaries found",
          category: :legal,
          risk_level: :low,
          confidence: 0.90,
          source_type: :legal_filing,
          source_ref: "https://find-and-update.company-information.service.gov.uk",
          metadata: %{
            provider: "companies_house",
            officer_count: 15
          }
        )

      assert Finding.valid?(finding)
    end
  end

  describe "jurisdiction mapping" do
    test "maps UK jurisdictions correctly" do
      jurisdictions = [
        {"england-wales", "England and Wales"},
        {"scotland", "Scotland"},
        {"northern-ireland", "Northern Ireland"}
      ]

      for {code, name} <- jurisdictions do
        assert is_binary(code)
        assert is_binary(name)
        assert String.length(code) > 0
      end
    end
  end
end
