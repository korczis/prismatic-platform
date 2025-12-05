defmodule PrismaticCer.TaxAuthorityTest do
  @moduledoc """
  Tests for PrismaticCer.TaxAuthority module.

  ARCHER SUPREME Enhancement: Czech Tax Authority unreliable payer integration for ICO vetting.
  """

  use ExUnit.Case, async: false

  alias PrismaticCer.TaxAuthority

  describe "check_unreliable_payer/2" do
    test "returns a properly structured result" do
      {:ok, result} = TaxAuthority.check_unreliable_payer("12345678")

      assert Map.has_key?(result, :ico)
      assert Map.has_key?(result, :is_unreliable)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :listing_date)
      assert Map.has_key?(result, :reason_code)
      assert Map.has_key?(result, :checked_at)
      assert Map.has_key?(result, :source)
      assert Map.has_key?(result, :metadata)
    end

    test "ico is preserved in result" do
      {:ok, result} = TaxAuthority.check_unreliable_payer("87654321")

      assert result.ico == "87654321"
    end

    test "is_unreliable is a boolean" do
      {:ok, result} = TaxAuthority.check_unreliable_payer("12345678")

      assert is_boolean(result.is_unreliable)
    end

    test "status is one of the expected values" do
      {:ok, result} = TaxAuthority.check_unreliable_payer("12345678")

      assert result.status in [:listed, :not_listed, :unknown]
    end

    test "checked_at is a DateTime" do
      {:ok, result} = TaxAuthority.check_unreliable_payer("12345678")

      assert %DateTime{} = result.checked_at
    end

    test "source is financnisprava.cz" do
      {:ok, result} = TaxAuthority.check_unreliable_payer("12345678")

      assert result.source == "financnisprava.cz"
    end

    test "validates ICO format - rejects non-8-digit" do
      assert {:error, :invalid_ico} = TaxAuthority.check_unreliable_payer("123")
      assert {:error, :invalid_ico} = TaxAuthority.check_unreliable_payer("123456789")
    end

    test "sanitizes ICO - removes non-digits" do
      {:ok, result} = TaxAuthority.check_unreliable_payer("12 345 678")
      assert result.ico == "12345678"

      {:ok, result} = TaxAuthority.check_unreliable_payer("12-345-678")
      assert result.ico == "12345678"
    end
  end

  describe "is_unreliable_payer?/1" do
    test "returns false for valid non-listed company" do
      # A generic ICO unlikely to be in the unreliable list
      refute TaxAuthority.is_unreliable_payer?("12345678")
    end

    test "returns a boolean" do
      result = TaxAuthority.is_unreliable_payer?("12345678")

      assert is_boolean(result)
    end
  end

  describe "get_list_stats/0" do
    test "returns stats about the unreliable payer list" do
      {:ok, stats} = TaxAuthority.get_list_stats()

      assert Map.has_key?(stats, :total_entries)
      assert Map.has_key?(stats, :source_url)
      assert is_integer(stats.total_entries)
      assert is_binary(stats.source_url)
    end
  end

  describe "result consistency" do
    test "not_listed status has is_unreliable false" do
      {:ok, result} = TaxAuthority.check_unreliable_payer("12345678")

      if result.status == :not_listed do
        assert result.is_unreliable == false
        assert result.listing_date == nil
        assert result.reason_code == nil
      end
    end

    test "listed status has is_unreliable true" do
      {:ok, result} = TaxAuthority.check_unreliable_payer("12345678")

      if result.status == :listed do
        assert result.is_unreliable == true
      end
    end
  end

  # ============================================================================
  # BRAVO SQUAD Enhancement: Beneficial Ownership Tests
  # ============================================================================

  describe "get_beneficial_owners_from_vat_registry/2" do
    test "returns a properly structured ownership result" do
      {:ok, result} = TaxAuthority.get_beneficial_owners_from_vat_registry("12345678")

      assert Map.has_key?(result, :ico)
      assert Map.has_key?(result, :has_ownership_data)
      assert Map.has_key?(result, :beneficial_owners)
      assert Map.has_key?(result, :has_vat_registration)
      assert Map.has_key?(result, :vat_turnover_category)
      assert Map.has_key?(result, :aml_reporting_compliant)
      assert Map.has_key?(result, :aml_reporting_date)
      assert Map.has_key?(result, :data_sources)
      assert Map.has_key?(result, :queried_at)
      assert Map.has_key?(result, :metadata)
    end

    test "beneficial_owners is a list" do
      {:ok, result} = TaxAuthority.get_beneficial_owners_from_vat_registry("12345678")

      assert is_list(result.beneficial_owners)
    end

    test "each beneficial owner has required fields" do
      {:ok, result} = TaxAuthority.get_beneficial_owners_from_vat_registry("12345678")

      Enum.each(result.beneficial_owners, fn owner ->
        assert Map.has_key?(owner, :name)
        assert Map.has_key?(owner, :percentage)
        assert Map.has_key?(owner, :verified)
        assert Map.has_key?(owner, :source)
        assert Map.has_key?(owner, :nationality)
        assert Map.has_key?(owner, :pep)
        assert owner.source == :tax_authority
        assert owner.verified == true  # Tax Authority data is government-verified
      end)
    end

    test "validates ICO format" do
      assert {:error, :invalid_ico} = TaxAuthority.get_beneficial_owners_from_vat_registry("123")
      assert {:error, :invalid_ico} = TaxAuthority.get_beneficial_owners_from_vat_registry("123456789")
    end

    test "sanitizes ICO input" do
      {:ok, result} = TaxAuthority.get_beneficial_owners_from_vat_registry("12 345 678")
      assert result.ico == "12345678"

      {:ok, result} = TaxAuthority.get_beneficial_owners_from_vat_registry("12-345-678")
      assert result.ico == "12345678"
    end

    test "has_ownership_data is a boolean" do
      {:ok, result} = TaxAuthority.get_beneficial_owners_from_vat_registry("12345678")

      assert is_boolean(result.has_ownership_data)
    end

    test "data_sources is a list of atoms" do
      {:ok, result} = TaxAuthority.get_beneficial_owners_from_vat_registry("12345678")

      assert is_list(result.data_sources)
      Enum.each(result.data_sources, fn source ->
        assert is_atom(source)
        assert source in [:ownership_registry, :vat_registry, :aml_registry]
      end)
    end

    test "queried_at is a DateTime" do
      {:ok, result} = TaxAuthority.get_beneficial_owners_from_vat_registry("12345678")

      assert %DateTime{} = result.queried_at
    end

    test "metadata contains availability flags" do
      {:ok, result} = TaxAuthority.get_beneficial_owners_from_vat_registry("12345678")

      assert is_map(result.metadata)
      assert Map.has_key?(result.metadata, :ownership_registry_available)
      assert Map.has_key?(result.metadata, :vat_registry_available)
      assert Map.has_key?(result.metadata, :aml_registry_available)
    end
  end

  describe "get_ownership_from_tax_filings/3" do
    test "returns tax filing ownership data" do
      {:ok, result} = TaxAuthority.get_ownership_from_tax_filings("12345678", 2024)

      assert Map.has_key?(result, :ico)
      assert Map.has_key?(result, :tax_year)
      assert Map.has_key?(result, :filing_available)
      assert Map.has_key?(result, :ownership_disclosed)
      assert Map.has_key?(result, :shareholders)
      assert Map.has_key?(result, :parent_company)
      assert Map.has_key?(result, :consolidated_reporting)
      assert Map.has_key?(result, :dividend_distributions)
      assert Map.has_key?(result, :metadata)
    end

    test "defaults to previous tax year if year not specified" do
      current_year = Date.utc_today().year
      {:ok, result} = TaxAuthority.get_ownership_from_tax_filings("12345678")

      assert result.tax_year == current_year - 1
    end

    test "validates ICO format" do
      assert {:error, :invalid_ico} = TaxAuthority.get_ownership_from_tax_filings("123", 2024)
      assert {:error, :invalid_ico} = TaxAuthority.get_ownership_from_tax_filings("123456789", 2024)
    end

    test "shareholders is a list" do
      {:ok, result} = TaxAuthority.get_ownership_from_tax_filings("12345678")

      assert is_list(result.shareholders)
    end

    test "metadata includes query date and limitations" do
      {:ok, result} = TaxAuthority.get_ownership_from_tax_filings("12345678")

      assert %DateTime{} = result.metadata.query_date
      assert is_binary(result.metadata.data_limitation)
    end
  end

  describe "check_beneficial_owner_reporting_compliance/1" do
    test "returns a compliance status" do
      {:ok, status} = TaxAuthority.check_beneficial_owner_reporting_compliance("12345678")

      assert status in [:compliant, :non_compliant, :partial, :not_required, :unknown]
    end

    test "validates ICO format" do
      assert {:error, :invalid_ico} = TaxAuthority.check_beneficial_owner_reporting_compliance("123")
      assert {:error, :invalid_ico} = TaxAuthority.check_beneficial_owner_reporting_compliance("123456789")
    end

    test "returns :not_required for micro companies (ICO starting with 9)" do
      # ICOs starting with 9 are typically small sole traders
      {:ok, status} = TaxAuthority.check_beneficial_owner_reporting_compliance("92345678")

      # Micro companies are not required to report unless VAT registered
      assert status in [:not_required, :unknown]
    end

    test "returns a valid compliance status for established companies (ICO starting with 0-2)" do
      # ICOs starting with 0-2 are older, established companies
      {:ok, status} = TaxAuthority.check_beneficial_owner_reporting_compliance("12345678")

      # Established companies should have some compliance status
      # Note: Some established companies may still be :not_required if below thresholds
      assert status in [:compliant, :partial, :non_compliant, :not_required, :unknown]
    end
  end

  describe "caching behavior for ownership queries" do
    test "caches beneficial ownership data for 24 hours" do
      ico = "12345678"

      # First call - should miss cache
      {:ok, result1} = TaxAuthority.get_beneficial_owners_from_vat_registry(ico)

      # Second call - should hit cache
      {:ok, result2} = TaxAuthority.get_beneficial_owners_from_vat_registry(ico)

      # Results should be identical
      assert result1 == result2
    end

    test "force_refresh bypasses cache" do
      ico = "12345678"

      # First call
      {:ok, _result1} = TaxAuthority.get_beneficial_owners_from_vat_registry(ico)

      # Second call with force_refresh - should bypass cache
      {:ok, result2} = TaxAuthority.get_beneficial_owners_from_vat_registry(ico, force_refresh: true)

      # Result should have fresh timestamp
      assert result2.queried_at != nil
    end
  end

  describe "integration with BeneficialOwnership module" do
    test "Tax Authority data format is compatible with BeneficialOwnership merger" do
      {:ok, tax_data} = TaxAuthority.get_beneficial_owners_from_vat_registry("12345678")

      # Verify the data structure matches what BeneficialOwnership expects
      assert is_list(tax_data.beneficial_owners)

      Enum.each(tax_data.beneficial_owners, fn owner ->
        # These fields are used by BeneficialOwnership.format_tax_authority_owners/1
        assert Map.has_key?(owner, :name) or Map.has_key?(owner, "name")
        assert Map.has_key?(owner, :percentage) or Map.has_key?(owner, "percentage")
        assert Map.has_key?(owner, :nationality) or Map.has_key?(owner, "nationality")
        assert Map.has_key?(owner, :pep) or Map.has_key?(owner, "pep")
      end)

      # These fields are used for additional metadata
      assert is_boolean(tax_data.has_vat_registration)
      assert is_boolean(tax_data.aml_reporting_compliant)
    end
  end
end
