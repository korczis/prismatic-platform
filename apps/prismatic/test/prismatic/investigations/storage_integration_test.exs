defmodule Prismatic.Investigations.StorageIntegrationTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Investigations.Storage

  describe "complete_investigation/3" do
    test "end-to-end investigation flow" do
      # Complete investigation with all steps
      {:ok, result} =
        Storage.complete_investigation(
          "test@example.com",
          :email,
          %{
            case_attrs: %{title: "Test Email Investigation"},
            run_attrs: %{metadata: %{priority: "high"}},
            results: [
              %{
                agent_id: "email-intelligence-specialist",
                artifact_type: :osint_data,
                confidence: 0.9,
                data: %{email: "test@example.com", breaches: 2}
              },
              %{
                agent_id: "risk-intelligence-commander",
                artifact_type: :analysis,
                confidence: 0.85,
                data: %{risk_level: "medium"}
              }
            ],
            report_attrs: %{
              summary: "Email found in 2 data breaches",
              sections: [
                %{
                  title: "Email Analysis",
                  content: "Email verified in public databases",
                  confidence: 0.9,
                  sources: ["haveibeenpwned"]
                }
              ]
            }
          }
        )

      # Verify all components created
      assert result.case.identifier == "test@example.com"
      assert result.case.identifier_type == :email
      assert result.run.status == :completed
      assert result.report.summary == "Email found in 2 data breaches"
    end

    test "find existing case on second investigation" do
      # First investigation
      {:ok, first_result} =
        Storage.complete_investigation(
          "repeat@example.com",
          :email,
          %{report_attrs: %{summary: "First run", sections: []}}
        )

      # Second investigation - should reuse case
      {:ok, second_result} =
        Storage.complete_investigation(
          "repeat@example.com",
          :email,
          %{report_attrs: %{summary: "Second run", sections: []}}
        )

      # Same case, different runs
      assert first_result.case.id == second_result.case.id
      assert first_result.run.id != second_result.run.id
    end
  end

  describe "storage health check" do
    test "returns system statistics" do
      # Create some test data
      {:ok, _} = Storage.create_case(%{identifier: "health@test.com", identifier_type: :email})

      stats = Storage.health_check()

      assert is_integer(stats.total_cases)
      assert stats.total_cases >= 1
      assert is_integer(stats.active_runs)
      assert is_integer(stats.completed_runs_24h)
      assert is_integer(stats.avg_run_duration_ms)
    end
  end
end
