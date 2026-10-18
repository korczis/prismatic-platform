defmodule Prismatic.NCLB.IncidentLoopTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  alias Prismatic.NCLB.{IncidentLoop, PlatformTruth}

  describe "run_detection_loop/0" do
    test "returns a map with incidents and health" do
      result = IncidentLoop.run_detection_loop()

      assert is_map(result)
      assert is_list(result.incidents)
      assert is_map(result.health_before)
      assert is_map(result.summary)
      assert is_binary(result.run_at)
    end

    test "all incidents are classified and have remediation" do
      result = IncidentLoop.run_detection_loop()

      for incident <- result.incidents do
        assert incident.classification in [:critical, :warning, :info]
        assert incident.status == :remediation_suggested
        assert is_binary(incident.remediation)
        assert is_binary(incident.description)
        assert is_map(incident.evidence)
      end
    end

    test "summary counts match incident list" do
      result = IncidentLoop.run_detection_loop()

      total =
        result.summary.critical + result.summary.warning + result.summary.info

      assert total == result.summary.total_incidents
      assert total == length(result.incidents)
    end
  end

  describe "detect_doctrine_gap_incidents/0" do
    test "detects known decorative and weak doctrines" do
      incidents = IncidentLoop.detect_doctrine_gap_incidents()
      assert length(incidents) == 5

      pillar_names = Enum.map(incidents, & &1.evidence.pillar)
      # Decorative: 3NL, NLLB
      assert "3NL" in pillar_names
      assert "NLLB" in pillar_names
      # Weak: GITL, KNOW, M5M
      assert "M5M" in pillar_names
      assert "GITL" in pillar_names
      assert "KNOW" in pillar_names
    end
  end

  describe "classify/1" do
    test "classifies large drift as critical" do
      incident = %{
        type: :claim_drift,
        evidence: %{delta: 500},
        classification: nil,
        status: :detected
      }

      result = IncidentLoop.classify(incident)
      assert result.classification == :critical
    end

    test "classifies small drift as info" do
      incident = %{
        type: :claim_drift,
        evidence: %{delta: 2},
        classification: nil,
        status: :detected
      }

      result = IncidentLoop.classify(incident)
      assert result.classification == :info
    end
  end

  describe "gaps ledger" do
    # Regression for GitLab #2098: run_detection_loop/0 persists every run, and the test
    # environment used to append its runs to the tracked docs/reports/reality_gaps.jsonl.
    test "a detection run leaves the tracked ledger untouched" do
      tracked = Path.join(PlatformTruth.platform_root(), "docs/reports/reality_gaps.jsonl")
      before = File.read(tracked)

      result = IncidentLoop.run_detection_loop()

      refute IncidentLoop.gaps_path() == tracked
      assert File.read(tracked) == before
      # Positive control: the run was persisted, to the configured ledger.
      assert IncidentLoop.gaps_path() |> File.read!() |> String.contains?(result.run_at)
    end

    test "persist/1 appends to the configured ledger" do
      run_at = "test-#{System.unique_integer([:positive])}"

      assert :ok = IncidentLoop.persist(%{run_at: run_at, incidents: []})

      assert IncidentLoop.gaps_path() |> File.read!() |> String.contains?(run_at)
    end
  end

  describe "report/0" do
    test "returns a string with incident details" do
      report = IncidentLoop.report()
      assert is_binary(report)
      assert String.contains?(report, "INCIDENT DETECTION REPORT")
      assert String.contains?(report, "Health Score:")
    end
  end
end
