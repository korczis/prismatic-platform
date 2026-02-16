defmodule PrismaticDd.QuickCaseCreationTest do
  use ExUnit.Case, async: false

  alias PrismaticDd.{Case, Session, SessionSupervisor, TargetResolver}

  @moduletag :integration

  describe "quick case creation unit tests" do
    test "creates case with correct attributes" do
      # Create a simple case manually
      case_name = "Test Investigation Case"

      {:ok, case_data} =
        PrismaticDd.create_case(case_name, %{
          description: "Test case for quick investigation",
          status: :active,
          risk_level: :medium,
          tags: ["auto-created", "test"]
        })

      assert case_data.name == case_name
      assert case_data.status == :active
      assert case_data.risk_level == :medium
      assert "auto-created" in case_data.tags

      # Verify we can retrieve it
      {:ok, retrieved} = PrismaticDd.get_case(case_data.id)
      assert retrieved.name == case_name
    end

    test "creates entity and adds to case" do
      # Create case
      {:ok, case_data} = PrismaticDd.create_case("Test Case", %{})

      # Create entity
      {:ok, entity} =
        PrismaticDd.create_company("Test Company", %{
          identifiers: %{"ico" => "12345678"}
        })

      # Add entity to case
      {:ok, updated_case} = PrismaticDd.add_entity_to_case(case_data.id, entity.id)

      assert entity.id in updated_case.entity_ids
      assert length(updated_case.entity_ids) == 1
    end

    test "generates case ID from name and date" do
      case_name = "My Test Investigation"

      case_data = Case.new(case_name, %{})

      # ID should contain date and slugified name
      assert case_data.id =~ ~r/^\d{4}-\d{2}-\d{2}-my-test-investigation$/
    end

    test "calculates risk level from findings" do
      # Test that session would calculate correct risk level
      # (this is a unit test of the risk calculation logic)

      # Critical finding -> critical risk
      findings = [%{risk_level: :critical, title: "Critical issue"}]
      assert :critical == calculate_test_risk_level(findings)

      # Multiple high -> high risk
      findings = [
        %{risk_level: :high, title: "Issue 1"},
        %{risk_level: :high, title: "Issue 2"},
        %{risk_level: :high, title: "Issue 3"}
      ]

      assert :high == calculate_test_risk_level(findings)

      # Single high -> medium risk
      findings = [%{risk_level: :high, title: "Issue 1"}]
      assert :medium == calculate_test_risk_level(findings)

      # Only low -> low risk
      findings = [%{risk_level: :low, title: "Minor issue"}]
      assert :low == calculate_test_risk_level(findings)

      # No findings -> low risk
      assert :low == calculate_test_risk_level([])
    end
  end

  # Helper function to test risk calculation logic
  # (mirrors the private function in Session module)
  defp calculate_test_risk_level([]), do: :low

  defp calculate_test_risk_level(findings) do
    risk_counts =
      findings
      |> Enum.group_by(& &1.risk_level)
      |> Enum.map(fn {level, items} -> {level, length(items)} end)
      |> Enum.into(%{})

    cond do
      Map.get(risk_counts, :critical, 0) > 0 -> :critical
      Map.get(risk_counts, :high, 0) > 2 -> :high
      Map.get(risk_counts, :high, 0) > 0 -> :medium
      Map.get(risk_counts, :medium, 0) > 3 -> :medium
      true -> :low
    end
  end
end
