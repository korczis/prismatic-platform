defmodule PrismaticVisitorIntelligence.GDPR.DataExportServiceTest do
  @moduledoc """
  Comprehensive tests for GDPR Article 15 (Right to Access) and Article 20 (Data Portability).

  Tests the data export functionality with multiple output formats.
  """

  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.GDPR.DataExportService

  @test_visitor "export_test_visitor_#{:rand.uniform(100_000)}"

  setup do
    # export_all/3 and execute_erasure/2 read and delete visitor rows in
    # Postgres. An explicit checkout keeps this async test on its own
    # connection, whatever sandbox mode another app's test_helper has set.
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)

    cleanup_test_data(@test_visitor)

    on_exit(fn ->
      cleanup_test_data(@test_visitor)
    end)

    {:ok, visitor_id: @test_visitor}
  end

  describe "export_all/2 with JSON format" do
    test "exports complete visitor data package", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      result = DataExportService.export_all(visitor_id, :json)

      assert {:ok, package} = result
      assert package.visitor_id == visitor_id
      assert package.format == :json
      assert %DateTime{} = package.exported_at
    end

    test "includes all required data categories", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      {:ok, package} = DataExportService.export_all(visitor_id, :json)

      assert Map.has_key?(package.data, :profile)
      assert Map.has_key?(package.data, :events)
      assert Map.has_key?(package.data, :inferences)
      assert Map.has_key?(package.data, :consent_history)
      assert Map.has_key?(package.data, :data_categories)
      assert Map.has_key?(package.data, :processing_purposes)
      assert Map.has_key?(package.data, :retention_policy)
    end

    test "includes metadata with export statistics", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      {:ok, package} = DataExportService.export_all(visitor_id, :json)

      assert Map.has_key?(package.metadata, :total_events)
      assert Map.has_key?(package.metadata, :total_inferences)
      assert Map.has_key?(package.metadata, :export_version)
      assert is_integer(package.metadata.total_events)
      assert is_integer(package.metadata.total_inferences)
    end

    test "removes internal fields from exported data", %{visitor_id: visitor_id} do
      # Setup data with internal fields
      Cache.put(:visitor_sessions, visitor_id, %{
        session_id: "test",
        _id: "internal_id",
        _rev: "revision",
        _internal_score: 0.5
      })

      {:ok, package} = DataExportService.export_all(visitor_id, :json)

      # Profile should not contain internal fields
      profile = package.data.profile
      refute Map.has_key?(profile, :_id)
      refute Map.has_key?(profile, :_rev)
      refute Map.has_key?(profile, :_internal_score)
    end
  end

  describe "export_all/2 with CSV format" do
    test "exports data in CSV format", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      result = DataExportService.export_all(visitor_id, :csv)

      assert {:ok, package} = result
      assert package.format == :csv
      assert is_binary(package.data)
    end

    test "CSV output contains header row", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      {:ok, package} = DataExportService.export_all(visitor_id, :csv)

      # First line should be header
      [header | _] = String.split(package.data, "\n")
      assert String.contains?(header, "Category")
      assert String.contains?(header, "Field")
      assert String.contains?(header, "Value")
    end
  end

  describe "export_all/2 with PDF format" do
    test "returns PDF format marker", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      result = DataExportService.export_all(visitor_id, :pdf)

      assert {:ok, package} = result
      assert package.format == :pdf
      # PDF is placeholder for now
      assert is_binary(package.data)
    end
  end

  describe "export_all/2 error handling" do
    test "returns error for visitor with no data" do
      result = DataExportService.export_all("nonexistent_visitor", :json)

      assert {:error, :no_data_found} = result
    end
  end

  describe "verify_export_authorization/2" do
    test "accepts valid export token for matching visitor" do
      visitor_id = "auth_export_test"

      {:ok, token} = DataExportService.generate_export_token(visitor_id)

      assert DataExportService.verify_export_authorization(token, visitor_id) == true
    end

    test "rejects token for different visitor" do
      visitor1 = "export_auth_1"
      visitor2 = "export_auth_2"

      {:ok, token} = DataExportService.generate_export_token(visitor1)

      assert DataExportService.verify_export_authorization(token, visitor2) == false
    end

    test "rejects a deletion-authorization token, even for the matching visitor (per-purpose salt isolation)" do
      # Regression: this endpoint used to accept ANY subject-authorization
      # token regardless of which self-service flow it was issued for — a
      # leaked "export my data" link doubled as an erasure authorization.
      # Export and deletion tokens are now signed with distinct
      # Plug.Crypto salts, so cross-purpose tokens are rejected outright.
      visitor_id = "cross_purpose_test"

      {:ok, deletion_token} =
        PrismaticVisitorIntelligence.GDPR.DataDeletionService.generate_deletion_token(visitor_id)

      assert DataExportService.verify_export_authorization(deletion_token, visitor_id) == false
    end
  end

  describe "data categories and purposes" do
    test "data_categories contains required GDPR information", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      {:ok, package} = DataExportService.export_all(visitor_id, :json)

      categories = package.data.data_categories
      assert is_list(categories)
      assert categories != []

      # Each category should have required fields
      Enum.each(categories, fn cat ->
        assert Map.has_key?(cat, :category)
        assert Map.has_key?(cat, :examples)
      end)
    end

    test "processing_purposes includes legal basis", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      {:ok, package} = DataExportService.export_all(visitor_id, :json)

      purposes = package.data.processing_purposes
      assert is_list(purposes)

      # Each purpose should specify legal basis
      Enum.each(purposes, fn purpose ->
        assert Map.has_key?(purpose, :purpose)
        assert Map.has_key?(purpose, :legal_basis)
        assert Map.has_key?(purpose, :description)
      end)
    end

    test "retention_policy specifies all data types", %{visitor_id: visitor_id} do
      setup_test_visitor_data(visitor_id)

      {:ok, package} = DataExportService.export_all(visitor_id, :json)

      retention = package.data.retention_policy
      assert is_map(retention)

      # Should include key retention periods
      assert Map.has_key?(retention, :visitor_data)
      assert Map.has_key?(retention, :consent_records)
    end
  end

  describe "inference formatting" do
    test "inferences include confidence explanation", %{visitor_id: visitor_id} do
      # Setup visitor with enrichment data containing inferences
      Cache.put(:visitor_enrichment_cache, visitor_id, %{
        company: %{industry: "Technology", industry_confidence: 0.85},
        person: %{role: "Developer", role_confidence: 0.72}
      })

      {:ok, package} = DataExportService.export_all(visitor_id, :json)

      inferences = package.data.inferences

      Enum.each(inferences, fn inf ->
        assert Map.has_key?(inf, :type)
        assert Map.has_key?(inf, :value)
        assert Map.has_key?(inf, :confidence)
        assert Map.has_key?(inf, :confidence_numeric)
        assert Map.has_key?(inf, :explanation)

        # Confidence should be human-readable
        assert is_binary(inf.confidence)
        assert String.contains?(inf.confidence, "%")
      end)
    end
  end

  # Helper functions

  defp setup_test_visitor_data(visitor_id) do
    # Setup consent record
    ConsentManager.record_consent(%{
      fingerprint: visitor_id,
      categories: ["analytics"],
      created_at: DateTime.utc_now(),
      version: "1.0"
    })

    # Setup session data
    Cache.put(:visitor_sessions, visitor_id, %{
      visitor_id: visitor_id,
      session_id: "test_session_#{:rand.uniform(10_000)}",
      events: [
        %{type: "pageview", timestamp: DateTime.utc_now(), url: "/test"}
      ]
    })

    # Setup enrichment data
    Cache.put(:visitor_enrichment_cache, visitor_id, %{
      company: %{name: "Test Company", industry: "Technology"},
      created_at: DateTime.utc_now()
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
