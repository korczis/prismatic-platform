defmodule AppAiDrift.Product.ContractTest do
  @moduledoc """
  Tests for the AI Drift Enterprise API Contract.
  """

  use ExUnit.Case, async: true

  alias AppAiDrift.Product.Contract

  describe "version/0" do
    test "returns semantic version string" do
      version = Contract.version()
      assert is_binary(version)
      assert version =~ ~r/^\d+\.\d+\.\d+$/
    end

    test "returns 2.0.0" do
      assert Contract.version() == "2.0.0"
    end
  end

  describe "supported_frameworks/0" do
    test "returns list of atoms" do
      frameworks = Contract.supported_frameworks()
      assert is_list(frameworks)
      assert length(frameworks) > 0
      assert Enum.all?(frameworks, &is_atom/1)
    end

    test "includes EU AI Act" do
      assert :eu_ai_act in Contract.supported_frameworks()
    end

    test "includes ISO 42001" do
      assert :iso_42001 in Contract.supported_frameworks()
    end

    test "includes NIST AI RMF" do
      assert :nist_ai_rmf in Contract.supported_frameworks()
    end

    test "includes SOC 2" do
      assert :soc2 in Contract.supported_frameworks()
    end
  end

  describe "api_surface/0" do
    test "returns map with required keys" do
      surface = Contract.api_surface()
      assert is_map(surface)
      assert Map.has_key?(surface, :version)
      assert Map.has_key?(surface, :base_path)
      assert Map.has_key?(surface, :authentication)
      assert Map.has_key?(surface, :rate_limits)
      assert Map.has_key?(surface, :endpoints)
    end

    test "base_path is /api/v1" do
      assert Contract.api_surface().base_path == "/api/v1"
    end

    test "authentication uses API key" do
      auth = Contract.api_surface().authentication
      assert auth.type == :api_key
      assert auth.header == "X-API-Key"
    end

    test "rate limits include standard and enterprise tiers" do
      limits = Contract.api_surface().rate_limits
      assert Map.has_key?(limits, :standard)
      assert Map.has_key?(limits, :high_throughput)
      assert Map.has_key?(limits, :enterprise)
    end

    test "enterprise rate limit is highest" do
      limits = Contract.api_surface().rate_limits
      assert limits.enterprise.requests_per_minute > limits.standard.requests_per_minute
      assert limits.enterprise.requests_per_minute > limits.high_throughput.requests_per_minute
    end

    test "endpoints include all endpoint groups" do
      endpoints = Contract.api_surface().endpoints
      assert Map.has_key?(endpoints, :events)
      assert Map.has_key?(endpoints, :baselines)
      assert Map.has_key?(endpoints, :drift)
      assert Map.has_key?(endpoints, :risk)
      assert Map.has_key?(endpoints, :governance)
      assert Map.has_key?(endpoints, :enterprise)
      assert Map.has_key?(endpoints, :product)
    end
  end

  describe "confidence_level/1" do
    test "very_high for >= 0.95" do
      assert Contract.confidence_level(0.95) == :very_high
      assert Contract.confidence_level(0.99) == :very_high
      assert Contract.confidence_level(1.0) == :very_high
    end

    test "high for >= 0.80 and < 0.95" do
      assert Contract.confidence_level(0.80) == :high
      assert Contract.confidence_level(0.94) == :high
    end

    test "medium for >= 0.60 and < 0.80" do
      assert Contract.confidence_level(0.60) == :medium
      assert Contract.confidence_level(0.79) == :medium
    end

    test "low for >= 0.40 and < 0.60" do
      assert Contract.confidence_level(0.40) == :low
      assert Contract.confidence_level(0.59) == :low
    end

    test "insufficient for < 0.40" do
      assert Contract.confidence_level(0.39) == :insufficient
      assert Contract.confidence_level(0.0) == :insufficient
    end
  end

  describe "risk_severity/1" do
    test "critical for >= 0.9" do
      assert Contract.risk_severity(0.9) == :critical
      assert Contract.risk_severity(1.0) == :critical
    end

    test "high for >= 0.7 and < 0.9" do
      assert Contract.risk_severity(0.7) == :high
      assert Contract.risk_severity(0.89) == :high
    end

    test "medium for >= 0.5 and < 0.7" do
      assert Contract.risk_severity(0.5) == :medium
      assert Contract.risk_severity(0.69) == :medium
    end

    test "low for >= 0.3 and < 0.5" do
      assert Contract.risk_severity(0.3) == :low
      assert Contract.risk_severity(0.49) == :low
    end

    test "negligible for < 0.3" do
      assert Contract.risk_severity(0.29) == :negligible
      assert Contract.risk_severity(0.0) == :negligible
    end
  end

  describe "compliance_mapping/1" do
    test "EU AI Act mapping includes articles 9, 14, 61" do
      {:ok, mapping} = Contract.compliance_mapping(:eu_ai_act)
      assert mapping.framework == :eu_ai_act
      assert Map.has_key?(mapping.articles, :article_9)
      assert Map.has_key?(mapping.articles, :article_14)
      assert Map.has_key?(mapping.articles, :article_61)
    end

    test "EU AI Act article weights sum correctly" do
      {:ok, mapping} = Contract.compliance_mapping(:eu_ai_act)

      weighted_sum =
        mapping.articles
        |> Map.values()
        |> Enum.map(& &1.weight)
        |> Enum.sum()

      assert weighted_sum == 1.0
    end

    test "EU AI Act articles have capabilities" do
      {:ok, mapping} = Contract.compliance_mapping(:eu_ai_act)

      Enum.each(mapping.articles, fn {_article, spec} ->
        assert is_list(spec.capabilities)
        assert length(spec.capabilities) > 0
      end)
    end

    test "ISO 42001 mapping returns valid structure" do
      {:ok, mapping} = Contract.compliance_mapping(:iso_42001)
      assert mapping.framework == :iso_42001
      assert mapping.version == "2023"
      assert is_map(mapping.clauses)
    end

    test "NIST AI RMF mapping includes all four functions" do
      {:ok, mapping} = Contract.compliance_mapping(:nist_ai_rmf)
      assert mapping.framework == :nist_ai_rmf
      assert Map.has_key?(mapping.functions, :govern)
      assert Map.has_key?(mapping.functions, :map)
      assert Map.has_key?(mapping.functions, :measure)
      assert Map.has_key?(mapping.functions, :manage)
    end

    test "unsupported framework returns error" do
      assert {:error, :unsupported_framework} = Contract.compliance_mapping(:unknown_framework)
    end
  end

  describe "validate_request/2" do
    test "validates ingest_events with all required fields" do
      params = %{
        event_type: :inference,
        system_id: "sys_123",
        tenant_id: "tenant_001",
        payload: %{value: 42}
      }

      assert :ok = Contract.validate_request(:ingest_events, params)
    end

    test "rejects ingest_events with missing fields" do
      params = %{event_type: :inference}
      assert {:error, errors} = Contract.validate_request(:ingest_events, params)
      assert is_list(errors)
      assert length(errors) > 0
    end

    test "returns error for unknown endpoint" do
      assert {:error, ["Unknown endpoint: nonexistent"]} =
               Contract.validate_request(:nonexistent, %{})
    end
  end

  describe "demo_scenario/0" do
    test "returns complete scenario" do
      scenario = Contract.demo_scenario()
      assert is_map(scenario)
      assert scenario.title == "Enterprise AI Governance Demo"
      assert scenario.duration_minutes == 30
    end

    test "has sequential steps" do
      scenario = Contract.demo_scenario()
      steps = scenario.steps
      assert length(steps) > 0

      step_numbers = Enum.map(steps, & &1.step)
      assert step_numbers == Enum.sort(step_numbers)
    end

    test "each step has required fields" do
      scenario = Contract.demo_scenario()

      Enum.each(scenario.steps, fn step ->
        assert Map.has_key?(step, :step)
        assert Map.has_key?(step, :name)
        assert Map.has_key?(step, :description)
        assert Map.has_key?(step, :endpoint)
      end)
    end
  end
end
