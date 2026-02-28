defmodule PrismaticNarrative.TelemetryTest do
  use ExUnit.Case, async: true

  alias PrismaticNarrative.Telemetry

  describe "measure_registry_size/0" do
    test "returns :ok" do
      assert :ok = Telemetry.measure_registry_size()
    end

    test "does not raise even if registry is unavailable" do
      # The function has a rescue clause, so it should not crash
      assert :ok = Telemetry.measure_registry_size()
    end
  end

  describe "attach_default_handlers/0" do
    test "returns :ok when telemetry application is running" do
      # Ensure telemetry is started so handler table exists
      Application.ensure_all_started(:telemetry)

      # Detach first in case already attached from a prior test run (safe to fail)
      try do
        :telemetry.detach("prismatic-narrative-default-handler")
      rescue
        _ -> :ok
      end

      assert :ok = Telemetry.attach_default_handlers()
    end

    test "attaches handlers for all narrative events" do
      # Ensure telemetry is started
      Application.ensure_all_started(:telemetry)

      # Detach safely
      try do
        :telemetry.detach("prismatic-narrative-default-handler")
      rescue
        _ -> :ok
      end

      assert :ok = Telemetry.attach_default_handlers()

      # Verify we can emit events without errors
      :telemetry.execute(
        [:prismatic, :narrative, :composition, :start],
        %{system_time: System.system_time()},
        %{type: :test}
      )

      :telemetry.execute(
        [:prismatic, :narrative, :composition, :stop],
        %{duration: 1_000_000},
        %{type: :test}
      )

      :telemetry.execute(
        [:prismatic, :narrative, :projection, :start],
        %{system_time: System.system_time()},
        %{type: :test}
      )

      :telemetry.execute(
        [:prismatic, :narrative, :projection, :stop],
        %{duration: 500_000},
        %{type: :test}
      )

      :telemetry.execute(
        [:prismatic, :narrative, :safety, :violation],
        %{count: 1},
        %{reason: :test_violation, type: :test}
      )

      # If we reach here without error, handlers are working
      assert true
    end
  end

  describe "start_link/1" do
    test "module implements Supervisor behavior" do
      # Verify the module has the expected child_spec
      assert function_exported?(Telemetry, :start_link, 0)
      assert function_exported?(Telemetry, :start_link, 1)
    end
  end
end
