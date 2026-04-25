defmodule PrismaticPerimeterWeb.Breach.DetectorTest do
  @moduledoc """
  Unit tests for Breach & Credential Exposure Detection (P1 #1310).

  Tests privacy-preserving breach detection, dark web monitoring,
  and credential leak detection.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Breach.Detector

  setup do
    # Check if detector is already started, if not start it
    case Process.whereis(Detector) do
      nil ->
        {:ok, _pid} = start_supervised(Detector)
        :ok

      _pid ->
        # Already started by application
        :ok
    end
  end

  describe "detect/2" do
    test "detects breaches for a domain" do
      {:ok, result} = Detector.detect("example.com")

      assert result.domain == "example.com"
      assert %DateTime{} = result.timestamp
      assert is_map(result.breach_summary)
      assert is_list(result.breaches)
      assert is_list(result.dark_web_mentions)
      assert is_map(result.risk_assessment)
    end

    test "returns breach summary with correct structure" do
      {:ok, result} = Detector.detect("example.com")
      summary = result.breach_summary

      assert Map.has_key?(summary, :total_breaches)
      assert Map.has_key?(summary, :total_exposed_accounts)
      assert Map.has_key?(summary, :most_recent)
      assert Map.has_key?(summary, :data_types_exposed)
      assert is_integer(summary.total_breaches)
      assert is_integer(summary.total_exposed_accounts)
      assert is_list(summary.data_types_exposed)
    end

    test "returns risk assessment with levels" do
      {:ok, result} = Detector.detect("example.com")
      assessment = result.risk_assessment

      assert Map.has_key?(assessment, :level)
      assert Map.has_key?(assessment, :score)
      assert Map.has_key?(assessment, :active_threats)
      assert Map.has_key?(assessment, :recommended_actions)

      assert assessment.level in [:minimal, :low, :medium, :high, :critical]
      assert is_float(assessment.score)
      assert is_boolean(assessment.active_threats)
      assert is_list(assessment.recommended_actions)
    end

    test "handles domain with mock breaches" do
      # example.com triggers mock data
      {:ok, result} = Detector.detect("example.com")

      assert result.breach_summary.total_breaches > 0
      assert result.breaches != []

      first_breach = hd(result.breaches)
      assert Map.has_key?(first_breach, :name)
      assert Map.has_key?(first_breach, :date)
      assert Map.has_key?(first_breach, :exposed_count)
      assert Map.has_key?(first_breach, :data_types)
      assert Map.has_key?(first_breach, :description)
    end

    test "handles domain without breaches" do
      {:ok, result} = Detector.detect("never-breached-domain.test")

      assert result.breach_summary.total_breaches == 0
      assert result.breach_summary.total_exposed_accounts == 0
      assert result.breaches == []
      assert result.risk_assessment.level == :minimal
    end

    test "respects timeout option" do
      # This test verifies the timeout is handled
      {:ok, _result} = Detector.detect("example.com", timeout: 60_000)
    end
  end

  describe "has_breaches?/1" do
    test "returns true for domain with breaches" do
      assert Detector.has_breaches?("example.com") == true
    end

    test "returns false for domain without breaches" do
      assert Detector.has_breaches?("clean-domain.test") == false
    end
  end

  describe "breach_count/1" do
    test "returns count for domain with breaches" do
      count = Detector.breach_count("example.com")
      assert count > 0
      assert is_integer(count)
    end

    test "returns 0 for domain without breaches" do
      assert Detector.breach_count("no-breach.test") == 0
    end
  end

  describe "status/0" do
    test "returns detector status" do
      status = Detector.status()

      assert Map.has_key?(status, :privacy_mode)
      assert Map.has_key?(status, :gdpr_compliant)
      assert Map.has_key?(status, :uptime_seconds)

      assert status.privacy_mode == :enabled
      assert status.gdpr_compliant == true
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end
  end

  describe "privacy preservation" do
    test "never handles passwords directly" do
      # The detector should never expose actual passwords
      {:ok, result} = Detector.detect("example.com")

      # Check that no password data is in the result
      refute result |> inspect() |> String.contains?("password123")
      refute result |> inspect() |> String.contains?("P@ssw0rd")
    end

    test "masks sensitive information in results" do
      {:ok, result} = Detector.detect("example.com")

      # Ensure any email addresses in breach data are masked
      for breach <- result.breaches do
        if breach.description =~ "@" do
          # Should have masked format like u***r@example.com
          assert breach.description =~ ~r/\*{3}/
        end
      end
    end
  end

  describe "dark web monitoring" do
    test "checks for dark web mentions" do
      {:ok, result} = Detector.detect("example.com")

      assert is_list(result.dark_web_mentions)

      # If there are mentions, verify structure
      for mention <- result.dark_web_mentions do
        assert Map.has_key?(mention, :source)
        assert Map.has_key?(mention, :date)
        assert Map.has_key?(mention, :context)
        assert Map.has_key?(mention, :severity)
        assert mention.severity in [:low, :medium, :high, :critical]
      end
    end

    test "marks active threats when dark web mentions exist" do
      {:ok, result} = Detector.detect("example.com")

      if result.dark_web_mentions != [] do
        assert result.risk_assessment.active_threats == true
      end
    end
  end

  describe "risk scoring" do
    test "calculates risk score based on breach severity" do
      {:ok, result} = Detector.detect("example.com")
      assessment = result.risk_assessment

      case assessment.level do
        :critical -> assert assessment.score >= 0.9
        :high -> assert assessment.score >= 0.7 and assessment.score < 0.9
        :medium -> assert assessment.score >= 0.5 and assessment.score < 0.7
        :low -> assert assessment.score >= 0.3 and assessment.score < 0.5
        :minimal -> assert assessment.score >= 0.1 and assessment.score < 0.3
      end
    end

    test "provides recommendations based on risk level" do
      {:ok, result} = Detector.detect("example.com")
      recommendations = result.risk_assessment.recommended_actions

      case result.risk_assessment.level do
        :critical ->
          assert "Immediate credential reset" in recommendations

        :high ->
          assert Enum.any?(recommendations, &String.contains?(&1, "MFA"))

        _ ->
          # Lower risk levels may have fewer or no recommendations
          assert is_list(recommendations)
      end
    end
  end

  describe "concurrent detection" do
    test "handles multiple concurrent detections" do
      domains = ["example.com", "test.com", "demo.com"]

      tasks =
        Enum.map(domains, fn domain ->
          Task.async(fn -> Detector.detect(domain) end)
        end)

      results = Enum.map(tasks, &Task.await(&1, 5000))

      assert length(results) == 3

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end
  end
end
