defmodule PrismaticWeb.Contexts.AgentResultsIntegratorTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.AgentResultsIntegrator
  alias Prismatic.OSINT.Finding

  @base_exec_context %{
    agent_id: "financial-analyst",
    agent_category: :financial,
    scope: %{investigation_id: "inv-test-1"},
    target: %{name: "TestCorp"},
    parameters: %{search_depth: :standard, focus_areas: ["revenue"]}
  }

  defp started_at_fixture do
    DateTime.utc_now()
    |> DateTime.add(-2, :second)
    |> DateTime.truncate(:second)
  end

  # ---------------------------------------------------------------------------
  # generate_results/4
  # ---------------------------------------------------------------------------

  describe "generate_results/4" do
    test "returns ok tuple with completed status" do
      started_at = started_at_fixture()

      assert {:ok, result} =
               AgentResultsIntegrator.generate_results(
                 @base_exec_context,
                 "exec_123",
                 started_at,
                 3
               )

      assert result.status == :completed
    end

    test "creates correct number of findings" do
      started_at = started_at_fixture()
      findings_count = 5

      {:ok, result} =
        AgentResultsIntegrator.generate_results(
          @base_exec_context,
          "exec_200",
          started_at,
          findings_count
        )

      assert length(result.findings) == findings_count
      assert result.findings_count == findings_count
    end

    test "includes agent metadata" do
      started_at = started_at_fixture()

      {:ok, result} =
        AgentResultsIntegrator.generate_results(
          @base_exec_context,
          "exec_301",
          started_at,
          2
        )

      assert result.agent_id == "financial-analyst"
      assert result.agent_category == :financial
      assert result.investigation_id == "inv-test-1"
      assert result.execution_id == "exec_301"
      assert result.metadata.target_name == "TestCorp"
      assert result.metadata.search_depth == :standard
    end

    test "findings have title, category, risk_level, and confidence" do
      started_at = started_at_fixture()

      {:ok, result} =
        AgentResultsIntegrator.generate_results(
          @base_exec_context,
          "exec_401",
          started_at,
          4
        )

      for finding <- result.findings do
        assert %Finding{} = finding
        assert is_binary(finding.title)
        assert finding.title != ""
        assert finding.category in [:identity, :legal, :financial, :reputation, :technical, :relationships, :activity]
        assert finding.risk_level in [:low, :medium, :high, :critical]
        assert is_float(finding.confidence)
        assert finding.confidence >= 0.0 and finding.confidence <= 1.0
      end
    end

    test "calculates duration_ms correctly" do
      started_at =
        DateTime.utc_now()
        |> DateTime.add(-3, :second)
        |> DateTime.truncate(:second)

      {:ok, result} =
        AgentResultsIntegrator.generate_results(
          @base_exec_context,
          "exec_501",
          started_at,
          1
        )

      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0

      # completed_at is generated inside the function as DateTime.utc_now() truncated to second,
      # so duration should be roughly >= 2000ms (we passed -3 seconds but allow for timing).
      assert result.duration_ms >= 2000
      assert %DateTime{} = result.started_at
      assert %DateTime{} = result.completed_at
      assert DateTime.compare(result.completed_at, result.started_at) in [:gt, :eq]
    end
  end

  # ---------------------------------------------------------------------------
  # generate_failure/4
  # ---------------------------------------------------------------------------

  describe "generate_failure/4" do
    test "returns ok tuple with failed status" do
      started_at = started_at_fixture()

      assert {:ok, result} =
               AgentResultsIntegrator.generate_failure(
                 @base_exec_context,
                 "exec_fail_1",
                 started_at,
                 "Connection timeout"
               )

      assert result.status == :failed
    end

    test "has empty findings" do
      started_at = started_at_fixture()

      {:ok, result} =
        AgentResultsIntegrator.generate_failure(
          @base_exec_context,
          "exec_fail_2",
          started_at,
          "Service unavailable"
        )

      assert result.findings == []
      assert result.findings_count == 0
    end

    test "includes error message" do
      started_at = started_at_fixture()
      error_msg = "API rate limit exceeded"

      {:ok, result} =
        AgentResultsIntegrator.generate_failure(
          @base_exec_context,
          "exec_fail_3",
          started_at,
          error_msg
        )

      assert result.error == error_msg
      assert result.agent_id == "financial-analyst"
      assert result.agent_category == :financial
      assert result.investigation_id == "inv-test-1"
    end
  end

  # ---------------------------------------------------------------------------
  # serialize/1
  # ---------------------------------------------------------------------------

  describe "serialize/1" do
    test "converts atoms to strings" do
      started_at = started_at_fixture()

      {:ok, result} =
        AgentResultsIntegrator.generate_results(
          @base_exec_context,
          "exec_ser_1",
          started_at,
          2
        )

      serialized = AgentResultsIntegrator.serialize(result)

      assert is_binary(serialized["agent_category"])
      assert serialized["agent_category"] == "financial"
      assert is_binary(serialized["status"])
      assert serialized["status"] == "completed"
      assert serialized["agent_id"] == "financial-analyst"
      assert serialized["execution_id"] == "exec_ser_1"
    end

    test "converts timestamps to ISO8601" do
      started_at = started_at_fixture()

      {:ok, result} =
        AgentResultsIntegrator.generate_results(
          @base_exec_context,
          "exec_ser_2",
          started_at,
          1
        )

      serialized = AgentResultsIntegrator.serialize(result)

      assert is_binary(serialized["started_at"])
      assert is_binary(serialized["completed_at"])

      # Verify they are valid ISO8601 by parsing them back
      assert {:ok, _, _} = DateTime.from_iso8601(serialized["started_at"])
      assert {:ok, _, _} = DateTime.from_iso8601(serialized["completed_at"])
    end
  end

  # ---------------------------------------------------------------------------
  # merge_findings/2
  # ---------------------------------------------------------------------------

  describe "merge_findings/2" do
    test "combines two lists" do
      finding_a =
        Finding.new(
          title: "Finding Alpha",
          category: :financial,
          risk_level: :low,
          confidence: 0.8
        )

      finding_b =
        Finding.new(
          title: "Finding Beta",
          category: :legal,
          risk_level: :medium,
          confidence: 0.7
        )

      finding_c =
        Finding.new(
          title: "Finding Gamma",
          category: :reputation,
          risk_level: :high,
          confidence: 0.9
        )

      merged = AgentResultsIntegrator.merge_findings([finding_a], [finding_b, finding_c])

      assert length(merged) == 3
      titles = Enum.map(merged, & &1.title)
      assert "Finding Alpha" in titles
      assert "Finding Beta" in titles
      assert "Finding Gamma" in titles
    end

    test "deduplicates by title" do
      finding_original =
        Finding.new(
          title: "Duplicate Title",
          category: :financial,
          risk_level: :low,
          confidence: 0.8
        )

      finding_duplicate =
        Finding.new(
          title: "Duplicate Title",
          category: :legal,
          risk_level: :high,
          confidence: 0.95
        )

      finding_unique =
        Finding.new(
          title: "Unique Title",
          category: :activity,
          risk_level: :medium,
          confidence: 0.7
        )

      merged =
        AgentResultsIntegrator.merge_findings(
          [finding_original],
          [finding_duplicate, finding_unique]
        )

      assert length(merged) == 2
      titles = Enum.map(merged, & &1.title)
      assert "Duplicate Title" in titles
      assert "Unique Title" in titles

      # The original (existing) finding should be preserved, not the new duplicate
      duplicate_finding = Enum.find(merged, &(&1.title == "Duplicate Title"))
      assert duplicate_finding.category == :financial
    end

    test "handles empty lists" do
      finding =
        Finding.new(
          title: "Solo Finding",
          category: :technical,
          risk_level: :low,
          confidence: 0.6
        )

      # Empty existing, non-empty new
      merged_a = AgentResultsIntegrator.merge_findings([], [finding])
      assert length(merged_a) == 1
      assert hd(merged_a).title == "Solo Finding"

      # Non-empty existing, empty new
      merged_b = AgentResultsIntegrator.merge_findings([finding], [])
      assert length(merged_b) == 1
      assert hd(merged_b).title == "Solo Finding"

      # Both empty
      merged_c = AgentResultsIntegrator.merge_findings([], [])
      assert merged_c == []
    end
  end
end
