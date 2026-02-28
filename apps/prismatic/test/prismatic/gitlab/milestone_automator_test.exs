defmodule Prismatic.GitLab.MilestoneAutomatorTest do
  use ExUnit.Case

  alias Prismatic.GitLab.MilestoneAutomator

  setup do
    case Process.whereis(MilestoneAutomator) do
      nil ->
        {:ok, pid} = MilestoneAutomator.start_link(rules: test_rules())
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 1000) end)

      _pid ->
        :ok
    end

    :ok
  end

  defp test_rules do
    [
      %{pattern: ~r/perimeter|easm/i, milestone_title: "MVP Prismatic Perimeter"},
      %{pattern: ~r/vision|image/i, milestone_title: "Vision Analysis"},
      %{pattern: ~r/hawkeye|security/i, milestone_title: "Hawkeye Security"}
    ]
  end

  describe "list_rules/0" do
    test "returns configured rules" do
      rules = MilestoneAutomator.list_rules()
      assert length(rules) >= 3
      titles = Enum.map(rules, & &1.milestone_title)
      assert "MVP Prismatic Perimeter" in titles
      assert "Vision Analysis" in titles
    end
  end

  describe "add_rule/1" do
    test "adds a new rule" do
      before_count = length(MilestoneAutomator.list_rules())

      :ok =
        MilestoneAutomator.add_rule(%{
          pattern: ~r/test-pattern/i,
          milestone_title: "Test Milestone"
        })

      after_count = length(MilestoneAutomator.list_rules())
      assert after_count == before_count + 1
    end
  end

  describe "auto_assign/2 (without GitLab)" do
    test "returns no_matching_rule for unmatched title" do
      assert {:error, :no_matching_rule} =
               MilestoneAutomator.auto_assign(999, "unrelated random title")
    end

    test "matches perimeter pattern" do
      # Will fail with API error since GitLab is not available,
      # but the pattern matching should work
      result = MilestoneAutomator.auto_assign(999, "Add EASM scanner")

      case result do
        {:error, {:milestone_not_found, _}} ->
          # Expected: rule matched but milestone not synced
          assert true

        {:error, {:api_error, _, _}} ->
          # Expected: milestone found but API call failed
          assert true

        {:ok, _} ->
          # Would work with real GitLab
          assert true

        {:error, :no_matching_rule} ->
          flunk("Pattern should match 'Add EASM scanner'")
      end
    end

    test "matches vision pattern" do
      result = MilestoneAutomator.auto_assign(999, "Implement image analysis pipeline")

      case result do
        {:error, :no_matching_rule} ->
          flunk("Pattern should match 'Implement image analysis pipeline'")

        _ ->
          assert true
      end
    end
  end

  describe "report/0 (without GitLab)" do
    test "returns ok with empty or cached report" do
      assert {:ok, report} = MilestoneAutomator.report()
      assert is_list(report)
    end
  end
end
