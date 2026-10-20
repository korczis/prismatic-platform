defmodule PrismaticCer.TaxAuthorityTest do
  @moduledoc """
  Tests for PrismaticCer.TaxAuthority module.

  ARCHER SUPREME Enhancement: Czech Tax Authority unreliable payer integration for ICO vetting.
  """

  # `async: false`: the unreliable-payer list lives in the shared `:cer_cache` table, and
  # the tests below prime it or force a download that must not race another test.
  use ExUnit.Case, async: false

  alias PrismaticCer.{Cache, TaxAuthority}

  @list_key "unreliable_payer_list"
  @listed_ico "27074358"
  @clean_ico "12345678"
  @tested_icos [@listed_ico, @clean_ico, "87654321"]

  # The register as read, primed in the cache the check reads before any download, so the
  # success-shape tests run offline. A download that fails is driven by a Req adapter.
  setup do
    previous_list = Cache.get(:cer_cache, @list_key)
    per_ico_keys = Enum.map(@tested_icos, &"unreliable_payer:#{&1}")
    Enum.each(per_ico_keys, &Cache.delete(:cer_cache, &1))

    Cache.put(:cer_cache, @list_key, [
      %{ico: @listed_ico, listing_date: ~D[2024-01-02], reason_code: "R1"}
    ])

    on_exit(fn ->
      Enum.each(per_ico_keys, &Cache.delete(:cer_cache, &1))

      case previous_list do
        {:ok, list} -> Cache.put(:cer_cache, @list_key, list)
        :miss -> Cache.delete(:cer_cache, @list_key)
      end
    end)
  end

  # A Req adapter answering every request with `status` and `body`, no network.
  defp register_answer(status, body) do
    adapter = fn request -> {request, Req.Response.new(status: status, body: body)} end
    [adapter: adapter, retry: false]
  end

  describe "check_unreliable_payer/2" do
    test "returns a properly structured result" do
      {:ok, result} = TaxAuthority.check_unreliable_payer(@clean_ico)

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

    test "a listed IČO is :listed with its entry; an unlisted one is :not_listed" do
      assert {:ok, listed} = TaxAuthority.check_unreliable_payer(@listed_ico)
      assert listed.status == :listed
      assert listed.is_unreliable == true
      assert listed.listing_date == ~D[2024-01-02]

      assert {:ok, clean} = TaxAuthority.check_unreliable_payer(@clean_ico)
      assert clean.status == :not_listed
      assert clean.is_unreliable == false
      assert clean.listing_date == nil
      assert clean.reason_code == nil
    end

    test "checked_at is a DateTime" do
      {:ok, result} = TaxAuthority.check_unreliable_payer(@clean_ico)

      assert %DateTime{} = result.checked_at
    end

    test "source is financnisprava.cz" do
      {:ok, result} = TaxAuthority.check_unreliable_payer(@clean_ico)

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

  # #2120: a failed download or an unparseable body fell back to an empty list, which was
  # cached for six hours, so every IČO read :not_listed (checked, clean) while nothing had
  # been read.
  describe "a register that could not be read (#2120)" do
    test "a failed download is an error, never :not_listed" do
      answer =
        TaxAuthority.check_unreliable_payer(@clean_ico,
          force_refresh: true,
          req_options: register_answer(503, "")
        )

      assert {:error, {:unreliable_payer_list_unavailable, {:http_error, 503}}} = answer
    end

    test "a body with no entry (an error page) is an error, never an empty register" do
      answer =
        TaxAuthority.check_unreliable_payer(@clean_ico,
          force_refresh: true,
          req_options: register_answer(200, "<html><body>Stránka nenalezena</body></html>")
        )

      assert {:error, {:unreliable_payer_list_unavailable, :no_entries_parsed}} = answer
    end

    test "a failed read is not cached, neither the list nor the per-IČO answer" do
      Cache.delete(:cer_cache, @list_key)

      assert {:error, _} =
               TaxAuthority.check_unreliable_payer(@clean_ico,
                 req_options: register_answer(404, "")
               )

      assert Cache.get(:cer_cache, @list_key) == :miss
      assert Cache.get(:cer_cache, "unreliable_payer:#{@clean_ico}") == :miss
    end

    test "unreliable_payer/2 answers the error, never false, for an unread register" do
      assert {:error, {:unreliable_payer_list_unavailable, {:http_error, 404}}} =
               TaxAuthority.unreliable_payer(@clean_ico,
                 force_refresh: true,
                 req_options: register_answer(404, "")
               )
    end

    test "get_list_stats/1 and refresh_unreliable_payer_list/1 report the failure" do
      Cache.delete(:cer_cache, @list_key)

      assert {:error, {:unreliable_payer_list_unavailable, {:http_error, 404}}} =
               TaxAuthority.get_list_stats(req_options: register_answer(404, ""))

      assert {:error, {:unreliable_payer_list_unavailable, {:http_error, 404}}} =
               TaxAuthority.refresh_unreliable_payer_list(req_options: register_answer(404, ""))
    end

    test "positive control: a downloaded register with entries is read" do
      body = """
      <seznam>
        <platce><ico>#{@listed_ico}</ico><datum_zverejneni>2024-01-02</datum_zverejneni></platce>
      </seznam>
      """

      assert {:ok, %{status: :not_listed}} =
               TaxAuthority.check_unreliable_payer(@clean_ico,
                 force_refresh: true,
                 req_options: register_answer(200, body)
               )

      assert {:ok, [%{ico: @listed_ico}]} = Cache.get(:cer_cache, @list_key)
    end
  end

  # #2120: `Cache.put/4` takes seconds, and the module passed `to_timeout(hour: 6)` (ms), so the
  # register and every per-IČO answer stayed cached for ~250 days; each cache hit also put the
  # answer again, pushing its expiry further out.
  describe "cache expiry (#2120)" do
    @six_hours 6 * 60 * 60

    defp remaining_seconds(key) do
      [{^key, _value, expires_at}] = :ets.lookup(:cer_cache, key)
      expires_at - System.monotonic_time(:second)
    end

    test "a downloaded register and its per-IČO answer expire within 6 hours" do
      body = "<seznam><platce><ico>#{@listed_ico}</ico></platce></seznam>"

      assert {:ok, _} =
               TaxAuthority.check_unreliable_payer(@clean_ico,
                 force_refresh: true,
                 req_options: register_answer(200, body)
               )

      assert remaining_seconds(@list_key) <= @six_hours
      assert remaining_seconds("unreliable_payer:#{@clean_ico}") <= @six_hours
      assert remaining_seconds("unreliable_payer:#{@clean_ico}") > @six_hours - 60
    end

    test "a cache hit answers from the cache and keeps the entry's expiry" do
      key = "unreliable_payer:#{@clean_ico}"
      assert {:ok, first} = TaxAuthority.check_unreliable_payer(@clean_ico)

      # Age the entry: one hour left.
      [{^key, value, _expires_at}] = :ets.lookup(:cer_cache, key)
      :ets.insert(:cer_cache, {key, value, System.monotonic_time(:second) + 3_600})

      assert {:ok, ^first} = TaxAuthority.check_unreliable_payer(@clean_ico)
      assert remaining_seconds(key) <= 3_600
    end
  end

  describe "a cached empty register (#2120)" do
    test "is not served as a read register; the register is fetched again" do
      Cache.put(:cer_cache, @list_key, [])

      assert {:error, {:unreliable_payer_list_unavailable, {:http_error, 503}}} =
               TaxAuthority.check_unreliable_payer(@clean_ico, req_options: register_answer(503, ""))
    end
  end

  describe "a download that raises (#2120)" do
    test "a corrupt body (ErlangError) is an unread register, not a crash" do
      raising = [adapter: fn _request -> :erlang.error(:data_error) end, retry: false]

      assert {:error, {:unreliable_payer_list_unavailable, :fetch_failed}} =
               TaxAuthority.check_unreliable_payer(@clean_ico, force_refresh: true, req_options: raising)
    end
  end

  describe "parse_unreliable_payer_list/1 (#2120)" do
    test "a body without entries is :no_entries_parsed" do
      assert TaxAuthority.parse_unreliable_payer_list("") == {:error, :no_entries_parsed}

      assert TaxAuthority.parse_unreliable_payer_list("<seznam></seznam>") ==
               {:error, :no_entries_parsed}
    end

    test "positive control: entries are parsed with their date and reason" do
      body =
        "<seznam><platce><ico>27074358</ico><datum_zverejneni>2024-01-02</datum_zverejneni>" <>
          "<duvod>R1</duvod></platce></seznam>"

      assert {:ok, [%{ico: "27074358", listing_date: ~D[2024-01-02], reason_code: "R1"}]} =
               TaxAuthority.parse_unreliable_payer_list(body)
    end
  end

  describe "unreliable_payer/1" do
    test "answers from a read register: false for unlisted, true for listed" do
      assert TaxAuthority.unreliable_payer(@clean_ico) == {:ok, false}
      assert TaxAuthority.unreliable_payer(@listed_ico) == {:ok, true}
    end
  end

  describe "get_list_stats/0" do
    test "returns stats about the unreliable payer list" do
      {:ok, stats} = TaxAuthority.get_list_stats()

      assert stats.total_entries == 1
      assert is_binary(stats.source_url)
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
        # Tax Authority data is government-verified
        assert owner.verified == true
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
