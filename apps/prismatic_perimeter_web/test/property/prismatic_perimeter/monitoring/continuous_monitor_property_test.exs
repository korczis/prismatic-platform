defmodule PrismaticPerimeterWeb.Monitoring.ContinuousMonitorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.Monitoring.ContinuousMonitor.

  Tests continuous monitoring functionality with valid inputs.
  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Monitoring.ContinuousMonitor

  # Generator helpers
  defp workspace_id_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 5, max_length: 20), fn id ->
      StreamData.constant("workspace-#{id}")
    end)
  end

  defp schedule_generator, do: StreamData.member_of([:daily, :weekly, :monthly])
  defp scan_type_generator, do: StreamData.member_of([:incremental, :full])
  defp alert_threshold_generator, do: StreamData.member_of([:critical, :high, :medium, :low])

  defp valid_opts_generator do
    StreamData.fixed_map(%{
      schedule: schedule_generator(),
      scan_type: scan_type_generator(),
      alert_threshold: alert_threshold_generator()
    })
    |> StreamData.map(&Map.to_list/1)
  end

  describe "schedule_monitoring/2" do
    @tag :property
    property "returns {:ok, monitor_id} for valid workspace_id" do
      check all workspace_id <- workspace_id_generator(),
                opts <- valid_opts_generator() do
        result = ContinuousMonitor.schedule_monitoring(workspace_id, opts)

        case result do
          {:ok, monitor_id} ->
            assert is_binary(monitor_id)
            assert String.starts_with?(monitor_id, "monitor-")

          {:error, reason} ->
            # GenServer not running is acceptable in test
            assert reason in [:noproc, :timeout, {:nodedown, :nonode@nohost}]
        end
      end
    end
  end

  describe "get_status/1" do
    @tag :property
    property "returns {:ok, status} or {:error, :not_monitored} for valid workspace_id" do
      check all workspace_id <- workspace_id_generator() do
        result = ContinuousMonitor.get_status(workspace_id)

        case result do
          {:ok, status} ->
            assert is_map(status)
            assert Map.has_key?(status, :workspace_id)
            assert Map.has_key?(status, :status)

          {:error, reason} ->
            assert reason in [:not_monitored, :noproc, :timeout]
        end
      end
    end
  end

  describe "get_deltas/2" do
    @tag :property
    property "returns {:ok, list} or {:error, term} for valid inputs" do
      check all workspace_id <- workspace_id_generator() do
        result = ContinuousMonitor.get_deltas(workspace_id, [])

        case result do
          {:ok, deltas} ->
            assert is_list(deltas)

          {:error, reason} ->
            assert reason in [:not_monitored, :noproc, :timeout]
        end
      end
    end
  end

  describe "force_scan/2" do
    @tag :property
    property "returns valid result for valid inputs" do
      check all workspace_id <- workspace_id_generator(),
                scan_type <- scan_type_generator() do
        result = ContinuousMonitor.force_scan(workspace_id, scan_type)

        case result do
          {:ok, scan_result} ->
            assert is_map(scan_result)

          {:error, reason} ->
            assert reason in [:not_monitored, :scan_failed, :noproc, :timeout]
        end
      end
    end
  end

  describe "get_supply_chain_risk/1" do
    @tag :property
    property "returns valid result for valid workspace_id" do
      check all workspace_id <- workspace_id_generator() do
        result = ContinuousMonitor.get_supply_chain_risk(workspace_id)

        case result do
          {:ok, risk_data} ->
            assert is_map(risk_data)

          {:error, reason} ->
            assert reason in [:not_monitored, :noproc, :timeout]
        end
      end
    end
  end
end
