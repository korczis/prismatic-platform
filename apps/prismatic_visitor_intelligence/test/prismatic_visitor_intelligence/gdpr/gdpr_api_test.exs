defmodule PrismaticVisitorIntelligence.GDPR.APITest do
  @moduledoc """
  Comprehensive tests for the GDPR API module.

  Tests all GDPR data subject rights: access, erasure, portability, consent management.
  """

  # Synchronous: every test starts the named SuppressionList process (see
  # setup). Two async modules sharing that one name would stop it under each
  # other when the owning test exits.
  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.GDPR.API
  alias PrismaticVisitorIntelligence.GDPR.DataDeletionService
  alias PrismaticVisitorIntelligence.GDPR.DataExportService
  alias PrismaticVisitorIntelligence.GDPR.SuppressionList

  @test_visitor "api_test_visitor_#{:rand.uniform(100_000)}"

  setup do
    # export_all/3 and execute_erasure/2 read and delete visitor rows in
    # Postgres. An explicit checkout gives this test its own connection,
    # whatever sandbox mode another app's test_helper has set.
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)

    # delete_data/2 adds the subject to SuppressionList, which this app's
    # supervision tree does not start (pre-existing gap, see
    # token_forgery_test.exs). Started per test so it never outlives the test.
    start_supervised!(SuppressionList)

    cleanup_test_data(@test_visitor)

    on_exit(fn ->
      cleanup_test_data(@test_visitor)
    end)

    {:ok, visitor_id: @test_visitor}
  end

  describe "delete_data/2 - Article 17 Right to Erasure" do
    test "successfully erases all visitor data with valid token", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)
      {:ok, token} = DataDeletionService.generate_deletion_token(visitor_id)

      result = API.delete_data(visitor_id, token)

      assert {:ok, response} = result
      assert response.success == true
      assert response.visitor_id == visitor_id
      assert is_binary(response.deleted_at)
      assert is_binary(response.confirmation_token)
      assert response.message == "All personal data has been permanently erased"
    end

    test "returns unauthorized error with invalid token", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      result = API.delete_data(visitor_id, "invalid_token")

      assert {:error, :unauthorized} = result
    end

    test "returns unauthorized when token belongs to different visitor", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)
      {:ok, token} = DataDeletionService.generate_deletion_token("other_visitor")

      result = API.delete_data(visitor_id, token)

      assert {:error, :unauthorized} = result
    end

    test "includes deletion counts in response", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)
      {:ok, token} = DataDeletionService.generate_deletion_token(visitor_id)

      {:ok, response} = API.delete_data(visitor_id, token)

      assert is_map(response.deleted_records)
      assert Map.has_key?(response.deleted_records, :consent_records)
      assert Map.has_key?(response.deleted_records, :cache_entries)
    end

    test "reports whether the visitor was added to the suppression list", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)
      {:ok, token} = DataDeletionService.generate_deletion_token(visitor_id)
      :ok = stop_supervised(SuppressionList)

      assert {:ok, response} = API.delete_data(visitor_id, token)
      assert response.suppression_added == false
    end
  end

  describe "export_data/3 - Article 15/20 Right to Access/Portability" do
    test "exports all visitor data in JSON format", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)
      {:ok, token} = DataExportService.generate_export_token(visitor_id)

      result = API.export_data(visitor_id, :json, token)

      assert {:ok, package} = result
      assert package.visitor_id == visitor_id
      assert package.format == :json
      assert is_map(package.data)
    end

    test "exports data in CSV format", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)
      {:ok, token} = DataExportService.generate_export_token(visitor_id)

      result = API.export_data(visitor_id, :csv, token)

      assert {:ok, package} = result
      assert package.format == :csv
    end

    test "returns unauthorized error with invalid token", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      result = API.export_data(visitor_id, :json, "invalid_token")

      assert {:error, :unauthorized} = result
    end

    test "returns unauthorized for a deletion-authorization token (per-purpose salt isolation)", %{
      visitor_id: visitor_id
    } do
      # Regression: a token minted for the destructive Article 17 erasure
      # flow must not also authorize the read-only Article 15/20 export
      # flow — see the same fix in DataExportService.verify_export_authorization/2.
      setup_test_visitor_data(visitor_id)
      {:ok, deletion_token} = DataDeletionService.generate_deletion_token(visitor_id)

      result = API.export_data(visitor_id, :json, deletion_token)

      assert {:error, :unauthorized} = result
    end

    test "returns no_data_found for visitor without data" do
      {:ok, token} = DataExportService.generate_export_token("nonexistent_visitor")

      result = API.export_data("nonexistent_visitor", :json, token)

      assert {:error, :no_data_found} = result
    end
  end

  describe "grant_consent/2 - Article 7 Consent" do
    # Regression: grant_consent/2 previously built a %{categories: ...,
    # created_at: ...} map and read those same nonexistent field names back
    # off the returned %ComplianceConsent{} struct, which raised a KeyError
    # on every real call. The struct only has discrete
    # :essential/:analytics/:enrichment/:marketing booleans (no free-form
    # :categories list) and a :consent_timestamp (no :created_at), so these
    # tests now assert the real, correct contract instead of the fabricated
    # pass-through one: unrecognized category strings (e.g. "functional",
    # "necessary") are silently not granted, and :essential is always
    # granted regardless of the requested list — it is the
    # "strictly necessary" cookie category, which does not require opt-in.
    test "successfully records consent for visitor", %{visitor_id: visitor_id} do
      categories = ["analytics", "enrichment", "marketing"]

      result = API.grant_consent(visitor_id, categories)

      assert {:ok, response} = result
      assert response.success == true
      assert response.visitor_id == visitor_id
      assert response.consent_granted == ["essential" | categories]
      assert is_binary(response.granted_at)
    end

    test "records consent with a single recognized category", %{visitor_id: visitor_id} do
      result = API.grant_consent(visitor_id, ["marketing"])

      assert {:ok, response} = result
      assert response.consent_granted == ["essential", "marketing"]
    end

    test "handles empty categories list (essential still granted by default)", %{
      visitor_id: visitor_id
    } do
      result = API.grant_consent(visitor_id, [])

      assert {:ok, response} = result
      assert response.consent_granted == ["essential"]
    end
  end

  describe "revoke_consent/1 - Article 7(3) Right to Withdraw" do
    test "successfully revokes consent for visitor", %{visitor_id: visitor_id} do
      # First grant consent
      API.grant_consent(visitor_id, ["analytics"])

      # Then revoke
      result = API.revoke_consent(visitor_id)

      assert {:ok, response} = result
      assert response.success == true
      assert response.visitor_id == visitor_id
      assert response.message == "Consent has been revoked"
      assert is_binary(response.revoked_at)
    end

    test "handles revoking non-existent consent gracefully", %{visitor_id: visitor_id} do
      # Don't grant consent first
      result = API.revoke_consent(visitor_id)

      # Should still succeed (idempotent)
      assert {:ok, _response} = result
    end
  end

  describe "get_consent_status/1 - Consent Status Query" do
    test "returns consent details when consent exists", %{visitor_id: visitor_id} do
      categories = ["analytics", "marketing"]
      API.grant_consent(visitor_id, categories)

      result = API.get_consent_status(visitor_id)

      assert {:ok, status} = result
      assert status.visitor_id == visitor_id
      assert status.has_consent == true
      # essential is always granted alongside whatever was explicitly
      # requested — see the comment on the "grant_consent/2" describe block.
      assert status.categories == ["essential" | categories]
      assert is_binary(status.granted_at)
    end

    test "returns no consent status when consent not found", %{visitor_id: visitor_id} do
      result = API.get_consent_status(visitor_id)

      assert {:ok, status} = result
      assert status.has_consent == false
      assert status.categories == []
      assert status.message == "No consent on record"
    end

    test "returns correct status after consent revocation", %{visitor_id: visitor_id} do
      # Grant then revoke
      API.grant_consent(visitor_id, ["analytics"])
      API.revoke_consent(visitor_id)

      result = API.get_consent_status(visitor_id)

      assert {:ok, status} = result
      assert status.has_consent == false
    end
  end

  describe "consent lifecycle integration" do
    test "full consent lifecycle: grant -> check -> revoke -> check", %{visitor_id: visitor_id} do
      # 1. Initially no consent
      {:ok, status1} = API.get_consent_status(visitor_id)
      assert status1.has_consent == false

      # 2. Grant consent
      {:ok, _} = API.grant_consent(visitor_id, ["analytics", "functional"])

      # 3. Verify consent exists
      {:ok, status2} = API.get_consent_status(visitor_id)
      assert status2.has_consent == true
      assert "analytics" in status2.categories

      # 4. Revoke consent
      {:ok, _} = API.revoke_consent(visitor_id)

      # 5. Verify consent removed
      {:ok, status3} = API.get_consent_status(visitor_id)
      assert status3.has_consent == false
    end
  end

  describe "deletion and export integration" do
    test "export returns no_data after deletion", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)
      {:ok, export_token} = DataExportService.generate_export_token(visitor_id)
      {:ok, deletion_token} = DataDeletionService.generate_deletion_token(visitor_id)

      # First export - should have data
      {:ok, export1} = API.export_data(visitor_id, :json, export_token)
      assert is_map(export1.data.profile)

      # Delete data
      {:ok, _} = API.delete_data(visitor_id, deletion_token)

      # Export after deletion - no data
      {:ok, new_export_token} = DataExportService.generate_export_token(visitor_id)
      result = API.export_data(visitor_id, :json, new_export_token)

      assert {:error, :no_data_found} = result
    end
  end

  # Helper functions

  defp setup_test_visitor_data(visitor_id) do
    ConsentManager.record_consent(%{
      fingerprint: visitor_id,
      categories: ["analytics"],
      created_at: DateTime.utc_now(),
      version: "1.0"
    })

    Cache.put(:visitor_sessions, visitor_id, %{
      visitor_id: visitor_id,
      session_id: "test_session"
    })
  end

  defp cleanup_test_data(visitor_id) do
    try do
      ConsentManager.revoke_consent(visitor_id)
    rescue
      _ -> :ok
    end

    Cache.delete(:visitor_sessions, visitor_id)
    Cache.delete(:visitor_enrichment_cache, visitor_id)
    Cache.delete(:visitor_company_profiles, visitor_id)
  end
end
