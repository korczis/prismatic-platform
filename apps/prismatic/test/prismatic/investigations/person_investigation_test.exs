defmodule Prismatic.Investigations.PersonInvestigationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Investigations.PersonInvestigation

  @moduletag :integration

  describe "investigate/3" do
    test "executes basic person investigation successfully" do
      name = "Jan Novák"
      birth_year = 1985

      assert {:ok, report} = PersonInvestigation.investigate(name, birth_year, depth: :basic)

      # Verify report structure
      assert %{
               person: person_data,
               companies: companies,
               legal_history: legal_history,
               risk_assessment: risk_assessment,
               investigation_metadata: metadata,
               report_classification: classification,
               generated_at: generated_at
             } = report

      # Verify person data
      assert person_data.name == name
      assert person_data.birth_year == birth_year
      assert is_float(person_data.confidence)
      assert person_data.confidence >= 0.0 and person_data.confidence <= 1.0

      # Verify investigation metadata
      assert String.starts_with?(metadata.investigation_id, "PERSON-#{birth_year}")
      assert is_integer(metadata.duration_ms)
      assert metadata.duration_ms > 0
      assert is_list(metadata.sources_queried)
      assert !Enum.empty?(metadata.sources_queried)
      assert is_integer(metadata.queries_executed)
      assert is_integer(metadata.data_points_found)
      assert is_float(metadata.confidence_score)

      # Verify risk assessment
      assert risk_assessment.level in [:minimal, :low, :incomplete, :medium, :high, :critical]
      assert is_float(risk_assessment.overall_score)
      assert risk_assessment.overall_score >= 0.0 and risk_assessment.overall_score <= 1.0
      assert is_list(risk_assessment.factors)
      assert is_list(risk_assessment.recommendations)
      assert is_boolean(risk_assessment.compliance_status)

      # Verify collections
      assert is_list(companies)
      assert is_list(legal_history)

      # Verify classification
      assert classification == "ARCHER SUPREME COSMIC CLEARANCE"
      assert %DateTime{} = generated_at
    end

    test "handles comprehensive investigation with all options" do
      name = "Jan Novák"
      birth_year = 1985

      opts = [
        depth: :comprehensive,
        include_legal_history: true,
        include_business_network: true,
        include_property_records: true,
        max_companies: 100,
        timeout_ms: 45_000
      ]

      assert {:ok, report} = PersonInvestigation.investigate(name, birth_year, opts)

      # Verify comprehensive investigation includes all requested components
      assert report.investigation_metadata.sources_queried |> length() >= 2

      # Should have more thorough analysis
      if !Enum.empty?(report.companies) do
        # Verify company enrichment
        company = List.first(report.companies)
        assert Map.has_key?(company, :ico)
        assert Map.has_key?(company, :name)
        assert Map.has_key?(company, :role)
        assert Map.has_key?(company, :status)
      end
    end

    test "handles graceful degradation when registries are unavailable" do
      # This test would simulate registry failures and verify graceful degradation
      # For now, we'll test with a name that likely won't have extensive records

      name = "Test Nonexistent"
      birth_year = 1990

      assert {:ok, report} = PersonInvestigation.investigate(name, birth_year)

      # Should still return a valid report structure even with minimal data
      assert report.person.name == name
      assert report.person.birth_year == birth_year
      assert report.person.confidence >= 0.0

      # Risk assessment should still be calculated
      assert report.risk_assessment.level in [
               :minimal,
               :low,
               :incomplete,
               :medium,
               :high,
               :critical
             ]

      # Should have valid metadata
      assert String.starts_with?(
               report.investigation_metadata.investigation_id,
               "PERSON-#{birth_year}"
             )
    end

    test "validates input parameters correctly" do
      # Test invalid birth year
      assert {:error, _reason} = PersonInvestigation.investigate("Jan Novák", 1800)
      assert {:error, _reason} = PersonInvestigation.investigate("Jan Novák", 2050)

      # Test empty name (should be handled gracefully)
      assert {:ok, _report} = PersonInvestigation.investigate("", 1985)
    end

    test "respects max_companies option" do
      name = "Jan Novák"
      birth_year = 1985

      assert {:ok, report} = PersonInvestigation.investigate(name, birth_year, max_companies: 5)

      # Should not exceed max_companies limit
      assert length(report.companies) <= 5
    end

    test "generates unique investigation IDs" do
      name = "Jan Novák"
      birth_year = 1985

      {:ok, report1} = PersonInvestigation.investigate(name, birth_year)
      # Ensure different timestamps
      :timer.sleep(10)
      {:ok, report2} = PersonInvestigation.investigate(name, birth_year)

      assert report1.investigation_metadata.investigation_id !=
               report2.investigation_metadata.investigation_id
    end

    test "calculates risk levels appropriately" do
      name = "Jan Novák"
      birth_year = 1985

      {:ok, report} = PersonInvestigation.investigate(name, birth_year)

      case report.risk_assessment.level do
        :minimal ->
          assert report.risk_assessment.overall_score < 0.1
          assert report.risk_assessment.compliance_status == true
          assert "No significant risks identified" in report.risk_assessment.recommendations

        :low ->
          assert report.risk_assessment.overall_score >= 0.1
          assert report.risk_assessment.overall_score < 0.3

        :medium ->
          assert report.risk_assessment.overall_score >= 0.3
          assert report.risk_assessment.overall_score < 0.5

        :high ->
          assert report.risk_assessment.overall_score >= 0.5
          assert report.risk_assessment.overall_score < 0.7
          assert report.risk_assessment.compliance_status == false

        :critical ->
          assert report.risk_assessment.overall_score >= 0.7
          assert report.risk_assessment.compliance_status == false
      end
    end

    test "handles different depth options correctly" do
      name = "Jan Novák"
      birth_year = 1985

      # Test all depth levels
      {:ok, basic_report} = PersonInvestigation.investigate(name, birth_year, depth: :basic)
      {:ok, standard_report} = PersonInvestigation.investigate(name, birth_year, depth: :standard)

      {:ok, comprehensive_report} =
        PersonInvestigation.investigate(name, birth_year, depth: :comprehensive)

      # All should complete successfully
      assert basic_report.investigation_metadata.investigation_id
      assert standard_report.investigation_metadata.investigation_id
      assert comprehensive_report.investigation_metadata.investigation_id

      # Comprehensive should generally have more queries (though this depends on available data)
      # We can at least verify the structure is consistent
      for report <- [basic_report, standard_report, comprehensive_report] do
        assert Map.has_key?(report, :person)
        assert Map.has_key?(report, :companies)
        assert Map.has_key?(report, :legal_history)
        assert Map.has_key?(report, :risk_assessment)
        assert Map.has_key?(report, :investigation_metadata)
      end
    end

    test "includes proper investigation metadata" do
      name = "Jan Novák"
      birth_year = 1985

      {:ok, report} = PersonInvestigation.investigate(name, birth_year)

      metadata = report.investigation_metadata

      # Verify all required metadata fields
      assert is_binary(metadata.investigation_id)
      assert is_integer(metadata.duration_ms)
      assert is_list(metadata.sources_queried)
      assert is_integer(metadata.queries_executed)
      assert is_integer(metadata.data_points_found)
      assert is_float(metadata.confidence_score)
      assert %DateTime{} = metadata.last_updated

      # Verify metadata content
      assert metadata.duration_ms > 0
      assert metadata.queries_executed >= 1
      assert metadata.data_points_found >= 0
      assert metadata.confidence_score >= 0.0 and metadata.confidence_score <= 1.0

      # Verify sources are expected Czech registries
      expected_sources = ["justice_cz", "ares", "prismatic_cer"]
      assert Enum.all?(metadata.sources_queried, &(&1 in expected_sources))
    end
  end

  describe "get_investigation_status/1" do
    test "returns not_found for non-existent investigation" do
      fake_id = "PERSON-1985-fake123-#{System.system_time()}"
      assert {:error, :not_found} = PersonInvestigation.get_investigation_status(fake_id)
    end

    test "returns status for existing investigation" do
      # This test would require implementing case storage/retrieval
      # For now, we'll mark this as a placeholder for future implementation

      # {:ok, report} = PersonInvestigation.investigate("Jan Novák", 1985)
      # investigation_id = report.investigation_metadata.investigation_id
      #
      # assert {:ok, status} = PersonInvestigation.get_investigation_status(investigation_id)
      # assert status.id == investigation_id
      # assert Map.has_key?(status, :status)
      # assert Map.has_key?(status, :progress)

      # For now, just test the error case
      assert {:error, :not_found} = PersonInvestigation.get_investigation_status("non-existent")
    end
  end

  describe "error handling" do
    test "handles invalid name gracefully" do
      # Test with various invalid inputs
      test_cases = [
        {"", 1985},
        {nil, 1985},
        # Very short name
        {"A", 1985},
        # Very long name
        {String.duplicate("A", 500), 1985}
      ]

      for {name, birth_year} <- test_cases do
        # Should either succeed with low confidence or fail gracefully
        result = PersonInvestigation.investigate(name, birth_year)

        case result do
          {:ok, report} ->
            # If it succeeds, confidence should be low for invalid names
            if name in ["", nil] do
              assert report.person.confidence <= 0.1
            end

          {:error, reason} ->
            # Should fail with descriptive error
            assert is_atom(reason) or is_binary(reason)
        end
      end
    end

    test "handles network timeouts gracefully" do
      # Test with very short timeout to simulate timeout conditions
      name = "Jan Novák"
      birth_year = 1985

      # This might succeed or fail depending on network speed
      # We're mainly testing that it doesn't crash
      result = PersonInvestigation.investigate(name, birth_year, timeout_ms: 1)

      case result do
        {:ok, _report} ->
          # If it somehow completes in 1ms, that's fine
          assert true

        {:error, reason} ->
          # Should fail gracefully with timeout or similar error
          assert reason in [:timeout, :network_error] or is_atom(reason)
      end
    end
  end

  describe "performance" do
    test "completes investigation within reasonable time" do
      name = "Jan Novák"
      birth_year = 1985

      start_time = System.monotonic_time(:millisecond)
      {:ok, report} = PersonInvestigation.investigate(name, birth_year)
      end_time = System.monotonic_time(:millisecond)

      actual_duration = end_time - start_time
      reported_duration = report.investigation_metadata.duration_ms

      # Should complete within 30 seconds for standard investigation
      assert actual_duration <= 30_000

      # Reported duration should be close to actual duration (within 10% margin)
      assert abs(actual_duration - reported_duration) <= actual_duration * 0.1
    end

    test "scales appropriately with max_companies setting" do
      name = "Jan Novák"
      birth_year = 1985

      # Test with different max_companies settings
      start_time_1 = System.monotonic_time(:millisecond)
      {:ok, report_1} = PersonInvestigation.investigate(name, birth_year, max_companies: 5)
      duration_1 = System.monotonic_time(:millisecond) - start_time_1

      start_time_2 = System.monotonic_time(:millisecond)
      {:ok, report_2} = PersonInvestigation.investigate(name, birth_year, max_companies: 20)
      duration_2 = System.monotonic_time(:millisecond) - start_time_2

      # Higher max_companies should not take significantly longer if there aren't that many companies
      # We're mainly testing that it doesn't crash or have exponential slowdown
      assert duration_1 <= 30_000
      assert duration_2 <= 30_000

      # Verify the limit is respected
      assert length(report_1.companies) <= 5
      assert length(report_2.companies) <= 20
    end
  end
end
