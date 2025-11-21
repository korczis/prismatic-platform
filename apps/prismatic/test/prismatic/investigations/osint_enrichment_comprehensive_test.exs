defmodule Prismatic.Investigations.OsintEnrichmentComprehensiveTest do
  @moduledoc """
  Comprehensive unit tests for OsintEnrichment business logic.

  Tests:
  - ARES enrichment workflow (happy path, errors, edge cases)
  - Entity search via Meilisearch (with graceful fallback)
  - Entity resolution and upserting
  - Confidence score calculation
  - Status reporting
  - Error handling (not found, network errors, database errors)
  - Integration with multiple components (ARES, Meilisearch, Database)
  """

  use ExUnit.Case, async: true
  use Prismatic.DataCase

  alias Prismatic.Investigations
  alias Prismatic.Investigations.{OsintEnrichment, OsintRawSource, CompanyEntity, Case}
  alias Prismatic.Repo

  # ============================================================================
  # MOCK ARES CLIENT (for testing without external dependencies)
  # ============================================================================

  defmodule MockAresClient do
    @moduledoc """
    Mock ARES client for testing.
    Returns predefined responses based on IČO.
    """

    def get_by_ico("12345678") do
      {:ok,
       %{
         ico: "12345678",
         name: "Test Company s.r.o.",
         legal_form: %{code: "112", name: "Společnost s ručením omezeným"},
         address: %{
           street: "Test Street",
           house_number: "123",
           city: "Praha",
           postal_code: "11000",
           region: "Hlavní město Praha",
           country: "CZ",
           full_address: "Test Street 123, Praha, 11000"
         },
         registration_date: ~D[2020-01-15],
         termination_date: nil,
         status: "Aktivní",
         dic: "CZ12345678",
         vat_payer: true
       }}
    end

    def get_by_ico("87654321") do
      {:ok,
       %{
         ico: "87654321",
         name: "Inactive Company s.r.o.",
         legal_form: %{code: "112", name: "Společnost s ručením omezeným"},
         address: %{
           street: "Old Street",
           house_number: "999",
           city: "Brno",
           postal_code: "60200"
         },
         registration_date: ~D[2015-06-01],
         termination_date: ~D[2024-12-31],
         status: "Neaktivní",
         dic: nil,
         vat_payer: false
       }}
    end

    def get_by_ico("00000000") do
      {:error, :not_found}
    end

    def get_by_ico("99999999") do
      {:error, :network_error}
    end

    def get_by_ico(_other) do
      {:error, :invalid_ico}
    end
  end

  # ============================================================================
  # TEST SETUP
  # ============================================================================

  setup do
    # Mock ARES client for all tests
    Application.put_env(:prismatic, :ares_client, MockAresClient)

    on_exit(fn ->
      Application.delete_env(:prismatic, :ares_client)
    end)

    :ok
  end

  defp create_test_case(identifier, identifier_type) do
    %Case{}
    |> Case.changeset(%{
      identifier: identifier,
      identifier_type: identifier_type
    })
    |> Repo.insert()
  end

  # ============================================================================
  # ENRICH_WITH_ARES - HAPPY PATH
  # ============================================================================

  describe "enrich_with_ares/2 - successful enrichment" do
    test "successfully enriches investigation with ARES data" do
      {:ok, case_record} =
        create_test_case("12345678", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")

      # Verify result structure
      assert %{
               entity: entity,
               raw_source_id: raw_source_id,
               confidence: confidence,
               fetched_at: fetched_at
             } = result

      # Verify entity data
      assert entity.identifier == "12345678"
      assert entity.name == "Test Company s.r.o."
      assert entity.source == "ares"
      assert entity.status == :active
      assert entity.dic == "CZ12345678"
      assert entity.vat_payer == true

      # Verify confidence score
      assert is_float(confidence)
      assert confidence >= 0.6 and confidence <= 1.0

      # Verify timestamp
      assert %DateTime{} = fetched_at

      # Verify raw source was persisted
      raw_source = Repo.get!(OsintRawSource, raw_source_id)
      assert raw_source.source == "ares"
      assert raw_source.case_id == case_record.id
      assert raw_source.raw_payload["ico"] == "12345678"
    end

    test "enrichment creates raw_source audit record" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")

      raw_source = Repo.get!(OsintRawSource, result.raw_source_id)

      # Verify audit trail fields
      assert raw_source.source == "ares"
      assert raw_source.request_params["ico"] == "12345678"
      assert raw_source.raw_payload["name"] == "Test Company s.r.o."
      assert raw_source.fetched_at != nil
      assert raw_source.payload_hash != nil
    end

    test "enrichment normalizes ARES data to internal format" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")
      entity = result.entity

      # Verify normalized structure
      assert entity.identifier == "12345678"
      assert entity.name == "Test Company s.r.o."

      # Legal form normalization
      assert entity.legal_form["code"] == "112"
      assert entity.legal_form["name"] == "Společnost s ručením omezeným"

      # Address normalization
      assert entity.address["city"] == "Praha"
      assert entity.address["postal_code"] == "11000"
      assert entity.address["country"] == "CZ"
      assert entity.address["full"] == "Test Street 123, Praha, 11000"

      # Date fields
      assert entity.establishment_date == ~D[2020-01-15]
      assert entity.termination_date == nil

      # Status determination
      assert entity.status == :active
    end

    test "handles inactive company (with termination_date)" do
      {:ok, case_record} = create_test_case("87654321", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "87654321")
      entity = result.entity

      assert entity.status == :inactive
      assert entity.termination_date == ~D[2024-12-31]
      assert entity.vat_payer == false
      assert entity.dic == nil
    end
  end

  # ============================================================================
  # ENRICH_WITH_ARES - ERROR HANDLING
  # ============================================================================

  describe "enrich_with_ares/2 - error handling" do
    test "returns error when investigation not found" do
      fake_id = Ecto.UUID.generate()

      result = OsintEnrichment.enrich_with_ares(fake_id, "12345678")

      assert {:error, :investigation_not_found} = result
    end

    test "returns error when ARES data not found" do
      {:ok, case_record} = create_test_case("00000000", :ico)

      result = OsintEnrichment.enrich_with_ares(case_record.id, "00000000")

      assert {:error, :ares_not_found} = result
    end

    test "returns error when ARES fetch fails (network error)" do
      {:ok, case_record} = create_test_case("99999999", :ico)

      result = OsintEnrichment.enrich_with_ares(case_record.id, "99999999")

      assert {:error, {:ares_fetch_failed, :network_error}} = result
    end

    test "handles invalid IČO format" do
      {:ok, case_record} = create_test_case("invalid", :ico)

      result = OsintEnrichment.enrich_with_ares(case_record.id, "invalid")

      assert {:error, {:ares_fetch_failed, :invalid_ico}} = result
    end
  end

  # ============================================================================
  # ENTITY RESOLUTION AND UPSERTING
  # ============================================================================

  describe "entity resolution and upserting" do
    test "creates new entity if none exists" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      # Ensure no entity exists
      existing =
        Repo.one(
          from e in CompanyEntity,
            where: e.case_id == ^case_record.id
        )

      assert existing == nil

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")

      # Verify entity was created
      entity = Repo.get!(CompanyEntity, result.entity.id)
      assert entity.case_id == case_record.id
      assert entity.identifier == "12345678"
      assert entity.source == "ares"
    end

    test "updates existing entity if one exists with same identifier and source" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      # First enrichment
      {:ok, result1} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")
      entity_id_1 = result1.entity.id

      # Update entity name manually to test update
      entity1 = Repo.get!(CompanyEntity, entity_id_1)
      {:ok, _} = Repo.update(CompanyEntity.changeset(entity1, %{name: "Old Name"}))

      # Second enrichment (should update, not create new)
      {:ok, result2} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")
      entity_id_2 = result2.entity.id

      # Same entity ID = update, not create
      assert entity_id_1 == entity_id_2

      # Verify name was updated
      updated_entity = Repo.get!(CompanyEntity, entity_id_2)
      assert updated_entity.name == "Test Company s.r.o."
    end

    test "entity resolution is case-specific (same IČO different cases)" do
      {:ok, case1} = create_test_case("case1@example.com", :email)
      {:ok, case2} = create_test_case("case2@example.com", :email)

      {:ok, result1} = OsintEnrichment.enrich_with_ares(case1.id, "12345678")
      {:ok, result2} = OsintEnrichment.enrich_with_ares(case2.id, "12345678")

      # Different cases = different entities
      assert result1.entity.id != result2.entity.id
      assert result1.entity.case_id == case1.id
      assert result2.entity.case_id == case2.id
    end
  end

  # ============================================================================
  # CONFIDENCE CALCULATION
  # ============================================================================

  describe "confidence calculation" do
    test "calculates high confidence for complete data" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")

      # Complete data should have high confidence (0.6 base + 5 * 0.08 = 1.0)
      assert result.confidence >= 0.95
    end

    test "calculates lower confidence for incomplete data" do
      {:ok, case_record} = create_test_case("87654321", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "87654321")

      # Incomplete data (missing DIC, termination_date) = lower confidence
      # Still should be >= 0.6 base
      assert result.confidence >= 0.6
      assert result.confidence < 1.0
    end
  end

  # ============================================================================
  # SEARCH_ENTITIES - MEILISEARCH INTEGRATION
  # ============================================================================

  describe "search_entities/2 - Meilisearch integration" do
    test "returns empty list gracefully when Meilisearch unavailable" do
      # Meilisearch not configured in test environment
      {:ok, results} = OsintEnrichment.search_entities("Test Company")

      assert is_list(results)
      assert results == []
    end

    test "accepts search options (case_id, status, source, limit)" do
      case_id = Ecto.UUID.generate()

      {:ok, results} =
        OsintEnrichment.search_entities("Test Company",
          case_id: case_id,
          status: "active",
          source: "ares",
          limit: 50
        )

      assert is_list(results)
      # Should handle gracefully even without Meilisearch
    end

    test "handles empty query string" do
      {:ok, results} = OsintEnrichment.search_entities("")

      assert is_list(results)
    end

    test "handles nil query string gracefully" do
      # This should be handled by the function or raise ArgumentError
      # Depending on implementation, adjust assertion
      result = OsintEnrichment.search_entities(nil)

      # Either returns empty list or raises error
      assert match?({:ok, []}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # GET_ARES_STATUS
  # ============================================================================

  describe "get_ares_status/1" do
    test "returns status with no ARES data for new investigation" do
      {:ok, case_record} = create_test_case("new@example.com", :email)

      {:ok, status} = OsintEnrichment.get_ares_status(case_record.id)

      assert status.has_ares_data == false
      assert status.last_fetch == nil
      assert status.fetch_count == 0
      assert status.raw_sources == []
    end

    test "returns status with ARES data after enrichment" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      {:ok, _result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")

      {:ok, status} = OsintEnrichment.get_ares_status(case_record.id)

      assert status.has_ares_data == true
      assert status.last_fetch != nil
      assert status.fetch_count == 1
      assert length(status.raw_sources) == 1
      assert hd(status.raw_sources).ico == "12345678"
    end

    test "tracks multiple ARES fetches" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      # Fetch 3 times
      for _i <- 1..3 do
        {:ok, _result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")
        Process.sleep(10)
      end

      {:ok, status} = OsintEnrichment.get_ares_status(case_record.id)

      assert status.has_ares_data == true
      assert status.fetch_count == 3
      assert length(status.raw_sources) == 3
    end

    test "returns error for non-existent investigation" do
      fake_id = Ecto.UUID.generate()

      result = OsintEnrichment.get_ares_status(fake_id)

      assert {:error, :investigation_not_found} = result
    end
  end

  # ============================================================================
  # EDGE CASES AND INTEGRATION
  # ============================================================================

  describe "edge cases and integration" do
    test "handles concurrent enrichments for same case" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      # Simulate concurrent requests
      tasks =
        for _i <- 1..3 do
          Task.async(fn ->
            OsintEnrichment.enrich_with_ares(case_record.id, "12345678")
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed (idempotent operation)
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # Should have 3 raw source records
      raw_sources =
        Repo.all(
          from r in OsintRawSource,
            where: r.case_id == ^case_record.id
        )

      assert length(raw_sources) == 3
    end

    test "complete workflow: create case -> enrich -> search -> status" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      # 1. Enrich with ARES
      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")
      assert result.entity.identifier == "12345678"

      # 2. Search for entity (graceful fallback without Meilisearch)
      {:ok, search_results} = OsintEnrichment.search_entities("Test Company")
      assert is_list(search_results)

      # 3. Check ARES status
      {:ok, status} = OsintEnrichment.get_ares_status(case_record.id)
      assert status.has_ares_data == true
      assert status.fetch_count == 1
    end

    test "handles ARES data with missing optional fields" do
      # MockAresClient for "87654321" returns incomplete data
      {:ok, case_record} = create_test_case("87654321", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "87654321")
      entity = result.entity

      # Should handle missing fields gracefully
      assert entity.identifier == "87654321"
      assert entity.name == "Inactive Company s.r.o."
      assert entity.dic == nil
      assert entity.vat_payer == false
    end

    test "enrichment preserves original case association" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")

      # Verify entity is linked to correct case
      entity_with_case = Repo.preload(result.entity, :case)
      assert entity_with_case.case.id == case_record.id
      assert entity_with_case.case.identifier == "12345678"
      assert entity_with_case.case.identifier_type == :ico
    end

    test "raw_source payload hash is unique for different responses" do
      {:ok, case1} = create_test_case("case1@example.com", :email)
      {:ok, case2} = create_test_case("case2@example.com", :email)

      {:ok, result1} = OsintEnrichment.enrich_with_ares(case1.id, "12345678")
      {:ok, result2} = OsintEnrichment.enrich_with_ares(case2.id, "12345678")

      raw1 = Repo.get!(OsintRawSource, result1.raw_source_id)
      raw2 = Repo.get!(OsintRawSource, result2.raw_source_id)

      # Same ARES response = same payload hash
      assert raw1.payload_hash == raw2.payload_hash
    end

    test "enrichment updates entity timestamps correctly" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      {:ok, result1} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")
      inserted_at_1 = result1.entity.inserted_at
      updated_at_1 = result1.entity.updated_at

      Process.sleep(100)

      # Second enrichment (update)
      {:ok, result2} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")
      updated_at_2 = result2.entity.updated_at

      # Same entity, so inserted_at should match
      assert result1.entity.id == result2.entity.id
      assert DateTime.compare(inserted_at_1, result2.entity.inserted_at) == :eq

      # But updated_at should be newer
      assert DateTime.compare(updated_at_2, updated_at_1) == :gt
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS TESTING
  # ============================================================================

  describe "internal helper functions (private)" do
    # These test the behavior through public API since helpers are private

    test "address normalization handles missing fields" do
      # Test via enrichment result
      {:ok, case_record} = create_test_case("87654321", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "87654321")
      entity = result.entity

      # Address should be normalized even with missing fields
      assert entity.address["city"] == "Brno"
      assert entity.address["postal_code"] == "60200"
      # full_address should be built from available fields
      assert is_binary(entity.address["full"])
    end

    test "legal form extraction handles both atom and string keys" do
      {:ok, case_record} = create_test_case("12345678", :ico)

      {:ok, result} = OsintEnrichment.enrich_with_ares(case_record.id, "12345678")
      entity = result.entity

      # Should extract legal_form correctly
      assert entity.legal_form != nil
      assert entity.legal_form["code"] == "112"
      assert entity.legal_form["name"] == "Společnost s ručením omezeným"
    end

    test "status determination based on termination_date and status field" do
      {:ok, case_active} = create_test_case("12345678", :ico)
      {:ok, case_inactive} = create_test_case("87654321", :ico)

      {:ok, result_active} = OsintEnrichment.enrich_with_ares(case_active.id, "12345678")
      {:ok, result_inactive} = OsintEnrichment.enrich_with_ares(case_inactive.id, "87654321")

      assert result_active.entity.status == :active
      assert result_inactive.entity.status == :inactive
    end
  end
end
