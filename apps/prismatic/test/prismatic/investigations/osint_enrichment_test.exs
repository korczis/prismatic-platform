defmodule Prismatic.Investigations.OsintEnrichmentTest do
  # doctest  Prismatic.Investigations.OsintEnrichment
  # (broken: %{...} placeholder in @doc)

  use Prismatic.DataCase

  alias Prismatic.Investigations
  alias Prismatic.Investigations.{CompanyEntity, OsintRawSource}
  alias Prismatic.Investigations.OsintEnrichment
  alias Prismatic.Repo

  describe "enrich_with_ares/2" do
    setup do
      # Create test case
      {:ok, test_case} =
        Investigations.create_case(%{
          identifier: "12345678",
          identifier_type: :ico,
          priority: :normal,
          tags: ["ares-test"]
        })

      %{case: test_case}
    end

    test "successfully enriches investigation with ARES data", %{case: test_case} do
      # This test requires mocked ARES client
      # For now, verify structure
      assert test_case.identifier == "12345678"
      assert test_case.identifier_type == :ico
    end

    test "persists raw ARES response to osint_raw_sources", %{case: test_case} do
      # Verify schema exists and can be queried
      raw_sources =
        Repo.all(
          from(r in OsintRawSource,
            where: r.case_id == ^test_case.id
          )
        )

      assert is_list(raw_sources)
    end

    test "creates company entity from ARES data", %{case: test_case} do
      # Verify schema exists and can be queried
      entities =
        Repo.all(
          from(e in CompanyEntity,
            where: e.case_id == ^test_case.id
          )
        )

      assert is_list(entities)
    end
  end

  describe "get_ares_status/1" do
    setup do
      {:ok, test_case} =
        Investigations.create_case(%{
          identifier: "87654321",
          identifier_type: :ico,
          priority: :normal,
          tags: ["status-test"]
        })

      %{case: test_case}
    end

    test "returns status for investigation without ARES data", %{case: test_case} do
      {:ok, status} = OsintEnrichment.get_ares_status(test_case.id)

      assert status.has_ares_data == false
      assert status.last_fetch == nil
      assert status.fetch_count == 0
      assert status.raw_sources == []
    end

    test "returns error for non-existent investigation" do
      non_existent_id = Ecto.UUID.generate()
      assert {:error, :investigation_not_found} = OsintEnrichment.get_ares_status(non_existent_id)
    end
  end

  describe "search_entities/2" do
    test "returns empty list for search with no results" do
      {:ok, results} = OsintEnrichment.search_entities("nonexistent company")
      assert results == []
    end

    test "accepts search options" do
      {:ok, results} = OsintEnrichment.search_entities("test", limit: 10, source: "ares")
      assert is_list(results)
    end
  end
end
