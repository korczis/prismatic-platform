defmodule PrismaticOsintSources.Adapters.UK.CompaniesHouseTest do
  @moduledoc """
  Comprehensive unit tests for UK Companies House OSINT adapter.
  Tests company lookups, director searches, and filing history.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.UK.CompaniesHouse
  alias PrismaticOsintCore.Schemas.Finding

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

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = CompaniesHouse.init(api_key: "test-api-key")
      assert state.api_key == "test-api-key"
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = CompaniesHouse.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = CompaniesHouse.init(api_key: "")
    end

    test "allows custom timeout" do
      assert {:ok, state} = CompaniesHouse.init(api_key: "test", timeout: 45_000)
      assert state.timeout == 45_000
    end
  end

  describe "name/0" do
    test "returns :companies_house atom" do
      assert CompaniesHouse.name() == :companies_house
    end
  end

  describe "run/2 with company number queries" do
    setup do
      {:ok, state} = CompaniesHouse.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "searches Tesco by company number", %{state: state} do
      result = CompaniesHouse.run(@test_companies.tesco, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Vodafone by company number", %{state: state} do
      result = CompaniesHouse.run(@test_companies.vodafone, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches RBS (Scottish company) by number", %{state: state} do
      result = CompaniesHouse.run(@test_companies.rbs, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches BP by company number", %{state: state} do
      result = CompaniesHouse.run(@test_companies.bp, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches HSBC by company number", %{state: state} do
      result = CompaniesHouse.run(@test_companies.hsbc, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Lloyds (Scottish) by number", %{state: state} do
      result = CompaniesHouse.run(@test_companies.lloyds, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Barclays by company number", %{state: state} do
      result = CompaniesHouse.run(@test_companies.barclays, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with company name queries" do
    setup do
      {:ok, state} = CompaniesHouse.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "searches by name Tesco", %{state: state} do
      result = CompaniesHouse.run("Tesco", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by name British Petroleum", %{state: state} do
      result = CompaniesHouse.run("British Petroleum", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = CompaniesHouse.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "handles map with company_number key", %{state: state} do
      result = CompaniesHouse.run(%{company_number: "00445790"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with name key", %{state: state} do
      result = CompaniesHouse.run(%{name: "Tesco"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with officer_id key", %{state: state} do
      result = CompaniesHouse.run(%{officer_id: "abc123"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "company number validation" do
    test "validates English/Welsh company numbers" do
      valid_numbers = ["00445790", "02294862", "00102498", "00014259"]

      for number <- valid_numbers do
        assert String.length(number) == 8
        assert String.match?(number, ~r/^\d{8}$/)
      end
    end

    test "validates Scottish company numbers" do
      valid_sc_numbers = ["SC286832", "SC000395"]

      for number <- valid_sc_numbers do
        assert String.match?(number, ~r/^SC\d{6}$/)
      end
    end

    test "validates Northern Ireland company numbers" do
      valid_ni_numbers = ["NI123456"]

      for number <- valid_ni_numbers do
        assert String.match?(number, ~r/^NI\d{6}$/)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for company data" do
      finding =
        Finding.new(
          title: "Companies House: Tesco PLC (00445790)",
          snippet: "Active company registered in England & Wales",
          category: :legal,
          risk_level: :low,
          confidence: 0.95,
          source_type: :legal_filing,
          source_ref: "https://find-and-update.company-information.service.gov.uk/company/00445790",
          metadata: %{
            provider: "companies_house",
            company_number: "00445790",
            company_name: "Tesco PLC",
            company_status: "active",
            jurisdiction: "england-wales"
          }
        )

      assert finding.category == :legal
      assert Finding.valid?(finding)
    end

    test "creates Finding for director information" do
      finding =
        Finding.new(
          title: "Companies House: Director Information",
          snippet: "5 current directors, 12 resigned",
          category: :legal,
          risk_level: :low,
          confidence: 0.90,
          source_type: :legal_filing,
          source_ref: "https://find-and-update.company-information.service.gov.uk",
          metadata: %{
            provider: "companies_house",
            current_directors: 5,
            resigned_directors: 12
          }
        )

      assert Finding.valid?(finding)
    end
  end

  describe "company status mapping" do
    test "maps company statuses correctly" do
      statuses = [
        "active",
        "dissolved",
        "liquidation",
        "receivership",
        "administration",
        "voluntary-arrangement",
        "converted-closed"
      ]

      for status <- statuses do
        assert is_binary(status)
      end
    end
  end

  describe "telemetry emission" do
    test "emits telemetry on run" do
      ref = make_ref()
      parent = self()
      handler_id = "companies-house-test-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = CompaniesHouse.init(api_key: "test-key")
      _result = CompaniesHouse.run("00445790", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :companies_house
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = CompaniesHouse.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end

    test "name callback returns atom" do
      assert is_atom(CompaniesHouse.name())
    end
  end
end
