# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule PrismaticWeb.McpInfrastructureLiveTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(PrismaticWeb.McpInfrastructureLive)
    end
  end

  # Regression (#2089 review): the test node's orchestrator is dormant (auto-boot is opt-in),
  # and "start" used to flash "Failed to start orchestrator: :not_enabled".
  describe "start_orchestrator on a dormant node" do
    test "flashes the opt-in remedy" do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}

      assert {:noreply, socket} =
               PrismaticWeb.McpInfrastructureLive.handle_event("start_orchestrator", %{}, socket)

      assert socket.assigns.flash["error"] =~ "PRISMATIC_MCP_AUTOBOOT=1"
    end
  end
end
