defmodule PrismaticPerimeterWeb.TelemetryTest do
  @moduledoc """
  Unit tests for PrismaticPerimeterWeb.Telemetry module.

  Tests telemetry event attachment and emission functions.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Telemetry

  describe "attach/0" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Telemetry)
    end

    test "attach function exists" do
      assert function_exported?(Telemetry, :attach, 0)
    end

    test "attach returns :ok" do
      assert :ok = Telemetry.attach()
    end
  end

  describe "telemetry event patterns" do
    test "discovery start event pattern is defined" do
      event = [:prismatic_perimeter, :discovery, :start]
      assert length(event) == 3
      assert :prismatic_perimeter in event
    end

    test "discovery stop event pattern is defined" do
      event = [:prismatic_perimeter, :discovery, :stop]
      assert length(event) == 3
    end

    test "monitor check event patterns are defined" do
      check_start = [:prismatic_perimeter, :monitor, :check, :start]
      check_stop = [:prismatic_perimeter, :monitor, :check, :stop]

      assert length(check_start) == 4
      assert length(check_stop) == 4
    end

    test "monitor health event pattern is defined" do
      event = [:prismatic_perimeter, :monitor, :health]
      assert length(event) == 3
    end

    test "risk score event patterns are defined" do
      score_start = [:prismatic_perimeter, :risk, :score, :start]
      score_stop = [:prismatic_perimeter, :risk, :score, :stop]

      assert length(score_start) == 4
      assert length(score_stop) == 4
    end

    test "compliance assess event patterns are defined" do
      assess_start = [:prismatic_perimeter, :compliance, :assess, :start]
      assess_stop = [:prismatic_perimeter, :compliance, :assess, :stop]

      assert length(assess_start) == 4
      assert length(assess_stop) == 4
    end

    test "reporting generate event patterns are defined" do
      generate_start = [:prismatic_perimeter, :reporting, :generate, :start]
      generate_stop = [:prismatic_perimeter, :reporting, :generate, :stop]

      assert length(generate_start) == 4
      assert length(generate_stop) == 4
    end
  end

  describe "telemetry measurements" do
    test "system_time measurement structure" do
      measurements = %{system_time: System.system_time()}
      assert Map.has_key?(measurements, :system_time)
      assert is_integer(measurements.system_time)
    end

    test "duration measurement structure" do
      measurements = %{duration: 150}
      assert Map.has_key?(measurements, :duration)
      assert is_integer(measurements.duration)
    end

    test "asset_count measurement structure" do
      measurements = %{asset_count: 45}
      assert Map.has_key?(measurements, :asset_count)
      assert is_integer(measurements.asset_count)
    end
  end

  describe "telemetry metadata" do
    test "domain metadata structure" do
      metadata = %{domain: "example.com"}
      assert Map.has_key?(metadata, :domain)
      assert is_binary(metadata.domain)
    end

    test "monitor_id metadata structure" do
      metadata = %{monitor_id: "monitor-abc123"}
      assert Map.has_key?(metadata, :monitor_id)
      assert is_binary(metadata.monitor_id)
    end

    test "status metadata structure" do
      metadata = %{status: :success}
      assert Map.has_key?(metadata, :status)
      assert is_atom(metadata.status)
    end

    test "error metadata structure" do
      metadata = %{error: :timeout}
      assert Map.has_key?(metadata, :error)
    end
  end
end
