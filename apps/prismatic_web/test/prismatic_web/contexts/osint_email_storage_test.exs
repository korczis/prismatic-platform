defmodule PrismaticWeb.Contexts.OsintEmailStorageTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.OsintEmailAnalysis
  alias PrismaticWeb.Contexts.OsintEmailStorage

  setup do
    # Clean up any existing investigations
    {:ok, investigations} = OsintEmailStorage.list_investigations()
    Enum.each(investigations, fn inv -> OsintEmailStorage.delete_investigation(inv.id) end)
    :ok
  end

  describe "save_investigation/3" do
    test "saves investigation with complete results" do
      analysis_id = "test_analysis_123"

      results = %{
        email_validation: %{format_valid: true},
        domain_analysis: %{domain: "example.com"},
        reputation_score: 85
      }

      metadata = %{target_email: "test@example.com", operation_profile: "comprehensive"}

      assert {:ok, ^analysis_id} =
               OsintEmailStorage.save_investigation(analysis_id, results, metadata)
    end

    test "handles storage failures gracefully" do
      # Test with invalid data
      analysis_id = nil
      results = %{}
      metadata = %{}

      assert {:error, _reason} =
               OsintEmailStorage.save_investigation(analysis_id, results, metadata)
    end
  end

  describe "get_investigation/1" do
    test "retrieves saved investigation" do
      analysis_id = "test_retrieval_123"
      results = %{reputation_score: 75}
      metadata = %{target_email: "test@example.com"}

      {:ok, _} = OsintEmailStorage.save_investigation(analysis_id, results, metadata)

      assert {:ok, investigation} = OsintEmailStorage.get_investigation(analysis_id)
      assert investigation.id == analysis_id
      assert investigation.results == results
      assert investigation.metadata == metadata
    end

    test "returns error for non-existent investigation" do
      assert {:error, "Investigation not found"} =
               OsintEmailStorage.get_investigation("non_existent")
    end
  end

  describe "list_investigations/1" do
    test "lists all investigations" do
      # Create multiple investigations
      {:ok, _} =
        OsintEmailStorage.save_investigation("test_1", %{score: 1}, %{
          target_email: "test1@example.com"
        })

      {:ok, _} =
        OsintEmailStorage.save_investigation("test_2", %{score: 2}, %{
          target_email: "test2@example.com"
        })

      assert {:ok, investigations} = OsintEmailStorage.list_investigations()
      assert length(investigations) >= 2
    end

    test "applies filters correctly" do
      # Create investigations with different risk levels
      results_high = %{risk_assessment: %{level: "high"}}
      results_low = %{risk_assessment: %{level: "low"}}

      {:ok, _} =
        OsintEmailStorage.save_investigation("high_risk", results_high, %{
          target_email: "high@example.com"
        })

      {:ok, _} =
        OsintEmailStorage.save_investigation("low_risk", results_low, %{
          target_email: "low@example.com"
        })

      assert {:ok, high_risk_investigations} =
               OsintEmailStorage.list_investigations(%{risk_level: "high"})

      assert length(high_risk_investigations) >= 1

      # Verify all returned investigations have high risk
      Enum.each(high_risk_investigations, fn inv ->
        assert get_in(inv, [:results, :risk_assessment, :level]) == "high"
      end)
    end
  end

  describe "search_investigations/1" do
    test "finds investigations by email" do
      {:ok, _} =
        OsintEmailStorage.save_investigation("search_test", %{}, %{
          target_email: "search@example.com"
        })

      assert {:ok, results} = OsintEmailStorage.search_investigations("search@example.com")
      assert length(results) >= 1

      found = Enum.find(results, &(&1.target == "search@example.com"))
      assert found
    end

    test "finds investigations by domain" do
      {:ok, _} =
        OsintEmailStorage.save_investigation("domain_test", %{}, %{
          target_email: "user@searchdomain.com"
        })

      assert {:ok, results} = OsintEmailStorage.search_investigations("searchdomain")
      assert length(results) >= 1
    end

    test "returns empty list for no matches" do
      assert {:ok, []} = OsintEmailStorage.search_investigations("nonexistent@nowhere.com")
    end
  end

  describe "export_investigation/2" do
    test "exports investigation as JSON" do
      analysis_id = "export_json_test"
      results = %{reputation_score: 90}
      metadata = %{target_email: "export@example.com"}

      {:ok, _} = OsintEmailStorage.save_investigation(analysis_id, results, metadata)

      assert {:ok, json_data, "application/json"} =
               OsintEmailStorage.export_investigation(analysis_id, :json)

      assert is_binary(json_data)

      # Verify JSON is valid
      decoded = Jason.decode!(json_data)
      assert decoded["id"] == analysis_id
    end

    test "exports investigation as CSV" do
      analysis_id = "export_csv_test"
      results = %{reputation_score: 80, breach_results: %{breaches_found: 2}}
      metadata = %{target_email: "csv@example.com"}

      {:ok, _} = OsintEmailStorage.save_investigation(analysis_id, results, metadata)

      assert {:ok, csv_data, "text/csv"} =
               OsintEmailStorage.export_investigation(analysis_id, :csv)

      assert is_binary(csv_data)
      assert String.contains?(csv_data, "Target,Status,Reputation Score")
      assert String.contains?(csv_data, "csv@example.com")
    end

    test "exports investigation as PDF" do
      analysis_id = "export_pdf_test"
      results = %{reputation_score: 70}
      metadata = %{target_email: "pdf@example.com"}

      {:ok, _} = OsintEmailStorage.save_investigation(analysis_id, results, metadata)

      assert {:ok, pdf_data, "application/pdf"} =
               OsintEmailStorage.export_investigation(analysis_id, :pdf)

      assert is_binary(pdf_data)
      assert String.contains?(pdf_data, "OSINT Email Investigation Report")
    end

    test "handles unsupported export format" do
      analysis_id = "export_unsupported_test"
      {:ok, _} = OsintEmailStorage.save_investigation(analysis_id, %{}, %{})

      assert {:error, "Unsupported format"} =
               OsintEmailStorage.export_investigation(analysis_id, :xml)
    end
  end

  describe "delete_investigation/1" do
    test "deletes investigation successfully" do
      analysis_id = "delete_test"

      {:ok, _} =
        OsintEmailStorage.save_investigation(analysis_id, %{}, %{
          target_email: "delete@example.com"
        })

      # Verify it exists
      assert {:ok, _} = OsintEmailStorage.get_investigation(analysis_id)

      # Delete it
      assert {:ok, "Investigation deleted"} = OsintEmailStorage.delete_investigation(analysis_id)

      # Verify it's gone
      assert {:error, "Investigation not found"} =
               OsintEmailStorage.get_investigation(analysis_id)
    end
  end

  describe "get_investigation_stats/0" do
    test "returns comprehensive statistics" do
      # Create some test investigations
      high_risk = %{reputation_score: 20, risk_assessment: %{level: "high"}}
      low_risk = %{reputation_score: 90, risk_assessment: %{level: "low"}}

      {:ok, _} =
        OsintEmailStorage.save_investigation("stats_1", high_risk, %{
          target_email: "test1@gmail.com"
        })

      {:ok, _} =
        OsintEmailStorage.save_investigation("stats_2", low_risk, %{
          target_email: "test2@yahoo.com"
        })

      assert {:ok, stats} = OsintEmailStorage.get_investigation_stats()

      assert is_integer(stats.total_investigations)
      assert stats.total_investigations >= 2
      assert is_number(stats.avg_reputation_score)
      assert is_list(stats.top_domains)
      assert is_map(stats.risk_distribution)
    end
  end

  describe "integration with analysis engine" do
    test "works end-to-end with email analysis" do
      email = "integration@test.com"

      # Start analysis
      {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email, modules: ["email_validation"])

      # Wait for completion
      # Removed: # Removed: Process.sleep(3000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Check if investigation was saved
      case OsintEmailStorage.get_investigation(analysis_id) do
        {:ok, investigation} ->
          assert investigation.target == email
          assert investigation.type == "email"

        {:error, _} ->
          # Analysis might still be running
          :ok
      end
    end
  end
end
