defmodule PrismaticOsintCore.Behaviours.ProviderTest do
  use ExUnit.Case, async: true

  # Doctests disabled - @moduledoc examples demonstrate implementation patterns
  # using shorthand module names for readability. These are documentation examples,
  # not executable doctests. Behaviour callbacks are tested via implementations.
  # doctest PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Behaviours.Provider
  alias PrismaticOsintCore.Schemas.Finding

  describe "behaviour definition" do
    test "defines required callbacks" do
      callbacks = PrismaticOsintCore.Behaviours.Provider.behaviour_info(:callbacks)
      assert {:init, 1} in callbacks
      assert {:run, 2} in callbacks
      assert {:name, 0} in callbacks
    end
  end

  describe "validate_findings/1" do
    test "returns :ok for valid findings list" do
      findings = [
        Finding.new(
          title: "Test Finding",
          category: :legal,
          risk_level: :low,
          confidence: 0.85
        ),
        Finding.new(
          title: "Another Finding",
          category: :identity,
          risk_level: :medium,
          confidence: 0.95
        )
      ]

      assert :ok = Provider.validate_findings(findings)
    end

    test "returns :ok for empty findings list" do
      assert :ok = Provider.validate_findings([])
    end

    test "returns error for invalid finding with confidence out of range" do
      invalid_finding =
        Finding.new(
          title: "Invalid",
          category: :legal,
          risk_level: :low,
          confidence: 1.5
        )

      result = Provider.validate_findings([invalid_finding])
      assert {:error, {:invalid_finding, ^invalid_finding}} = result
    end

    test "returns error with first invalid finding when multiple are invalid" do
      valid =
        Finding.new(
          title: "Valid",
          category: :legal,
          risk_level: :low,
          confidence: 0.5
        )

      invalid =
        Finding.new(
          title: "Invalid",
          category: :legal,
          risk_level: :low,
          confidence: -0.1
        )

      # Invalid finding comes after valid one
      result = Provider.validate_findings([valid, invalid])
      assert {:error, {:invalid_finding, ^invalid}} = result
    end
  end

  describe "emit_telemetry/4" do
    test "emits telemetry event for successful result" do
      test_pid = self()

      :telemetry.attach(
        "test-provider-success",
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      findings = [
        Finding.new(
          title: "Test",
          category: :legal,
          risk_level: :low,
          confidence: 0.9
        )
      ]

      Provider.emit_telemetry(:test_provider, "subject", {:ok, findings}, 1000)

      assert_receive {:telemetry_event, [:prismatic, :osint, :provider, :run], measurements,
                      metadata}

      assert measurements.duration == 1000
      assert metadata.provider == :test_provider
      assert metadata.result == :success
      assert metadata.findings_count == 1

      :telemetry.detach("test-provider-success")
    end

    test "emits telemetry event for error result" do
      test_pid = self()

      :telemetry.attach(
        "test-provider-error",
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      Provider.emit_telemetry(:test_provider, "subject", {:error, :rate_limited}, 500)

      assert_receive {:telemetry_event, [:prismatic, :osint, :provider, :run], measurements,
                      metadata}

      assert measurements.duration == 500
      assert metadata.provider == :test_provider
      assert metadata.result == :error
      assert metadata.error_reason == :rate_limited

      :telemetry.detach("test-provider-error")
    end
  end
end
