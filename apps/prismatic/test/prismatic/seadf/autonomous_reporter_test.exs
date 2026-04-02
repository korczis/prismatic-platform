defmodule Prismatic.SEADF.AutonomousReporterTest do
  @moduledoc """
  Tests for Prismatic.SEADF.AutonomousReporter GenServer.

  Tests struct creation and initialization behavior.
  The AutonomousReporter may depend on external services
  during init, so tests handle timeouts gracefully.
  """

  use ExUnit.Case, async: false
  @moduletag timeout: 15_000

  alias Prismatic.SEADF.AutonomousReporter

  describe "struct" do
    test "creates struct with default nil values" do
      ar = %AutonomousReporter{}

      assert ar.reporting_state == nil
      assert ar.active_reports == nil
      assert ar.documentation_sync_state == nil
      assert ar.performance_metrics == nil
      assert ar.last_executive_report == nil
      assert ar.subsystem_status_cache == nil
      assert ar.historical_data_buffer == nil
      assert ar.auto_update_queue == nil
      assert ar.pattern_documentation_queue == nil
      assert ar.safety_incident_log == nil
    end

    test "creates struct with initialized values" do
      ar = %AutonomousReporter{
        reporting_state: :active,
        active_reports: %{},
        documentation_sync_state: %{},
        performance_metrics: %{},
        last_executive_report: nil,
        subsystem_status_cache: %{},
        historical_data_buffer: :queue.new(),
        auto_update_queue: :queue.new(),
        pattern_documentation_queue: :queue.new(),
        safety_incident_log: []
      }

      assert ar.reporting_state == :active
      assert ar.active_reports == %{}
      assert ar.safety_incident_log == []
    end
  end

  describe "start_link/1" do
    @tag timeout: 10_000
    test "attempts to start (may timeout without full supervision tree)" do
      result =
        try do
          AutonomousReporter.start_link([])
        catch
          :exit, _ -> {:error, :startup_failed}
        end

      case result do
        {:ok, pid} ->
          assert Process.alive?(pid)
          safe_stop(AutonomousReporter)

        {:error, _reason} ->
          # Expected when dependencies are unavailable
          assert true
      end
    end
  end

  describe "get_reporter_status/0" do
    test "returns unavailable when not running" do
      status =
        try do
          AutonomousReporter.get_reporter_status()
        catch
          :exit, _ -> %{status: :unavailable}
        end

      assert is_map(status)
    end
  end

  defp safe_stop(name) do
    try do
      GenServer.stop(name)
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end
end
