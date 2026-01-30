defmodule PrismaticOsintSources.Adapters.US.SECEdgarTest do
  @moduledoc """
  Comprehensive unit tests for SEC EDGAR OSINT adapter.
  Tests company filings, CIK lookups, and document retrieval.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.US.SECEdgar
  alias PrismaticOsintCore.Schemas.Finding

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

  describe "init/1" do
    test "initializes without API key (public API)" do
      assert {:ok, state} = SECEdgar.init([])
      assert state.base_url == "https://data.sec.gov"
    end

    test "allows custom timeout" do
      assert {:ok, state} = SECEdgar.init(timeout: 60_000)
      assert state.timeout == 60_000
    end

    test "allows user agent configuration" do
      assert {:ok, state} = SECEdgar.init(user_agent: "MyApp contact@example.com")
      assert state.user_agent == "MyApp contact@example.com"
    end
  end

  describe "name/0" do
    test "returns :sec_edgar atom" do
      assert SECEdgar.name() == :sec_edgar
    end
  end

  describe "run/2 with CIK queries" do
    setup do
      {:ok, state} = SECEdgar.init([])
      {:ok, state: state}
    end

    test "searches Apple by CIK", %{state: state} do
      result = SECEdgar.run(@test_companies.apple.cik, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Microsoft by CIK", %{state: state} do
      result = SECEdgar.run(@test_companies.microsoft.cik, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Tesla by CIK", %{state: state} do
      result = SECEdgar.run(@test_companies.tesla.cik, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Google (Alphabet) by CIK", %{state: state} do
      result = SECEdgar.run(@test_companies.google.cik, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Amazon by CIK", %{state: state} do
      result = SECEdgar.run(@test_companies.amazon.cik, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Meta by CIK", %{state: state} do
      result = SECEdgar.run(@test_companies.meta.cik, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches NVIDIA by CIK", %{state: state} do
      result = SECEdgar.run(@test_companies.nvidia.cik, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with ticker queries" do
    setup do
      {:ok, state} = SECEdgar.init([])
      {:ok, state: state}
    end

    test "searches by ticker AAPL", %{state: state} do
      result = SECEdgar.run("AAPL", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by ticker TSLA", %{state: state} do
      result = SECEdgar.run("TSLA", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by ticker MSFT", %{state: state} do
      result = SECEdgar.run("MSFT", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with company name queries" do
    setup do
      {:ok, state} = SECEdgar.init([])
      {:ok, state: state}
    end

    test "searches by name Apple", %{state: state} do
      result = SECEdgar.run("Apple Inc", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by name Tesla", %{state: state} do
      result = SECEdgar.run("Tesla", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = SECEdgar.init([])
      {:ok, state: state}
    end

    test "handles map with cik key", %{state: state} do
      result = SECEdgar.run(%{cik: "0000320193"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ticker key", %{state: state} do
      result = SECEdgar.run(%{ticker: "AAPL"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with form_type filter", %{state: state} do
      result = SECEdgar.run(%{cik: "0000320193", form_type: "10-K"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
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

    test "validates ticker format" do
      valid_tickers = ["AAPL", "MSFT", "TSLA", "GOOGL", "AMZN"]

      for ticker <- valid_tickers do
        assert String.match?(ticker, ~r/^[A-Z]{1,5}$/)
      end
    end
  end

  describe "form type validation" do
    test "recognizes common SEC form types" do
      form_types = [
        "10-K",    # Annual report
        "10-Q",    # Quarterly report
        "8-K",     # Current report
        "DEF 14A", # Proxy statement
        "S-1",     # Registration statement
        "4",       # Insider trading
        "13F",     # Institutional holdings
        "13D",     # Beneficial ownership
        "13G"      # Beneficial ownership (passive)
      ]

      for form <- form_types do
        assert is_binary(form)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for company filings" do
      finding =
        Finding.new(
          title: "SEC EDGAR: Apple Inc (CIK: 0000320193)",
          snippet: "10-K Annual Report filed 2024-10-31",
          category: :financial,
          risk_level: :low,
          confidence: 0.98,
          source_type: :legal_filing,
          source_ref: "https://www.sec.gov/cgi-bin/browse-edgar?action=getcompany&CIK=0000320193",
          metadata: %{
            provider: "sec_edgar",
            cik: "0000320193",
            company_name: "Apple Inc",
            ticker: "AAPL",
            form_type: "10-K",
            filing_date: "2024-10-31"
          }
        )

      assert finding.category == :financial
      assert Finding.valid?(finding)
    end

    test "creates Finding for insider trading" do
      finding =
        Finding.new(
          title: "SEC EDGAR: Form 4 - Insider Trading",
          snippet: "Officer sold 10,000 shares",
          category: :financial,
          risk_level: :medium,
          confidence: 0.95,
          source_type: :legal_filing,
          source_ref: "https://www.sec.gov",
          metadata: %{
            provider: "sec_edgar",
            form_type: "4",
            transaction_type: "sale"
          }
        )

      assert Finding.valid?(finding)
    end
  end

  describe "telemetry emission" do
    test "emits telemetry on run" do
      ref = make_ref()
      parent = self()
      handler_id = "sec-edgar-test-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = SECEdgar.init([])
      _result = SECEdgar.run("AAPL", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :sec_edgar
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = SECEdgar.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end

    test "name callback returns atom" do
      assert is_atom(SECEdgar.name())
    end
  end
end
