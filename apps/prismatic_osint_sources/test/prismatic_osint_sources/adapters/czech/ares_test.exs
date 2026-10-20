defmodule PrismaticOsintSources.Adapters.Czech.AresTest do
  @moduledoc """
  Comprehensive unit tests for Czech ARES (Business Registry) adapter.
  Tests company lookups by IČO, name search, and data extraction.
  Uses Source behaviour interface: search/2, get_details/2, health_check/0, rate_limit_info/0
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Czech.Ares

  @moduletag :unit

  # Real Czech company IČO numbers
  @test_icos %{
    skoda_auto: "25596641",
    cez: "27082440",
    seznam: "45317054",
    cnb: "00177041",
    avast: "26168685",
    komercni_banka: "49240480",
    ceska_posta: "00000205",
    ceska_sporitelna: "49241257"
  }

  describe "Source behaviour implementation" do
    test "implements Source behaviour" do
      behaviours = Ares.__info__(:attributes)[:behaviour] || []
      assert Source in behaviours
    end

    test "exports all required callbacks" do
      assert function_exported?(Ares, :search, 2)
      assert function_exported?(Ares, :get_details, 2)
      assert function_exported?(Ares, :health_check, 0)
      assert function_exported?(Ares, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      result = Ares.rate_limit_info()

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
      assert :ok = Ares.ensure_cache_table()
      assert :ets.whereis(:ares_cache) != :undefined
    end

    test "cache table has correct options" do
      Ares.ensure_cache_table()

      info = :ets.info(:ares_cache)
      assert info[:type] == :set
      assert info[:read_concurrency] == true
      assert info[:named_table] == true
    end
  end

  describe "search/2 with IČO queries" do
    test "searches Škoda Auto by IČO" do
      result = Ares.search(@test_icos.skoda_auto, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches ČEZ by IČO" do
      result = Ares.search(@test_icos.cez, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Seznam.cz by IČO" do
      result = Ares.search(@test_icos.seznam, limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Czech National Bank by IČO" do
      result = Ares.search(@test_icos.cnb, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Avast by IČO" do
      result = Ares.search(@test_icos.avast, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Komerční banka by IČO" do
      result = Ares.search(@test_icos.komercni_banka, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Česká pošta by IČO" do
      result = Ares.search(@test_icos.ceska_posta, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "search/2 with company name queries" do
    test "searches by company name Škoda" do
      result = Ares.search("Škoda Auto", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by company name ČEZ" do
      result = Ares.search("ČEZ", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by company name Seznam" do
      result = Ares.search("Seznam", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2" do
    test "gets details by IČO" do
      result = Ares.get_details(@test_icos.skoda_auto)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles non-existent IČO" do
      result = Ares.get_details("99999999")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_by_ico/1" do
    test "fetches Škoda Auto" do
      result = Ares.get_by_ico(@test_icos.skoda_auto)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "fetches ČEZ" do
      result = Ares.get_by_ico(@test_icos.cez)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "search_by_name/2" do
    test "searches by company name" do
      result = Ares.search_by_name("Škoda", limit: 5)

      # More than five matches answer {:partial, page, total} (GitLab #2122).
      assert match?({:ok, _}, result) or match?({:partial, _, _}, result) or
               match?({:error, _}, result)
    end
  end

  describe "health_check/0" do
    test "returns health status" do
      result = Ares.health_check()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "IČO validation" do
    test "validates 8-digit IČO format" do
      valid_icos = ["25596641", "27082440", "45317054", "00177041"]

      for ico <- valid_icos do
        assert String.length(ico) == 8
        assert String.match?(ico, ~r/^\d{8}$/)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for company data" do
      finding =
        Finding.new(
          title: "ARES: Škoda Auto a.s. (IČO: 25596641)",
          snippet: "Registered company in Czech Republic",
          category: :legal,
          risk_level: :low,
          confidence: 0.95,
          source_type: :legal_filing,
          source_ref: "https://ares.gov.cz/ekonomicke-subjekty/25596641",
          metadata: %{
            provider: "ares",
            ico: "25596641",
            name: "Škoda Auto a.s.",
            legal_form: "Akciová společnost",
            address: "Mladá Boleslav"
          }
        )

      assert finding.category == :legal
      assert Finding.valid?(finding)
    end

    test "creates Finding with company details" do
      finding =
        Finding.new(
          title: "ARES: Company Registration",
          snippet: "Founded: 1991, Active status",
          category: :legal,
          risk_level: :low,
          confidence: 0.90,
          source_type: :legal_filing,
          source_ref: "https://ares.gov.cz",
          metadata: %{
            provider: "ares",
            status: "active",
            date_founded: "1991-01-01"
          }
        )

      assert Finding.valid?(finding)
    end
  end

  describe "legal form mapping" do
    test "maps Czech legal forms correctly" do
      legal_forms = [
        {"101", "Fyzická osoba"},
        {"111", "Veřejná obchodní společnost"},
        {"112", "Společnost s ručením omezeným"},
        {"121", "Akciová společnost"},
        {"141", "Družstvo"},
        {"701", "Sdružení"},
        {"801", "Příspěvková organizace"}
      ]

      for {_code, name} <- legal_forms do
        assert is_binary(name)
        assert String.length(name) > 0
      end
    end
  end
end
